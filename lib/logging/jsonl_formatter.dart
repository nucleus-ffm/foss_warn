import 'dart:convert';

import 'package:logging/logging.dart';

import 'log_sink.dart';

/// Serialises a [LogRecord] as a single JSON line.
///
/// One record is always exactly one line: newlines in messages or stack
/// traces are escaped by [jsonEncode]. That keeps the file append-friendly,
/// tail-able and cheap to render line by line in the viewer.
class JsonlFormatter {
  const JsonlFormatter();

  String format(LogRecord record) {
    final json = <String, Object?>{
      'ts': record.time.toUtc().toIso8601String(),
      'lvl': levelLabel(record.level),
      'log': record.loggerName,
      'msg': record.message.toString(),
      'seq': record.sequenceNumber,
    };
    if (record.error != null) {
      json['err'] = record.error.toString();
    }
    if (record.stackTrace != null) {
      json['stack'] = record.stackTrace.toString();
    }
    return '${jsonEncode(json)}\n';
  }
}
