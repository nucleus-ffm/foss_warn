import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards against `debugPrint` creeping back into the app.
///
/// Console output is the job of `ConsoleSink`; everything else must go through
/// a named logger so it gets a level, a subsystem and a persisted record. A
/// few bootstrap paths legitimately have no logger yet (the logger itself
/// failing to initialise), so those files are allowlisted.
void main() {
  test('lib/ does not call debugPrint outside the logging bootstrap', () {
    const allowed = {
      'lib/main.dart',
      'lib/logging/app_logging.dart',
      'lib/logging/console_sink.dart',
      'lib/logging/log_pipeline.dart',
    };

    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;

      final relative = entity.path.replaceAll('\\', '/');
      if (allowed.contains(relative)) continue;

      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        // Ignore comments and doc examples.
        if (line.trimLeft().startsWith('//') || !line.contains('debugPrint(')) {
          continue;
        }
        offenders.add('$relative:${i + 1}: ${line.trim()}');
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'Use a named Logger from package:foss_warn/logging.dart instead of '
          'debugPrint:\n${offenders.join('\n')}',
    );
  });
}
