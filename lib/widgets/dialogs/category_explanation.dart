import 'package:material_ui/material_ui.dart';
import 'package:foss_warn/extensions/context.dart';

class CategoryExplanation extends StatefulWidget {
  const CategoryExplanation({super.key});

  @override
  State<CategoryExplanation> createState() => _CategoryExplanationState();
}

class _CategoryExplanationState extends State<CategoryExplanation> {
  @override
  Widget build(BuildContext context) {
    var localizations = context.localizations;

    // Every category with its explanation. The same list is used to build the
    // visible rich text and the combined label for screen readers.
    final entries = <(String, String)>[
      (localizations.explanation_health, localizations.explanation_health_text),
      (localizations.explanation_fire, localizations.explanation_fire_text),
      (
        localizations.explanation_infrastructure,
        localizations.explanation_infrastructure_text,
      ),
      (localizations.explanation_CBRNE, localizations.explanation_CBRNE_text),
      (
        localizations.explanation_environment,
        localizations.explanation_environment_text,
      ),
      (
        localizations.explanation_weather,
        localizations.explanation_weather_text,
      ),
      (localizations.explanation_safety, localizations.explanation_safety_text),
      (localizations.explanation_other, localizations.explanation_other_text),
    ];
    final label = [
      localizations.explanation_headline,
      for (final entry in entries) "${entry.$1}: ${entry.$2}",
    ].join(". ");

    return Semantics(
      container: true,
      liveRegion: true,
      label: label,
      child: AlertDialog(
        title: Text(localizations.explanation_headline),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              RichText(
                text: TextSpan(
                  style: DefaultTextStyle.of(context).style,
                  children: <TextSpan>[
                    for (var i = 0; i < entries.length; i++) ...[
                      if (i > 0) const TextSpan(text: '\n \n'),
                      TextSpan(
                        text: "${entries[i].$1}: ",
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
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
            onPressed: () {
              Navigator.of(context).pop();
            },
            child: Text(localizations.main_dialog_close),
          ),
        ],
      ),
    );
  }
}
