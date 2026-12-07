import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_user_preferences.dart';
import 'package:foss_warn/extensions/context.dart';

import 'selection_list_tile.dart';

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

    return RadioGroup<double>(
      groupValue: userPreferences.warningFontSize,
      onChanged: (value) {
        if (value == null) return;

        userPreferencesService.setWarningFontSize(value);
        navigator.pop();
      },
      child: Semantics(
        container: true,
        liveRegion: true,
        label: localizations.font_size_headline,
        child: SimpleDialog(
          title: Text(localizations.font_size_headline),
          children: [
            SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildFontSizeTile(
                    value: 12,
                    title: localizations.font_size_small,
                    selected: userPreferences.warningFontSize == 12.0,
                  ),
                  _buildFontSizeTile(
                    value: 14,
                    title: localizations.font_size_normal,
                    selected: userPreferences.warningFontSize == 14.0,
                  ),
                  _buildFontSizeTile(
                    value: 16,
                    title: localizations.font_size_big,
                    selected: userPreferences.warningFontSize == 16.0,
                  ),
                  _buildFontSizeTile(
                    value: 18,
                    title: localizations.font_size_very_big,
                    selected: userPreferences.warningFontSize == 18.0,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFontSizeTile({
    required double value,
    required String title,
    required bool selected,
  }) {
    return SelectionListTile<double>(
      value: value,
      title: Text(title, style: TextStyle(fontSize: value)),
      selected: selected,
    );
  }
}
