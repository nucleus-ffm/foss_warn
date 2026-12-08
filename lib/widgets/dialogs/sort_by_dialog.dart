import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_user_preferences.dart';
import 'package:foss_warn/extensions/context.dart';

import '../../enums/sorting_categories.dart';

class SortByDialog extends ConsumerStatefulWidget {
  const SortByDialog({super.key});

  @override
  ConsumerState<SortByDialog> createState() => _SortByDialogState();
}

class _SortByDialogState extends ConsumerState<SortByDialog> {
  @override
  Widget build(BuildContext context) {
    var localizations = context.localizations;
    var navigator = Navigator.of(context);

    var userPreferences = ref.watch(userPreferencesProvider);
    var userPreferencesService = ref.read(userPreferencesProvider.notifier);

    RadioListTile<SortingCategories> buildRadioSelection(
      String text,
      SortingCategories value,
    ) {
      return RadioListTile(
        value: value,
        selected: userPreferences.sortWarningsBy == value,
        title: Text(text),
      );
    }

    String getTranslatedName(SortingCategories category) {
      switch (category) {
        case SortingCategories.source:
          return localizations.sorting_by_source;
        case SortingCategories.severity:
          return localizations.sorting_by_warning_level;
        case SortingCategories.data:
          return localizations.sorting_by_date;
      }
    }

    return SimpleDialog(
      semanticLabel: localizations.sorting_headline,
      title: Text(localizations.sorting_headline),
      children: [
        RadioGroup<SortingCategories>(
          groupValue: userPreferences.sortWarningsBy,
          onChanged: (value) {
            if (value != null) {
              userPreferencesService.setSortWarningsBy(value);

              SemanticsService.sendAnnouncement(
                View.of(context),
                localizations.sorting_by_changed_announcement(
                  getTranslatedName(value),
                ),
                Directionality.of(context),
              );
              navigator.pop();
            }
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              buildRadioSelection(
                localizations.sorting_by_date,
                SortingCategories.data,
              ),
              buildRadioSelection(
                localizations.sorting_by_warning_level,
                SortingCategories.severity,
              ),
              buildRadioSelection(
                localizations.sorting_by_source,
                SortingCategories.source,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
