import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:logging/logging.dart';
import 'package:path_provider/path_provider.dart';

import 'console_sink.dart';
import 'log_entry.dart';
import 'log_pipeline.dart';
import 'log_sink.dart';
import 'rotating_file_sink.dart';

/// The one place that wires `package:logging` to the app's sinks.
///
/// Call [init] once from `main()` before `runApp`, then use ordinary named
/// loggers everywhere:
///
/// ```dart
/// final _log = Logger('app.warnings');
/// _log.info('loaded ${alerts.length} alerts');
/// _log.severe('failed to parse alert', error, stackTrace);
/// ```
///
/// Named loggers give every record a subsystem without threading a context
/// string through the call site, and they can be filtered per subsystem.
class AppLogger {
  AppLogger._();

  static const String loggerPrefix = 'app';
  static const String defaultFileName = 'app.jsonl';

  /// SharedPreferences key for the minimum level chosen in the dev settings.
  static const String logLevelPreferenceKey = 'logLevel';

  static LogPipeline? _pipeline;
  static RotatingFileSink? _fileSink;
  static StreamSubscription<LogRecord>? _subscription;
  static _LogLifecycleObserver? _lifecycleObserver;
  static bool _initialized = false;
  static bool _errorHandlersInstalled = false;

  static bool get isInitialized => _initialized;

  /// The rotating file sink, or `null` if file logging is unavailable.
  static RotatingFileSink? get fileSink => _fileSink;

  /// Absolute path of the newest log file, for sharing via `share_plus`.
  static String? get logFilePath => _fileSink?.pathFor(0);

  static Level get minimumLevel => Logger.root.level;

  /// A logger whose name is prefixed with `app.`.
  static Logger logger(String name) => Logger('$loggerPrefix.$name');

  /// Initialises logging. Safe to call more than once.
  ///
  /// [directory] is injectable so tests do not need the platform plugin.
  /// When the file sink cannot be created the app keeps running with console
  /// logging only; logging must never be a startup blocker.
  ///
  /// [allowRotation] must be `false` in background isolates: only the root
  /// isolate may rename log files, otherwise an isolate's still-open handle
  /// writes into an already rotated file.
  static Future<void> init({
    Directory? directory,
    bool console = !kReleaseMode,
    bool allowRotation = true,
    Level level = kReleaseMode ? Level.INFO : Level.FINEST,
  }) async {
    if (_initialized) {
      setMinimumLevel(level);
      return;
    }

    // Must be set before the first named Logger is created so that per-logger
    // levels are inherited from the root logger.
    hierarchicalLoggingEnabled = true;
    Logger.root.level = level;

    final sinks = <LogSink>[if (console) ConsoleSink(minLevel: Level.FINEST)];

    try {
      final logDirectory = directory ?? await getApplicationSupportDirectory();
      final fileSink = RotatingFileSink(
        directory: logDirectory,
        fileName: defaultFileName,
        allowRotation: allowRotation,
        // The root logger already filters; the sink must not hide
        // records after the user lowers the level in dev settings.
        minLevel: Level.FINEST,
      );
      if (allowRotation) {
        await fileSink.open();
      }
      _fileSink = fileSink;
      sinks.add(fileSink);
    } catch (error, stackTrace) {
      // No usable directory (e.g. in a unit test without the plugin).
      debugPrint('AppLogger: file logging disabled: $error\n$stackTrace');
    }

    final pipeline = LogPipeline(sinks: sinks);
    _pipeline = pipeline;
    _subscription = Logger.root.onRecord.listen(pipeline.add);
    _initialized = true;
  }

  /// Changes the global threshold at runtime (used by the dev settings).
  static void setMinimumLevel(Level level) {
    Logger.root.level = level;
  }

  /// Routes framework and uncaught async errors into the log.
  static void installErrorHandlers() {
    if (_errorHandlersInstalled) return;
    _errorHandlersInstalled = true;

    final log = logger('errors');

    FlutterError.onError = (details) {
      log.severe('Uncaught framework error', details.exception, details.stack);
      // Keep the red screen / console output in debug mode.
      FlutterError.presentError(details);
    };

    PlatformDispatcher.instance.onError = (error, stackTrace) {
      log.severe('Uncaught asynchronous error', error, stackTrace);
      // The error is handled (logged); do not crash the isolate.
      return true;
    };
  }

  /// Flushes the log when the app goes to the background or is detached, so a
  /// process kill does not swallow the last records.
  static void installLifecycleFlush() {
    if (_lifecycleObserver != null) return;
    final observer = _LogLifecycleObserver();
    _lifecycleObserver = observer;
    WidgetsBinding.instance.addObserver(observer);
  }

  /// Drains queued records and flushes all sinks.
  static Future<void> flush() async {
    await _pipeline?.flush();
  }

  /// Reads the most recent [maxEntries] records, oldest first.
  static Future<List<LogEntry>> readEntries({int maxEntries = 2000}) async {
    final fileSink = _fileSink;
    if (fileSink == null) return const [];
    return fileSink.readEntries(maxEntries: maxEntries);
  }

  /// Deletes all log files.
  static Future<void> clear() async {
    await _pipeline?.flush();
    await _fileSink?.clear();
  }

  /// Stops logging and releases the file handle. Mainly for tests.
  static Future<void> dispose() async {
    final observer = _lifecycleObserver;
    if (observer != null) {
      WidgetsBinding.instance.removeObserver(observer);
      _lifecycleObserver = null;
    }
    await _subscription?.cancel();
    _subscription = null;
    await _pipeline?.close();
    _pipeline = null;
    _fileSink = null;
    _initialized = false;
  }
}

class _LogLifecycleObserver with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(AppLogger.flush());
    }
  }
}
