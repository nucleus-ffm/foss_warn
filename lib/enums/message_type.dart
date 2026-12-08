import 'package:material_ui/material_ui.dart';
import 'package:foss_warn/extensions/context.dart';

import 'package:foss_warn/logging.dart';

final _log = Logger('app.enum.message_type');

enum MessageType {
  /// Initial information requiring attention by targeted recipients
  alert,

  /// Updates and supersedes the earlier message(s) identified in `<references>`
  update,

  /// Cancels the earlier message(s) identified in `<references>`
  cancel,

  /// Acknowledges receipt and acceptance of the message(s) identified in `<references>`
  ack,

  /// Indicates rejection of the message(s) identified in `<references>`; explanation SHOULD appear in `<note>`
  error,

  /// Fallback field if the value from the alert is not valid
  unknown;

  String toJson() => name;
  static MessageType fromJson(String? json) {
    try {
      return values.byName(json!.toLowerCase());
    } catch (e, stackTrace) {
      _log.fine("[MessageType] no value found", e, stackTrace);
      return unknown;
    }
  }

  /// extract the severity from the string and return the corresponding enum
  static MessageType fromString(String messageType) {
    for (MessageType msgT in MessageType.values) {
      if (msgT.name == messageType.toLowerCase()) {
        return msgT;
      }
    }
    return MessageType.alert; //@todo what should be the default value?
  }

  String getLocalizedName(BuildContext context) {
    var localizations = context.localizations;

    return switch (this) {
      alert => localizations.explanation_warning_level_attention,
      update => localizations.explanation_warning_level_update,
      cancel => localizations.explanation_warning_level_all_clear,
      ack => localizations.explanation_warning_level_ack,
      error => localizations.explanation_warning_level_error,
      unknown => localizations.warning_status_unknown,
    };
  }

  Color get color => switch (this) {
    update => Colors.blueAccent,
    cancel => Colors.green,
    alert => Colors.red,
    _ => Colors.orangeAccent,
  };
}
