import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_error_logger.dart';
import 'package:foss_warn/class/class_user_preferences.dart';
import 'package:foss_warn/class/class_warn_message.dart';
import 'package:path_provider/path_provider.dart';

/// The archived alerts are held in a single JSON file on disk.
///
/// This store is the only entry point for reading and writing the archive:
///  - every mutation goes through a serialized queue (single writer), so two
///    concurrent polling cycles can never corrupt the file,
///  - writing is atomic (write to temporary file, then rename), so a crash in
///    the middle cannot leave a half-written JSON behind,
///  - alerts are deduplicated by their FPAS id so a re-fetched alert is not
///    appended twice,
///  - alerts older than [retentionMonths] are pruned on read and on write,
///  - a corrupted file is backed up instead of silently overwritten with a
///    single alert.
class AlertArchiveStore {
  AlertArchiveStore({
    required this._file,
    required this._retentionMonths,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final File _file;

  /// The retention is read on every access, so changing the setting in the app
  /// is applied to the next write/read without restarting.
  final int Function() _retentionMonths;
  final DateTime Function() _clock;

  /// The file the archive is stored in (used by tests).
  @visibleForTesting
  File get file => _file;

  /// Serializes every read and write. Operations are chained so that a new
  /// action always starts after the previous one finished.
  Future<void> _queue = Future.value();

  /// Runs [action] after every previously scheduled action completed.
  Future<T> _serialized<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    // keep the queue alive even when a single operation fails
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Logs through [ErrorLogger] without ever throwing: a failing log write
  /// must not break the archive recovery path.
  Future<void> _log(String context, String message) async {
    try {
      await ErrorLogger.writeLog("class_alert_archive", context, message);
    } catch (_) {
      // logging is best-effort
    }
  }

  /// Returns all archived alerts, newest first, after applying the retention
  /// policy. Never throws: a broken or missing file results in an empty list.
  Future<List<WarnMessage>> read() => _serialized(() => _readFromDisk());

  /// Stores [alert] unless an alert with the same FPAS id is already archived.
  Future<void> add(WarnMessage alert) => _serialized(() => _add(alert));

  /// Deletes the archive file, so the next [read] returns an empty list.
  Future<void> delete() => _serialized(() => _delete());

  Future<List<WarnMessage>> _readFromDisk() async {
    if (!await _file.exists()) {
      return [];
    }

    String content;
    try {
      content = await _file.readAsString();
    } catch (e) {
      // The file could not be read at all (permissions, I/O error, ...).
      // Treat it like corruption: quarantine it before anything else writes
      // over it, otherwise the new archive file would silently replace the
      // unreadable one and its content would be lost forever.
      await _log("read archive content", e.toString());
      await _backupCorruptFile();
      return [];
    }

    if (content.trim().isEmpty) {
      return [];
    }

    final List<WarnMessage> alerts = [];
    try {
      final decoded = jsonDecode(content);
      if (decoded is! List) {
        throw const FormatException("archive root is not a list");
      }
      for (final item in decoded) {
        if (item is! Map<String, dynamic>) continue;
        try {
          alerts.add(WarnMessage.fromJsonFromStorage(item));
        } catch (e) {
          await _log("parse archived alert", e.toString());
          // skip one unreadable entry instead of failing the whole archive
        }
      }
    } catch (e) {
      // The file is broken. Back it up so no data is lost silently and start
      // with an empty archive.
      await _log("decode archive", e.toString());
      await _backupCorruptFile();
      return [];
    }

    return _newestFirst(
      applyRetention(
        alerts,
        retentionMonths: _retentionMonths(),
        now: _clock(),
      ),
    );
  }

  Future<void> _add(WarnMessage alert) async {
    final alerts = await _readFromDisk();
    // deduplicate by FPAS id: the same alert must not be archived twice
    if (alerts.any((existing) => existing.fpasId == alert.fpasId)) {
      return;
    }
    alerts.add(alert);
    final pruned = applyRetention(
      alerts,
      retentionMonths: _retentionMonths(),
      now: _clock(),
    );
    await _writeAtomically(pruned);
  }

  Future<void> _delete() async {
    try {
      if (await _file.exists()) {
        await _file.delete();
      }
    } catch (e) {
      await _log("delete archive", e.toString());
    }
  }

  /// Writes [alerts] to a temporary file and renames it over the real archive
  /// file. On the same filesystem `rename` is atomic, so a reader either sees
  /// the old or the new content - never a partially written file.
  ///
  /// Some platforms refuse to rename over an existing file. In that case we
  /// fall back to a plain copy that replaces the archive. Unlike the rename,
  /// the fallback is not atomic, but it still leaves a readable file behind.
  ///
  /// A write is only reported as successful once a complete new content
  /// actually replaced the archive file, and the temporary file is removed in
  /// every path so a failed write cannot leave an orphaned `.tmp` next to a
  /// stale archive.
  Future<void> _writeAtomically(List<WarnMessage> alerts) async {
    final tmp = File("${_file.path}.tmp");
    final encoded = jsonEncode([for (final alert in alerts) alert.toJson()]);
    await tmp.writeAsString(encoded, flush: true);

    try {
      await tmp.rename(_file.path);
    } catch (e) {
      // Rename over an existing file is not supported everywhere. Fall back to
      // copy + delete.
      await _log("atomic rename failed, using copy fallback", e.toString());
      try {
        await tmp.copy(_file.path);
      } catch (copyError) {
        await _log("archive write fallback failed", copyError.toString());
        // the archive file was never updated - report the actual failure
        await _deleteQuietly(tmp);
        rethrow;
      }
    }

    // The archive file was updated. Best-effort removal of the temporary file
    // (after a successful rename it is gone already).
    await _deleteQuietly(tmp);
  }

  /// Deletes [file] best-effort and throttles the error through the log, so a
  /// failing cleanup can never break the archive write path.
  Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      await _log("delete ${file.path}", e.toString());
    }
  }

