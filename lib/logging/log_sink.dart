import 'package:logging/logging.dart';

/// A destination for log records.
///
/// Sinks are driven by [LogPipeline], which serialises all writes on a single
/// async loop. A sink must therefore never assume that it is called
/// concurrently, but it also must not block for long: the whole pipeline is
/// bandwidth-limited by the slowest sink.
abstract class LogSink {
  LogSink({this.minLevel = Level.INFO});

  /// Records below this level are ignored by the sink.
  final Level minLevel;

  bool accepts(Level level) => level >= minLevel;

  Future<void> write(LogRecord record);

  Future<void> flush();

  Future<void> close();
}

/// Stable label for a [Level].
///
/// These labels are part of the on-disk JSONL format and are used by the log
/// viewer for filtering and colouring, so they must not change even if
/// `package:logging` renames its levels.
String levelLabel(Level level) {
  if (level >= Level.SHOUT) return 'fatal';
  if (level >= Level.SEVERE) return 'error';
  if (level >= Level.WARNING) return 'warning';
  if (level >= Level.INFO) return 'info';
  if (level >= Level.FINE) return 'debug';
  return 'trace';
}

/// Inverse of [levelLabel]. Unknown labels fall back to [Level.INFO].
Level levelFromLabel(String label) {
  switch (label) {
    case 'fatal':
      return Level.SHOUT;
    case 'error':
      return Level.SEVERE;
    case 'warning':
      return Level.WARNING;
    case 'debug':
      return Level.FINE;
    case 'trace':
      return Level.FINEST;
    case 'info':
    default:
      return Level.INFO;
  }
}
