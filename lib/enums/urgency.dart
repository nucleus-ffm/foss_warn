import 'package:material_ui/material_ui.dart';
import 'package:foss_warn/extensions/context.dart';

import 'package:foss_warn/logging.dart';

final _log = Logger('app.enum.urgency');

enum Urgency {
  /// Responsive action SHOULD be taken immediately
  immediate,

  /// Responsive action SHOULD be taken soon (within next hour)
  expected,

  /// Responsive action SHOULD be taken in the near future
  future,

  /// Responsive action is no longer required
  past,

  /// Urgency not known
  unknown;

  String toJson() => name;
  static Urgency fromJson(String? json) {
    try {
      return values.byName(json!.toLowerCase());
    } catch (e, stackTrace) {
      _log.fine("[Urgency] no value found", e, stackTrace);
      return unknown;
    }
  }

  /// extract the urgency from the string and return the corresponding enum
  static Urgency fromString(String urgency) {
    for (Urgency value in Urgency.values) {
      if (value.name == urgency.toLowerCase()) {
        return value;
      }
    }
    return Urgency.unknown; //@todo what should be the default value?
  }

  String getLocalizedName(BuildContext context) {
    var localizations = context.localizations;

    return switch (this) {
      immediate => localizations.warning_urgency_immediate,
      expected => localizations.warning_urgency_expected,
      future => localizations.warning_urgency_future,
      past => localizations.warning_urgency_past,
      unknown => localizations.warning_urgency_unknown,
    };
  }
}