  Future<void> _backupCorruptFile() async {
    try {
      if (!await _file.exists()) {
        return;
      }
      final backup = File(
        "${_file.path}.corrupt-${_clock().millisecondsSinceEpoch}",
      );
      await _file.rename(backup.path);
    } catch (e) {
      await _log("backup corrupt archive", e.toString());
    }
  }
}

/// Removes every alert whose `sent` timestamp is older than
/// [retentionMonths]. A value of `0` keeps everything. Entries whose `sent`
/// cannot be parsed are kept (fail-open) so a broken timestamp never deletes
/// data.
List<WarnMessage> applyRetention(
  List<WarnMessage> alerts, {
  required int retentionMonths,
  required DateTime now,
}) {
  if (retentionMonths <= 0) {
    return List.of(alerts);
  }
  final cutoff = now.subtract(Duration(days: 30 * retentionMonths));
  final result = <WarnMessage>[];
  for (final alert in alerts) {
    final sent = DateTime.tryParse(alert.sent);
    if (sent == null || sent.isAfter(cutoff)) {
      result.add(alert);
    }
  }
  return result;
}

/// Sorts [alerts] by their `sent` timestamp, newest first. Entries whose
/// `sent` cannot be parsed go last so a broken timestamp cannot hide newer
/// alerts.
List<WarnMessage> _newestFirst(List<WarnMessage> alerts) {
  final sorted = List.of(alerts);
  sorted.sort((a, b) {
    final aDate = DateTime.tryParse(a.sent);
    final bDate = DateTime.tryParse(b.sent);
    if (aDate == null && bDate == null) return 0;
    if (aDate == null) return 1;
    if (bDate == null) return -1;
    return bDate.compareTo(aDate);
  });
  return sorted;
}

/// Gives access to the [AlertArchiveStore] for the current device. The store
/// is created lazily and lives for the whole app, so read/write operations
/// from polling and from the archive view share the same write queue. The
/// retention setting is read on every access, so changing it takes effect
/// immediately without the store having to be recreated.
final alertArchiveStoreProvider = FutureProvider<AlertArchiveStore>((
  ref,
) async {
  // Keep the retention in a local variable instead of reading it through the
  // provider Ref later. The Ref is disposed with the container, but an archive
  // write started before that can still be in flight.
  var retentionMonths = ref
      .read(userPreferencesProvider)
      .alertArchiveRetentionMonths;
  ref.listen(
    userPreferencesProvider.select(
      (preferences) => preferences.alertArchiveRetentionMonths,
    ),
    (_, next) => retentionMonths = next,
  );

  return AlertArchiveStore(
    file: File(await _archiveFilePath()),
    retentionMonths: () => retentionMonths,
  );
});

/// Directory the archive (and the error log) is stored in. Android uses the
/// app documents directory, other platforms the support directory.
Future<String> _archiveFilePath() async {
  var directory = await getApplicationSupportDirectory();
  if (Platform.isAndroid) {
    directory = await getApplicationDocumentsDirectory();
  }
  return "${directory.path}/${UserPreferences.alertArchivePath}";
}
