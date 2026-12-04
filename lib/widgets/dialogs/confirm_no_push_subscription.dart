import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_user_preferences.dart';
import 'package:foss_warn/extensions/context.dart';

import '../../enums/alert_service.dart';

class ConfirmNoPushDialog extends ConsumerStatefulWidget {
  const ConfirmNoPushDialog({super.key});

  @override
  ConsumerState<ConfirmNoPushDialog> createState() =>
      _ConfirmNoPushDialogState();
}

class _ConfirmNoPushDialogState extends ConsumerState<ConfirmNoPushDialog> {
  @override
  Widget build(BuildContext context) {
    var localizations = context.localizations;
    var navigator = Navigator.of(context);

    AlertService selectedService = ref
        .read(userPreferencesProvider)
        .alertService;

    String body = switch (selectedService) {
      AlertService.poll =>
        localizations.confirm_no_push_subscription_body_polling,
      AlertService.push => localizations.confirm_no_push_subscription_body_push,
      AlertService.pushAndPoll =>
        localizations.confirm_no_push_subscription_body_polling,
      AlertService.nothing =>
        localizations.confirm_no_push_subscription_body_nothing,
    };

    // announce the purpose of the dialog to screen readers once it is shown,
    // otherwise only an (unlabelled) "dialog" is announced
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      SemanticsService.sendAnnouncement(
        View.of(context),
        "${localizations.confirm_no_push_subscription_headline}. $body",
        Directionality.of(context),
      );
    });

    return Semantics(
      container: true,
      liveRegion: true,
      label: "${localizations.confirm_no_push_subscription_headline}. $body",
      child: AlertDialog(
        title: Text(localizations.confirm_no_push_subscription_headline),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [Text(body)]),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => navigator.pop(true),
            child: Text(localizations.confirmation_dialog_confirm),
          ),
          TextButton(
            onPressed: () => navigator.pop(false),
            child: Text(localizations.confirmation_dialog_cancel),
          ),
        ],
      ),
    );
  }
}
