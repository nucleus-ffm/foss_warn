import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import 'log_sink.dart';

/// The single writer that sits between `package:logging` and the sinks.
///
/// Records are buffered in a bounded queue and drained by one async loop.
/// This keeps file writes off the hot path of the caller, preserves ordering
/// and guarantees that a full disk or a slow share cannot block the UI.
class LogPipeline {
  LogPipeline({
    required List<LogSink> sinks,
    this.maxQueue = 5000,
    this.flushDelay = const Duration(milliseconds: 300),
  }) : _sinks = List.unmodifiable(sinks);

  final List<LogSink> _sinks;
  final int maxQueue;
  final Duration flushDelay;

  final ListQueue<LogRecord> _queue = ListQueue();
  int _dropped = 0;
  bool _closing = false;
  Timer? _scheduledDrain;
  Future<void>? _activeDrain;
  bool _reportedFailure = false;

  List<LogSink> get sinks => _sinks;

  /// Enqueues a record. Never throws and never awaits I/O.
  void add(LogRecord record) {
    if (_closing) return;
    if (!_sinks.any((sink) => sink.accepts(record.level))) return;

    if (_queue.length >= maxQueue) {
      _queue.removeFirst();
      _dropped++;
    }
    _queue.add(record);
    _scheduledDrain ??= Timer(flushDelay, () {
      _scheduledDrain = null;
      unawaited(_drain());
    });
  }

  /// Drains everything and flushes the sinks. Safe to call at any time.
  Future<void> flush() async {
    _scheduledDrain?.cancel();
    _scheduledDrain = null;
    // A drain that is already running may have left records behind that were
    // enqueued after its final check, so loop until the queue stays empty.
    while (_queue.isNotEmpty) {
      await _drain();
    }
    final active = _activeDrain;
    if (active != null) await active;
    for (final sink in _sinks) {
      try {
        await sink.flush();
      } catch (_) {}
    }
  }

  /// Stops accepting records, drains the queue and closes all sinks.
  Future<void> close() async {
    _closing = true;
    await flush();
    for (final sink in _sinks) {
      try {
        await sink.close();
      } catch (_) {}
    }
  }

  Future<void> _drain() {
    final active = _activeDrain;
    if (active != null) return active;

    final future = _runDrain();
    _activeDrain = future;
    return future.whenComplete(() {
      if (identical(_activeDrain, future)) _activeDrain = null;
    });
  }

  Future<void> _runDrain() async {
    while (_queue.isNotEmpty) {
      final batch = <LogRecord>[];
      while (_queue.isNotEmpty) {
        batch.add(_queue.removeFirst());
      }

      if (_dropped > 0) {
        final dropped = _dropped;
        _dropped = 0;
        batch.insert(
          0,
          LogRecord(
            Level.WARNING,
            '$dropped log entries dropped (buffer full)',
            'app.logging',
          ),
        );
      }

      for (final sink in _sinks) {
        for (final record in batch) {
          try {
            await sink.write(record);
          } catch (error, stackTrace) {
            _reportSinkFailure(sink, error, stackTrace);
          }
        }
        try {
          await sink.flush();
        } catch (error, stackTrace) {
          _reportSinkFailure(sink, error, stackTrace);
        }
      }
    }
  }

  void _reportSinkFailure(LogSink sink, Object error, StackTrace stackTrace) {
    // Reporting this through the logger would recurse into this pipeline.
    // Console output is the only safe escape hatch, and only once per sink
    // type to avoid spamming.
    if (_reportedFailure) return;
    _reportedFailure = true;
    debugPrint('LogPipeline: ${sink.runtimeType} failed: $error\n$stackTrace');
  }
}
