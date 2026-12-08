import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:foss_warn/extensions/context.dart';

import 'package:foss_warn/logging.dart';

final _log = Logger('app.collect_system_info');

/// collect all available infos to help finding Bugs and wrong settings
Future<String> collectSystemInfo(BuildContext context) async {
  var localizations = context.localizations;
  String result = localizations.collect_system_information_system_information;
  result += "\n\n";
  result +=
      "${localizations.collect_system_information_battery_optimization}: ${await _isBatteryOptimizationEnabled()} \n";
  return result;
}

Future<bool> _isBatteryOptimizationEnabled() async {
  const platform = MethodChannel('flutter.native/helper');
  try {
    return await platform.invokeMethod("isBatteryOptimizationEnabled");
  } on PlatformException catch (e, stackTrace) {
    _log.fine("Could not query the battery optimization state", e, stackTrace);
    return false;
  }
}
