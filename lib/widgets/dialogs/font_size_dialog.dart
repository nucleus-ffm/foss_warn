import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_user_preferences.dart';
import 'package:foss_warn/extensions/context.dart';

class FontSizeDialog extends ConsumerStatefulWidget {
  const FontSizeDialog({super.key});

  @override
  ConsumerState<FontSizeDialog> createState() => _FontSizeDialogState();
}

class _FontSizeDialogState extends ConsumerState<FontSizeDialog> {
  @override
  Widget build(BuildContext context) {
    var localizations = context.localizations;
    var navigator = Navigator.of(context);

    var userPreferences = ref.watch(userPreferencesProvider);
    var userPreferencesService = ref.read(userPreferencesProvider.notifier);

    RadioListTile<double> buildRadioSelection(String text, double size) {
      return RadioListTile(
        value: size,
        selected: userPreferences.warningFontSize == size,
        title: Text(text, style: TextStyle(fontSize: size)),
      );
    }

    return SimpleDialog(
      semanticLabel: localizations.font_size_headline,
      title: Text(localizations.font_size_headline),
      children: [
        SingleChildScrollView(
          child: RadioGroup<double>(
            groupValue: userPreferences.warningFontSize,
            onChanged: (value) {
              if (value != null) {
                userPreferencesService.setWarningFontSize(value);
                SemanticsService.sendAnnouncement(
                  View.of(context),
                  localizations.font_size_changed_announcement(value.toInt()),
                  Directionality.of(context),
                );
                navigator.pop();
              }
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                buildRadioSelection(localizations.font_size_small, 12.0),
                buildRadioSelection(localizations.font_size_normal, 14.0),
                buildRadioSelection(localizations.font_size_big, 16.0),
                buildRadioSelection(localizations.font_size_very_big, 18.0),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
