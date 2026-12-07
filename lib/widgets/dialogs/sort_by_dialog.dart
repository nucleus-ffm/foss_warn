import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_user_preferences.dart';
import 'package:foss_warn/extensions/context.dart';

import '../../enums/sorting_categories.dart';
import 'selection_list_tile.dart';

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

    return RadioGroup<SortingCategories>(
      groupValue: userPreferences.sortWarningsBy,
      onChanged: (value) {
        if (value == null) return;

        userPreferencesService.setSortWarningsBy(value);

        // announce the new sort order to screen readers (WCAG 4.1.3)
        final title = switch (value) {
          SortingCategories.data => localizations.sorting_by_date,
          SortingCategories.severity => localizations.sorting_by_warning_level,
          SortingCategories.source => localizations.sorting_by_source,
        };
        SemanticsService.sendAnnouncement(
          View.of(context),
          title,
          Directionality.of(context),
        );
        navigator.pop();
      },
      child: Semantics(
        container: true,
        liveRegion: true,
        label: localizations.sorting_headline,
        child: SimpleDialog(
          title: Text(localizations.sorting_headline),
          children: [
            _buildSortTile(
              value: SortingCategories.data,
              title: localizations.sorting_by_date,
              icon: Icons.date_range,
              selected:
                  userPreferences.sortWarningsBy == SortingCategories.data,
            ),
            _buildSortTile(
              value: SortingCategories.severity,
              title: localizations.sorting_by_warning_level,
              icon: Icons.warning,
              selected:
                  userPreferences.sortWarningsBy == SortingCategories.severity,
            ),
            _buildSortTile(
              value: SortingCategories.source,
              title: localizations.sorting_by_source,
              icon: Icons.source,
              selected:
                  userPreferences.sortWarningsBy == SortingCategories.source,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSortTile({
    required SortingCategories value,
    required String title,
    required IconData icon,
    required bool selected,
  }) {
    return SelectionListTile<SortingCategories>(
      value: value,
      title: Text(title),
      icon: icon,
      selected: selected,
    );
  }
}
