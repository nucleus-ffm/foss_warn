import 'dart:convert';
import 'dart:io';

import 'package:logging/logging.dart';

import 'jsonl_formatter.dart';
import 'log_entry.dart';
import 'log_sink.dart';

/// Appends JSONL records to a size-bounded set of rotating files.
///
/// Layout with [maxFiles] = 3:
///
/// ```
/// app.jsonl    newest
/// app.1.jsonl
/// app.2.jsonl  oldest
/// ```
///
/// Rotation happens by byte count tracked in memory, so a write never needs a
/// `stat()` syscall. The file handle is kept open and flushed in batches by
/// [LogPipeline]; opening and closing the file per record is what made the old
/// `ErrorLogger` slow and lossy.
class RotatingFileSink extends LogSink {
  RotatingFileSink({
    required this.directory,
    this.fileName = 'app.jsonl',
    this.maxFileBytes = 512 * 1024,
    this.maxFiles = 3,
    super.minLevel,
    this.formatter = const JsonlFormatter(),
  }) : assert(maxFileBytes > 0),
       assert(maxFiles >= 1);

  final Directory directory;
  final String fileName;
  final int maxFileBytes;
  final int maxFiles;
  final JsonlFormatter formatter;

  IOSink? _sink;
  File? _current;
  int _bytes = 0;
  bool _open = false;

  /// Path of the [index]-th file, `0` being the newest.
  String pathFor(int index) {
    if (index == 0) return '${directory.path}/$fileName';
    final dot = fileName.lastIndexOf('.');
    if (dot <= 0) return '${directory.path}/$fileName.$index';
    final base = fileName.substring(0, dot);
    final extension = fileName.substring(dot);
    return '${directory.path}/$base.$index$extension';
  }

  Future<void> open() async {
    if (_open) return;
    await directory.create(recursive: true);
    _current = File(pathFor(0));
    await _current!.create(recursive: true);
    _bytes = await _current!.length();
    _sink = _current!.openWrite(mode: FileMode.append);
    _open = true;
  }

  @override
  Future<void> write(LogRecord record) async {
    if (!accepts(record.level)) return;
    await open();

    final line = formatter.format(record);
    final bytes = utf8.encode(line);
    if (_bytes > 0 && _bytes + bytes.length > maxFileBytes) {
      await _rotate();
    }

    _sink!.add(bytes);
    _bytes += bytes.length;
  }

  @override
  Future<void> flush() async {
    final sink = _sink;
    if (sink == null) return;
    try {
      await sink.flush();
    } catch (_) {
      // A broken sink must never take down the caller. The next write will
      // reopen the file.
      await _closeQuietly();
    }
  }

  @override
  Future<void> close() async {
    await _closeQuietly();
  }

  /// Deletes all rotated files and truncates the current one.
  Future<void> clear() async {
    await _closeQuietly();
    for (var i = 0; i < maxFiles; i++) {
      final file = File(pathFor(i));
      if (await file.exists()) {
        await file.delete();
      }
    }
    _bytes = 0;
    _open = false;
  }

  /// Reads up to [maxEntries] records, oldest first.
  ///
  /// Only a bounded tail of the newest file is read, so the viewer stays fast
  /// even if the file was written by an older, unbounded implementation.
  Future<List<LogEntry>> readEntries({
    int maxEntries = 2000,
    int maxBytesPerFile = 1024 * 1024,
  }) async {
    final perFile = <List<LogEntry>>[];

    for (var i = 0; i < maxFiles; i++) {
      final file = File(pathFor(i));
      if (!await file.exists()) continue;
      final text = await _readTail(file, maxBytes: maxBytesPerFile);
      final lines = text.split('\n').where((line) => line.trim().isNotEmpty);
      perFile.add(LogEntry.parseAll(lines));
    }

    // Newest file first -> reverse so the result is ordered oldest to newest.
    final result = <LogEntry>[];
    for (final entries in perFile.reversed) {
      result.addAll(entries);
    }
    if (result.length > maxEntries) {
      return result.sublist(result.length - maxEntries);
    }
    return result;
  }

  Future<void> _rotate() async {
    if (maxFiles == 1) {
      await _closeQuietly();
      final file = File(pathFor(0));
      if (await file.exists()) await file.delete();
      await file.create(recursive: true);
      _bytes = 0;
      _sink = file.openWrite(mode: FileMode.append);
      _open = true;
      return;
    }

    // Close first: some platforms refuse to rename an open file.
    await _closeQuietly();

    final oldest = File(pathFor(maxFiles - 1));
    if (await oldest.exists()) await oldest.delete();

    for (var i = maxFiles - 2; i >= 1; i--) {
      final file = File(pathFor(i));
      if (await file.exists()) await file.rename(pathFor(i + 1));
    }

    final current = File(pathFor(0));
    if (await current.exists()) await current.rename(pathFor(1));
    await current.create(recursive: true);

    _bytes = 0;
    _sink = current.openWrite(mode: FileMode.append);
    _open = true;
  }

  Future<void> _closeQuietly() async {
    final sink = _sink;
    _sink = null;
    _open = false;
    if (sink == null) return;
    try {
      await sink.flush();
    } catch (_) {}
    try {
      await sink.close();
    } catch (_) {}
  }

  static Future<String> _readTail(File file, {required int maxBytes}) async {
    final randomAccess = await file.open();
    try {
      final length = await randomAccess.length();
      final start = length > maxBytes ? length - maxBytes : 0;
      await randomAccess.setPosition(start);
      final bytes = await randomAccess.read(length - start);
      var text = utf8.decode(bytes, allowMalformed: true);
      if (start > 0) {
        // The first line is probably cut in half; drop it.
        final newline = text.indexOf('\n');
        if (newline >= 0) text = text.substring(newline + 1);
      }
      return text;
    } finally {
      await randomAccess.close();
    }
  }
}
