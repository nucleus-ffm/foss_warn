import 'package:material_ui/material_ui.dart';
import 'package:foss_warn/extensions/context.dart';

class MessageTypeExplanation extends StatefulWidget {
  const MessageTypeExplanation({super.key});

  @override
  State<MessageTypeExplanation> createState() => _MessageTypeExplanationState();
}

class _MessageTypeExplanationState extends State<MessageTypeExplanation> {
  @override
  Widget build(BuildContext context) {
    var localizations = context.localizations;
    var defaultTextStyle = DefaultTextStyle.of(context);
    var navigator = Navigator.of(context);

    final entries = <(String, String)>[
      (
        localizations.explanation_warning_level_attention,
        localizations.explanation_warning_level_attention_text,
      ),
      (
        localizations.explanation_warning_level_update,
        localizations.explanation_warning_level_update_text,
      ),
      (
        localizations.explanation_warning_level_all_clear,
        localizations.explanation_warning_level_all_clear_text,
      ),
    ];
    final label = [
      localizations.explanation_warning_level_headline,
      for (final entry in entries) "${entry.$1}: ${entry.$2}",
    ].join(". ");

    return Semantics(
      container: true,
      liveRegion: true,
      label: label,
      child: AlertDialog(
        title: Text(localizations.explanation_warning_level_headline),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              RichText(
                text: TextSpan(
                  style: defaultTextStyle.style,
                  children: <TextSpan>[
                    for (var i = 0; i < entries.length; i++) ...[
                      if (i > 0) const TextSpan(text: '\n\n'),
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
            onPressed: () => navigator.pop(),
            child: Text(localizations.main_dialog_close),
          ),
        ],
      ),
    );
  }
}
