import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import 'log_sink.dart';

/// Writes human readable records to the platform console.
///
/// Only meant for development builds: [AppLogger] does not install it in
/// release mode. The raw JSONL file is the machine readable source of truth.
class ConsoleSink extends LogSink {
  ConsoleSink({super.minLevel = Level.FINE});

  @override
  Future<void> write(LogRecord record) async {
    if (!accepts(record.level)) return;

    final buffer = StringBuffer('${_timestamp(record.time)} ')
      ..write(levelLabel(record.level).toUpperCase().padRight(7))
      ..write(record.loggerName.isEmpty ? '' : '${record.loggerName}: ')
      ..write(record.message);
    if (record.error != null) {
      buffer.write(' (error: ${record.error})');
    }
    if (record.stackTrace != null) {
      buffer.write('\n${record.stackTrace}');
    }

    // The only allowed debugPrint in lib/: a console sink is exactly what it
    // is for. Everything else goes through package:logging.
    debugPrint(buffer.toString());
  }

  @override
  Future<void> flush() async {}

  @override
  Future<void> close() async {}

  static String _timestamp(DateTime time) {
    final local = time.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(local.hour)}:${two(local.minute)}:${two(local.second)}.'
        '${local.millisecond.toString().padLeft(3, '0')}';
  }
}
