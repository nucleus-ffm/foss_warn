import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_user_preferences.dart';
import 'package:foss_warn/extensions/context.dart';

class ChooseThemeDialog extends ConsumerStatefulWidget {
  const ChooseThemeDialog({super.key});

  @override
  ConsumerState<ChooseThemeDialog> createState() => _ChooseThemeDialogState();
}

class _ChooseThemeDialogState extends ConsumerState<ChooseThemeDialog> {
  List<Widget> generateBrightnessButtons() {
    List<ThemeMode> themeModes = [
      ThemeMode.light,
      ThemeMode.dark,
      ThemeMode.system,
    ];
    List<Widget> result = [];
    for (ThemeMode tm in themeModes) {
      result.add(generateBrightnessButton(tm));
    }
    return result;
  }

  Widget generateBrightnessButton(ThemeMode themeMode) {
    var userPreferences = ref.watch(userPreferencesProvider);
    var userPreferencesService = ref.read(userPreferencesProvider.notifier);

    return TextButton(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.only(left: 10, right: 10),
        backgroundColor: selectBackgroundColor(themeMode),
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(10)),
          side: BorderSide(
            // change border color if theme is currently selected
            color: (userPreferences.selectedThemeMode == themeMode)
                ? Colors.green
                : Colors.transparent,
            width: 5,
          ),
        ),
      ),
      onPressed: () => userPreferencesService.setSelectedThemeMode(themeMode),
      child: Text(
        selectTextForThemeMode(themeMode),
        style: TextStyle(color: selectForegroundColor(themeMode)),
      ),
    );
  }

  String selectTextForThemeMode(ThemeMode themeMode) {
    var localizations = context.localizations;

    switch (themeMode) {
      case ThemeMode.light:
        return localizations.settings_color_schema_light;
      case ThemeMode.dark:
        return localizations.settings_color_schema_dark;
      case ThemeMode.system:
        return localizations.settings_color_schema_auto;
    }
  }

  Color selectBackgroundColor(ThemeMode themeMode) {
    switch (themeMode) {
      case ThemeMode.light:
        return Colors.white;
      case ThemeMode.dark:
        return Colors.black;
      case ThemeMode.system:
        return Colors.grey;
    }
  }

  Color selectForegroundColor(ThemeMode themeMode) {
    switch (themeMode) {
      case ThemeMode.light:
        return Colors.black;
      case ThemeMode.dark:
        return Colors.white;
      case ThemeMode.system:
        return Colors.black;
    }
  }

  /// translate the index position into a color description
  String selectTextForColorButton(int index, bool isLightMode) {
    /// TODO: This relies on the order of the theme list and is therefore error prone. We should instead wrap the theme with metadata in the future
    var localisation = context.localizations;
    if (isLightMode) {
      switch (index) {
        case 0:
          return localisation.theme_color_hint_green;
        case 1:
          return localisation.theme_color_hint_orange;
        case 2:
          return localisation.theme_color_hint_purple;
        case 3:
          return localisation.theme_color_hint_blue;
        case 4:
          return localisation.theme_color_hint_yellow;
        case 5:
          return localisation.theme_color_hint_indigo;
      }
    } else {
      switch (index) {
        case 0:
          return localisation.theme_color_hint_green;
        case 1:
          return localisation.theme_color_hint_orange;
        case 2:
          return localisation.theme_color_hint_purple;
        case 3:
          return localisation.theme_color_hint_yellow;
        case 4:
          return localisation.theme_color_hint_blue;
        case 5:
          return localisation.theme_color_hint_grey;
      }
    }
    return localisation.theme_color_hint_unknown;
  }

  /// generate from the list of available themes a list of button
  /// with the primary colors
  List<Widget> generateAvailableThemes() {
    var userPreferences = ref.watch(userPreferencesProvider);

    List<Widget> result = [];

    if (userPreferences.selectedThemeMode == ThemeMode.light ||
        (userPreferences.selectedThemeMode == ThemeMode.system &&
            MediaQuery.of(context).platformBrightness == Brightness.light)) {
      for (ThemeData th in availableLightThemes) {
        result.add(generateColorButton(th, availableLightThemes.indexOf(th)));
      }
    } else {
      for (ThemeData th in availableDarkThemes) {
        result.add(generateColorButton(th, availableDarkThemes.indexOf(th)));
      }
    }
    return result;
  }

  Widget generateColorButton(ThemeData theme, int index) {
    var mediaQuery = MediaQuery.of(context);

    var userPreferences = ref.watch(userPreferencesProvider);
    var userPreferencesService = ref.read(userPreferencesProvider.notifier);

    return Tooltip(
      message: selectTextForColorButton(
        index,
        userPreferences.selectedThemeMode == ThemeMode.light ||
            (userPreferences.selectedThemeMode == ThemeMode.system &&
                mediaQuery.platformBrightness == Brightness.light),
      ),
      child: MergeSemantics(
        child: Semantics(
          selected:
              userPreferences.selectedLightTheme == theme ||
              userPreferences.selectedDarkTheme == theme,
          button: true,
          label: selectTextForColorButton(
            index,
            userPreferences.selectedThemeMode == ThemeMode.light ||
                (userPreferences.selectedThemeMode == ThemeMode.system &&
                    mediaQuery.platformBrightness == Brightness.light),
          ),
          child: Container(
            width: 90,
            padding: const EdgeInsets.all(1),
            child: TextButton(
              onPressed: () {
                setState(() {
                  if (userPreferences.selectedThemeMode == ThemeMode.light ||
                      (userPreferences.selectedThemeMode == ThemeMode.system &&
                          mediaQuery.platformBrightness == Brightness.light)) {
                    userPreferencesService.setLightTheme(theme);
                  } else {
                    userPreferencesService.setDarkTheme(theme);
                  }
                });
              },
              style: TextButton.styleFrom(
                minimumSize: const Size(80, 80),
                backgroundColor: theme.colorScheme.primary,
                shape: CircleBorder(
                  side: BorderSide(
                    // change border color if theme is currently selected
                    color:
                        (userPreferences.selectedLightTheme == theme ||
                            userPreferences.selectedDarkTheme == theme)
                        ? Colors.green
                        : Colors.transparent,
                    width: 5,
                  ),
                ),
              ),
              child: const SizedBox(),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    var localizations = context.localizations;
    return SimpleDialog(
      semanticLabel: localizations.choose_theme_dialog_headline,
      title: Text(localizations.choose_theme_dialog_headline),
      children: [
        SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: generateBrightnessButtons(),
                ),
                const SizedBox(height: 10),
                Text(localizations.choose_theme_dialog_choose_accent_color),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  children: [...generateAvailableThemes()],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
