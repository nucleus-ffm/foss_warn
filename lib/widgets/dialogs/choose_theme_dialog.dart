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
    final isSelected = userPreferences.selectedThemeMode == themeMode;

    return MergeSemantics(
      child: Semantics(
        selected: isSelected,
        child: TextButton(
          style: TextButton.styleFrom(
            padding: const EdgeInsets.only(left: 10, right: 10),
            backgroundColor: selectBackgroundColor(themeMode),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(10)),
              // The check mark is the selection indicator. Keep a transparent
              // border so selected and unselected buttons have the same size.
              side: BorderSide(color: Colors.transparent, width: 5),
            ),
          ),
          onPressed: () =>
              userPreferencesService.setSelectedThemeMode(themeMode),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isSelected) ...[
                Icon(
                  Icons.check,
                  size: 18,
                  color: selectForegroundColor(themeMode),
                ),
                const SizedBox(width: 4),
              ],
              Text(
                selectTextForThemeMode(themeMode),
                style: TextStyle(color: selectForegroundColor(themeMode)),
              ),
            ],
          ),
        ),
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

  /// generate from the list of available themes a list of button
  /// with the primary colors
  List<Widget> generateAvailableThemes() {
    var userPreferences = ref.watch(userPreferencesProvider);

    List<Widget> result = [];

    if (userPreferences.selectedThemeMode == ThemeMode.light ||
        (userPreferences.selectedThemeMode == ThemeMode.system &&
            MediaQuery.of(context).platformBrightness == Brightness.light)) {
      for (ThemeData th in availableLightThemes) {
        result.add(generateColorButton(th));
      }
    } else {
      for (ThemeData th in availableDarkThemes) {
        result.add(generateColorButton(th));
      }
    }
    return result;
  }

  /// localized name of an accent color theme, used as tooltip and
  /// semantics label for the color buttons (WCAG 1.1.1 / 2.4.4)
  String selectNameForTheme(ThemeData theme) {
    var localizations = context.localizations;
    var mediaQuery = MediaQuery.of(context);

    bool isLight =
        ref.read(userPreferencesProvider).selectedThemeMode ==
            ThemeMode.light ||
        (ref.read(userPreferencesProvider).selectedThemeMode ==
                ThemeMode.system &&
            mediaQuery.platformBrightness == Brightness.light);
    final List<String> themeNames = isLight
        ? [
            localizations.choose_theme_dialog_theme_green,
            localizations.choose_theme_dialog_theme_orange,
            localizations.choose_theme_dialog_theme_purple,
            localizations.choose_theme_dialog_theme_blue,
            localizations.choose_theme_dialog_theme_yellow,
            localizations.choose_theme_dialog_theme_indigo,
          ]
        : [
            localizations.choose_theme_dialog_theme_green,
            localizations.choose_theme_dialog_theme_orange,
            localizations.choose_theme_dialog_theme_purple,
            localizations.choose_theme_dialog_theme_yellow,
            localizations.choose_theme_dialog_theme_blue,
            localizations.choose_theme_dialog_theme_grey,
          ];
    final index = isLight
        ? availableLightThemes.indexOf(theme)
        : availableDarkThemes.indexOf(theme);
    if (index >= 0 && index < themeNames.length) {
      return themeNames[index];
    }
    return "";
  }

  Widget generateColorButton(ThemeData theme) {
    var mediaQuery = MediaQuery.of(context);

    var userPreferences = ref.watch(userPreferencesProvider);
    var userPreferencesService = ref.read(userPreferencesProvider.notifier);

    var isLight =
        userPreferences.selectedThemeMode == ThemeMode.light ||
        (userPreferences.selectedThemeMode == ThemeMode.system &&
            mediaQuery.platformBrightness == Brightness.light);
    bool isSelected =
        (isLight && userPreferences.selectedLightTheme == theme) ||
        (!isLight && userPreferences.selectedDarkTheme == theme);
    String themeName = selectNameForTheme(theme);

    return Tooltip(
      message: themeName,
      child: MergeSemantics(
        child: Semantics(
          label: themeName,
          button: true,
          selected: isSelected,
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
                shape: const CircleBorder(
                  // The check mark is the selection indicator. Keep a
                  // transparent border so all swatches have the same size.
                  side: BorderSide(color: Colors.transparent, width: 5),
                ),
              ),
              child: isSelected
                  ? Icon(Icons.check, color: theme.colorScheme.onPrimary)
                  : const SizedBox(),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    var localizations = context.localizations;
    return Semantics(
      container: true,
      liveRegion: true,
      label:
          "${localizations.choose_theme_dialog_headline}. "
          "${localizations.choose_theme_dialog_choose_accent_color}",
      child: SimpleDialog(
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
      ),
    );
  }
}
