/// Structured logging for the app.
///
/// Use a named logger per subsystem and let `AppLogger` handle the pipeline:
///
/// ```dart
/// import 'package:foss_warn/logging.dart';
///
/// final _log = Logger('app.warnings');
///
/// _log.info('loaded ${alerts.length} alerts');
/// _log.warning('alert ${id} has no geometry');
/// _log.severe('failed to parse alert', error, stackTrace);
/// ```
///
/// Records are written as JSON Lines to a size-bounded rotating file.
library;

export 'package:logging/logging.dart' show Level, LogRecord, Logger;

export 'logging/app_logging.dart';
export 'logging/log_entry.dart';
export 'logging/log_sink.dart' show levelFromLabel, levelLabel;
export 'logging/rotating_file_sink.dart' show RotatingFileSink;
