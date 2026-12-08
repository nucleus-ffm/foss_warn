import 'dart:convert';

import 'package:logging/logging.dart';

import 'log_sink.dart';

/// One parsed line of the JSONL log.
///
/// Parsing is deliberately fail-soft: a line that is not valid JSON (for
/// example a leftover record from an older app version) is still shown in the
/// viewer, just without structure.
class LogEntry {
  const LogEntry({
    required this.raw,
    this.time,
    this.level = Level.INFO,
    this.loggerName = '',
    this.message = '',
    this.error,
    this.stackTrace,
    this.sequence,
  });

  final String raw;
  final DateTime? time;
  final Level level;
  final String loggerName;
  final String message;
  final String? error;
  final String? stackTrace;
  final int? sequence;

  bool get isStructured => time != null;

  String get label => levelLabel(level);

  /// Human readable single-line rendering, used for sharing and for the
  /// compact view in the error dialog.
  String get displayText {
    if (!isStructured) return raw;
    final buffer = StringBuffer('${time!.toLocal().toIso8601String()} ')
      ..write(label.toUpperCase().padRight(7))
      ..write(loggerName.isEmpty ? '' : '$loggerName: ')
      ..write(message);
    if (error != null && error!.isNotEmpty) {
      buffer.write(' (error: $error)');
    }
    return buffer.toString();
  }

  static LogEntry? parse(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return null;

    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map<String, dynamic>) {
        return LogEntry(raw: line, message: line);
      }
      final label = decoded['lvl'];
      final timestamp = decoded['ts'];
      final sequence = decoded['seq'];
      return LogEntry(
        raw: line,
        time: timestamp is String ? DateTime.tryParse(timestamp) : null,
        level: levelFromLabel(label is String ? label : 'info'),
        loggerName: decoded['log'] is String ? decoded['log'] as String : '',
        message: decoded['msg']?.toString() ?? '',
        error: decoded['err']?.toString(),
        stackTrace: decoded['stack']?.toString(),
        sequence: sequence is int ? sequence : null,
      );
    } on FormatException {
      return LogEntry(raw: line, message: line);
    }
  }

  static List<LogEntry> parseAll(Iterable<String> lines) {
    return lines.map(parse).whereType<LogEntry>().toList(growable: false);
  }
}
