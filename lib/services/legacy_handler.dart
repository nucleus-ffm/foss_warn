import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_user_preferences.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import '../widgets/dialogs/update_dialog.dart';

import 'package:foss_warn/logging.dart';

final _log = Logger('app.legacy_handler');

/// File name of the unstructured log written by the pre-JSONL `ErrorLogger`.
const String _legacyLogFileName = 'errorLog.txt';

/// Set once the legacy log has been imported or found to be absent, so the
/// migration does not run on every start.
const String _legacyLogImportedKey = 'legacyErrorLogImported';

/// This handler should allow a smooth transition from one version to another.
/// This handler checks if there are old settings that need to be reset or migrated.
/// After a reset, the user should be informed.
Future<void> legacyHandler() async {
  var preferences = SharedPreferencesState.instance;
  PackageInfo packageInfo = await PackageInfo.fromPlatform();
  try {
    int currentVersionCode = int.parse(packageInfo.buildNumber);
    if (preferences.containsKey("previousInstalledVersionCode")) {
      // we have a version information. This is an update

      int previousVersionCode = preferences.getInt(
        "previousInstalledVersionCode",
      )!;
      if (previousVersionCode < currentVersionCode) {
        if (previousVersionCode <= 33) {
          //version 8.x.x or smaller
          // this is a major update. This requires user attention and we need to reset the entire app
          // clear all old settings to make place for the new app version
          preferences.clear();
        }

        if (previousVersionCode < 42) {
          preferences.setBool("showUpdateDialog", true);
        }

        if (previousVersionCode < 44) {
          // we let the software handle https now so the user don't has to deal with that anymore
          // but we need to adapt the stored address to remove the http scheme
          String? serverUrl = preferences.getString("fossPublicAlertServerUrl");
          if (serverUrl != null && serverUrl.toLowerCase().startsWith("http")) {
            serverUrl = serverUrl.replaceAll("http://", "");
            serverUrl = serverUrl.replaceAll("https://", "");
            preferences.setString("fossPublicAlertServerUrl", serverUrl);
          }
          // remove legacy parameter from storage
          if (preferences.getBool("areWarningsFromCache") != null) {
            preferences.remove("areWarningsFromCache");
          }
        }
      }
    }
    // migration complete or new installation. Set previousInstalledVersionCode to current version
    preferences.setInt("previousInstalledVersionCode", currentVersionCode);
  } catch (e, stackTrace) {
    // catch everything from the legacy handler to prevent interrupting the user
    _log.warning("Migration from an old version failed", e, stackTrace);
  }

  try {
    await importLegacyErrorLog();
  } catch (e, stackTrace) {
    // Logging must never block startup, so a failed import only gets logged.
    _log.warning("Could not import the legacy error log", e, stackTrace);
  }
}

/// Imports the old `errorLog.txt` (one plain-text record per line/block) into
/// the structured log, then deletes it.
///
/// The old logger wrote a differently located file on Android, so both the
/// support and the documents directory are checked. The migration is
/// idempotent: a preference flag prevents a second import if deleting the file
/// failed after the records were flushed.
///
/// [directories] exists for tests; production callers leave it null.
@visibleForTesting
Future<int> importLegacyErrorLog({List<Directory>? directories}) async {
  final preferences = SharedPreferencesState.instance;
  if (preferences.getBool(_legacyLogImportedKey) == true) {
    await _deleteLegacyLogFiles(directories);
    return 0;
  }

  // Without a file sink the records would be dropped, so keep the old file.
  if (AppLogger.fileSink == null) {
    _log.warning("File logging unavailable, keeping the legacy error log");
    return 0;
  }

  final candidates = <File>[];
  var scanComplete = true;

  if (directories != null) {
    candidates.addAll(
      directories.map(
        (directory) => File('${directory.path}/$_legacyLogFileName'),
      ),
    );
  } else {
    try {
      final supportDirectory = await getApplicationSupportDirectory();
      candidates.add(File('${supportDirectory.path}/$_legacyLogFileName'));
    } catch (e, stackTrace) {
      scanComplete = false;
      _log.warning("Could not locate the support directory", e, stackTrace);
    }

    if (Platform.isAndroid) {
      try {
        final documentsDirectory = await getApplicationDocumentsDirectory();
        candidates.add(File('${documentsDirectory.path}/$_legacyLogFileName'));
      } catch (e, stackTrace) {
        scanComplete = false;
        _log.warning("Could not locate the documents directory", e, stackTrace);
      }
    }
  }

  final legacyLogger = Logger('app.legacy');
  var foundAny = false;
  var importedRecords = 0;

  for (final file in candidates) {
    if (!await file.exists()) continue;
    foundAny = true;

    final content = await _readLegacyLog(file);
    // Records from the old logger are separated by a blank line and may span
    // several lines when they contain a stack trace.
    final records = content
        .split(RegExp(r'\n[ \t]*\n'))
        .map((record) => record.trim())
        .where((record) => record.isNotEmpty)
        .toList(growable: false);

    for (final record in records) {
      legacyLogger.info(record);
    }
    // Flush first: the file may only be deleted once its content is in the
    // structured log.
    await AppLogger.flush();
    try {
      await file.delete();
    } catch (e, stackTrace) {
      // Keep the imported records, but the file stays around; the flag below
      // prevents importing the same content twice.
      _log.warning("Could not delete the legacy error log", e, stackTrace);
    }
    importedRecords += records.length;
    _log.info("Imported ${records.length} records from the legacy error log");
  }

  if (scanComplete) {
    await preferences.setBool(_legacyLogImportedKey, true);
  }
  if (!foundAny) {
    _log.fine("No legacy error log to import");
  }

  return importedRecords;
}

/// Removes leftover legacy files after a previous import.
Future<void> _deleteLegacyLogFiles([List<Directory>? directories]) async {
  final paths = <String>[];
  if (directories != null) {
    paths.addAll(
      directories.map((directory) => '${directory.path}/$_legacyLogFileName'),
    );
  } else {
    try {
      final supportDirectory = await getApplicationSupportDirectory();
      paths.add('${supportDirectory.path}/$_legacyLogFileName');
    } catch (_) {}
    if (Platform.isAndroid) {
      try {
        final documentsDirectory = await getApplicationDocumentsDirectory();
        paths.add('${documentsDirectory.path}/$_legacyLogFileName');
      } catch (_) {}
    }
  }

  for (final path in paths) {
    final file = File(path);
    try {
      if (await file.exists()) await file.delete();
    } catch (e, stackTrace) {
      _log.warning("Could not delete the legacy error log", e, stackTrace);
    }
  }
}

/// Reads the legacy log, capped so a runaway old file cannot exhaust memory.
Future<String> _readLegacyLog(File file) async {
  const maxBytes = 4 * 1024 * 1024;
  final length = await file.length();
  if (length <= maxBytes) {
    return file.readAsString();
  }

  final randomAccess = await file.open();
  try {
    await randomAccess.setPosition(length - maxBytes);
    final bytes = await randomAccess.read(maxBytes);
    final text = utf8.decode(bytes, allowMalformed: true);
    final newline = text.indexOf('\n');
    return newline >= 0 ? text.substring(newline + 1) : text;
  } finally {
    await randomAccess.close();
  }
}

/// Show a dialog after an update with information about this version
Future<void> showUpdateDialog(BuildContext context, WidgetRef ref) async {
  await showDialog(
    context: context,
    builder: (BuildContext context) {
      return const UpdateDialog();
    },
  );
  ref.read(userPreferencesProvider.notifier).setShowUpdateDialog(false);
}
