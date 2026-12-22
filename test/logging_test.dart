import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foss_warn/logging/app_logging.dart';
import 'package:foss_warn/logging/jsonl_formatter.dart';
import 'package:foss_warn/logging/log_entry.dart';
import 'package:foss_warn/logging/log_pipeline.dart';
import 'package:foss_warn/logging/log_sink.dart';
import 'package:foss_warn/logging/rotating_file_sink.dart';
import 'package:logging/logging.dart';

/// Collects records in memory so pipeline behaviour can be asserted without
/// touching the file system.
class _MemorySink extends LogSink {
  _MemorySink({super.minLevel});

  final List<LogRecord> records = [];
  int flushes = 0;
  int closes = 0;
  bool failWrites = false;

  @override
  Future<void> write(LogRecord record) async {
    if (failWrites) throw const FileSystemException('disk full');
    if (!accepts(record.level)) return;
    records.add(record);
  }

  @override
  Future<void> flush() async {
    flushes++;
  }

  @override
  Future<void> close() async {
    closes++;
  }
}

LogRecord _record(String message, {Level level = Level.INFO}) {
  return LogRecord(level, message, 'app.test');
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('fosswarn-log-test-');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('JsonlFormatter', () {
    const formatter = JsonlFormatter();

    test('writes one parseable JSON object per line', () {
      final line = formatter.format(
        _record('loaded 3 alerts', level: Level.WARNING),
      );

      expect(line.endsWith('\n'), isTrue);
      expect('\n'.allMatches(line).length, 1);

      final decoded = jsonDecode(line.trim()) as Map<String, dynamic>;
      expect(decoded['lvl'], 'warning');
      expect(decoded['log'], 'app.test');
      expect(decoded['msg'], 'loaded 3 alerts');
      expect(DateTime.parse(decoded['ts'] as String).isUtc, isTrue);
      expect(decoded['seq'], isA<int>());
    });

    test('keeps multi-line stack traces on a single line', () {
      final line = formatter.format(
        LogRecord(
          Level.SEVERE,
          'boom',
          'app.test',
          StateError('bad state'),
          StackTrace.fromString('#0 one\n#1 two'),
        ),
      );

      expect('\n'.allMatches(line).length, 1);
      final decoded = jsonDecode(line.trim()) as Map<String, dynamic>;
      expect(decoded['err'], contains('bad state'));
      expect(decoded['stack'], contains('#1 two'));
    });
  });

  group('LogEntry', () {
    test('parses structured records', () {
      final entry = LogEntry.parse(
        '{"ts":"2026-12-06T14:50:12.345Z","lvl":"error","log":"app.x",'
        '"msg":"failed","err":"Timeout","stack":"#0","seq":7}',
      )!;

      expect(entry.time, DateTime.utc(2026, 12, 6, 14, 50, 12, 345));
      expect(entry.label, 'error');
      expect(entry.loggerName, 'app.x');
      expect(entry.message, 'failed');
      expect(entry.error, 'Timeout');
      expect(entry.sequence, 7);
      expect(entry.isStructured, isTrue);
    });

    test('falls back to raw text for non-JSON lines', () {
      final entry = LogEntry.parse('old plain text line')!;

      expect(entry.isStructured, isFalse);
      expect(entry.displayText, 'old plain text line');
    });

    test('ignores blank lines', () {
      expect(LogEntry.parse('   '), isNull);
    });
  });

  group('RotatingFileSink', () {
    test('rotates by size and never exceeds maxFiles', () async {
      final sink = RotatingFileSink(
        directory: tempDir,
        maxFileBytes: 400,
        maxFiles: 3,
      );

      for (var i = 0; i < 60; i++) {
        await sink.write(_record('entry number $i with some padding text'));
      }
      await sink.close();

      final files = tempDir
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.jsonl'))
          .toList();
      expect(files.length, lessThanOrEqualTo(3));
      expect(files.length, greaterThan(1), reason: 'should have rotated');

      final newest = File(sink.pathFor(0));
      expect(await newest.exists(), isTrue);
      expect(await newest.length(), lessThanOrEqualTo(400 + 200));

      final entries = await sink.readEntries(maxEntries: 1000);
      expect(entries.length, greaterThan(1));
      expect(entries.last.message, contains('entry number 59'));
      expect(entries.first.message, isNot(contains('entry number 0')));
    });

    test(
      'readEntries honours maxEntries and keeps chronological order',
      () async {
        final sink = RotatingFileSink(
          directory: tempDir,
          maxFileBytes: 1024 * 1024,
        );

        for (var i = 0; i < 20; i++) {
          await sink.write(_record('message $i'));
        }
        await sink.close();

        final entries = await sink.readEntries(maxEntries: 5);
        expect(entries.map((entry) => entry.message).toList(), [
          'message 15',
          'message 16',
          'message 17',
          'message 18',
          'message 19',
        ]);
      },
    );

    test('without rotation a sink never renames files', () async {
      final sink = RotatingFileSink(
        directory: tempDir,
        maxFileBytes: 200,
        allowRotation: false,
      );

      for (var i = 0; i < 20; i++) {
        await sink.write(_record('follower padding padding padding $i'));
      }
      await sink.close();

      final files = tempDir.listSync().whereType<File>().toList();
      expect(files, hasLength(1));
      expect(await File(sink.pathFor(0)).length(), greaterThan(200));
      final entries = await sink.readEntries(maxEntries: 100);
      expect(entries, isNotEmpty);
      expect(
        entries.last.message,
        contains('follower padding padding padding 19'),
      );
    });

    test('without rotation a sink follows the owner rotation', () async {
      final owner = RotatingFileSink(
        directory: tempDir,
        maxFileBytes: 250,
        maxFiles: 2,
      );
      final follower = RotatingFileSink(
        directory: tempDir,
        maxFileBytes: 250,
        maxFiles: 2,
        allowRotation: false,
      );

      expect(await File(follower.pathFor(0)).exists(), isFalse);

      await follower.write(_record('before the rotation'));
      for (var i = 0; i < 30; i++) {
        await owner.write(_record('owner padding padding padding $i'));
      }
      await follower.write(_record('after the rotation'));
      await owner.close();
      await follower.close();

      // A stale handle would have written into the rotated generation.
      final newest = await File(owner.pathFor(0)).readAsString();
      expect(newest, contains('after the rotation'));

      final entries = await follower.readEntries(maxEntries: 1000);
      expect(
        entries.map((entry) => entry.message),
        contains('after the rotation'),
      );
    });

    test('without rotation a sink keeps the file under a hard bound', () async {
      final sink = RotatingFileSink(
        directory: tempDir,
        maxFileBytes: 200,
        maxFiles: 2,
        allowRotation: false,
      );

      for (var i = 0; i < 40; i++) {
        await sink.write(_record('follower padding padding padding $i'));
      }
      await sink.close();

      expect(
        await File(sink.pathFor(0)).length(),
        lessThanOrEqualTo(200 * 2 + 200),
      );
      final entries = await sink.readEntries();
      expect(entries.last.message, contains('follower padding'));
      expect(entries.last.message, contains('39'));
    });

    test('clear removes all rotated files', () async {
      final sink = RotatingFileSink(directory: tempDir, maxFileBytes: 200);
      for (var i = 0; i < 20; i++) {
        await sink.write(_record('padding padding padding $i'));
      }
      await sink.close();
      await sink.clear();

      final files = tempDir.listSync().whereType<File>().toList();
      expect(files, isEmpty);
    });

    test('skips records below minLevel', () async {
      final sink = RotatingFileSink(
        directory: tempDir,
        minLevel: Level.WARNING,
      );
      await sink.write(_record('debug', level: Level.FINE));
      await sink.write(_record('warning', level: Level.WARNING));
      await sink.close();

      final entries = await sink.readEntries();
      expect(entries.map((entry) => entry.message), ['warning']);
    });
  });

  group('LogPipeline', () {
    test('drains queued records in order on flush', () async {
      final sink = _MemorySink();
      final pipeline = LogPipeline(
        sinks: [sink],
        flushDelay: const Duration(hours: 1),
      );

      for (var i = 0; i < 3; i++) {
        pipeline.add(_record('record $i'));
      }
      await pipeline.flush();

      expect(sink.records.map((r) => r.message), [
        'record 0',
        'record 1',
        'record 2',
      ]);
      await pipeline.close();
    });

    test('drops the oldest records instead of growing without bound', () async {
      final sink = _MemorySink();
      final pipeline = LogPipeline(
        sinks: [sink],
        maxQueue: 2,
        flushDelay: const Duration(hours: 1),
      );

      for (var i = 0; i < 5; i++) {
        pipeline.add(_record('record $i'));
      }
      await pipeline.flush();

      final messages = sink.records.map((r) => r.message).toList();
      expect(messages.first, contains('3 log entries dropped'));
      expect(messages.skip(1), ['record 3', 'record 4']);
      await pipeline.close();
    });

    test('ignores levels no sink accepts', () async {
      final sink = _MemorySink(minLevel: Level.INFO);
      final pipeline = LogPipeline(
        sinks: [sink],
        flushDelay: const Duration(hours: 1),
      );

      pipeline.add(_record('trace', level: Level.FINEST));
      await pipeline.flush();

      expect(sink.records, isEmpty);
      await pipeline.close();
    });

    test('a failing sink does not break the pipeline', () async {
      final failing = _MemorySink()..failWrites = true;
      final working = _MemorySink();
      final pipeline = LogPipeline(
        sinks: [failing, working],
        flushDelay: const Duration(hours: 1),
      );

      pipeline.add(_record('still delivered'));
      await pipeline.flush();

      expect(working.records.map((r) => r.message), ['still delivered']);
      await pipeline.close();
    });

    test('close flushes and closes every sink', () async {
      final sink = _MemorySink();
      final pipeline = LogPipeline(
        sinks: [sink],
        flushDelay: const Duration(hours: 1),
      );

      pipeline.add(_record('last words'));
      await pipeline.close();

      expect(sink.records.map((r) => r.message), ['last words']);
      expect(sink.flushes, greaterThan(0));
      expect(sink.closes, 1);
    });
  });

  group('AppLogger', () {
    test('writes JSONL to disk, reads it back and clears it', () async {
      final previousLevel = Logger.root.level;
      addTearDown(() async {
        await AppLogger.dispose();
        Logger.root.level = previousLevel;
      });

      await AppLogger.init(directory: tempDir, console: false);
      expect(AppLogger.isInitialized, isTrue);
      expect(AppLogger.logFilePath, contains('app.jsonl'));

      Logger('app.integration').warning('hello from the integration test');
      await AppLogger.flush();

      final entries = await AppLogger.readEntries();
      expect(entries, isNotEmpty);
      expect(entries.last.message, 'hello from the integration test');
      expect(entries.last.loggerName, 'app.integration');
      expect(entries.last.label, 'warning');

      await AppLogger.clear();
      expect(await AppLogger.readEntries(), isEmpty);
    });

    test('honours the runtime minimum level', () async {
      final previousLevel = Logger.root.level;
      addTearDown(() async {
        await AppLogger.dispose();
        Logger.root.level = previousLevel;
      });

      await AppLogger.init(directory: tempDir, console: false);
      AppLogger.setMinimumLevel(Level.WARNING);

      Logger('app.integration').info('should be dropped');
      Logger('app.integration').warning('should be kept');
      await AppLogger.flush();

      final messages = (await AppLogger.readEntries())
          .map((entry) => entry.message)
          .toList();
      expect(messages, ['should be kept']);
    });

    test('runs without owning rotation in a background isolate', () async {
      final previousLevel = Logger.root.level;
      addTearDown(() async {
        await AppLogger.dispose();
        Logger.root.level = previousLevel;
      });

      await AppLogger.init(
        directory: tempDir,
        console: false,
        allowRotation: false,
      );

      expect(AppLogger.fileSink, isNotNull);
      expect(AppLogger.fileSink!.allowRotation, isFalse);

      Logger('app.integration').info('record from a background isolate');
      await AppLogger.flush();

      final entries = await AppLogger.readEntries();
      expect(
        entries.map((entry) => entry.message),
        contains('record from a background isolate'),
      );
    });

    test('level labels round-trip through the preference value', () {
      expect(levelFromLabel('trace'), Level.FINEST);
      expect(levelFromLabel('debug'), Level.FINE);
      expect(levelFromLabel('info'), Level.INFO);
      expect(levelFromLabel('warning'), Level.WARNING);
      expect(levelFromLabel('error'), Level.SEVERE);
      expect(levelFromLabel('nonsense'), Level.INFO);
      for (final label in ['trace', 'debug', 'info', 'warning', 'error']) {
        expect(levelLabel(levelFromLabel(label)), label);
      }
    });
  });
}
