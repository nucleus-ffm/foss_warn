import 'package:material_ui/material_ui.dart';
import 'package:foss_warn/extensions/context.dart';

class WarningSeverityExplanation extends StatefulWidget {
  const WarningSeverityExplanation({super.key});

  @override
  State<WarningSeverityExplanation> createState() =>
      _WarningSeverityExplanationState();
}

class _WarningSeverityExplanationState
    extends State<WarningSeverityExplanation> {
  @override
  Widget build(BuildContext context) {
    var localizations = context.localizations;
    var theme = Theme.of(context);
    var navigator = Navigator.of(context);

    final entries = <(String, String)>[
      (
        localizations.notification_settings_slidervalue_extreme,
        localizations.warning_severity_explanation_dialog_extreme_description,
      ),
      (
        localizations.notification_settings_slidervalue_severe,
        localizations.warning_severity_explanation_dialog_severe_description,
      ),
      (
        localizations.notification_settings_slidervalue_moderate,
        localizations.warning_severity_explanation_dialog_moderate_description,
      ),
      (
        localizations.notification_settings_slidervalue_minor,
        localizations.warning_severity_explanation_dialog_minor_description,
      ),
    ];
    final label = [
      localizations.warning_severity_explanation_dialog_headline,
      for (final entry in entries) "${entry.$1}: ${entry.$2}",
    ].join(". ");

    return Semantics(
      container: true,
      liveRegion: true,
      label: label,
      child: AlertDialog(
        title: Text(localizations.warning_severity_explanation_dialog_headline),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              RichText(
                text: TextSpan(
                  text: '',
                  style: theme.textTheme.bodyMedium,
                  children: <TextSpan>[
                    for (var i = 0; i < entries.length; i++) ...[
                      if (i > 0) const TextSpan(text: '\n\n'),
                      TextSpan(
                        text: entries[i].$1,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const TextSpan(text: '\n'),
                      TextSpan(text: entries[i].$2),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => navigator.pop(),
            child: Text(localizations.main_dialog_close),
          ),
        ],
      ),
    );
  }
}
