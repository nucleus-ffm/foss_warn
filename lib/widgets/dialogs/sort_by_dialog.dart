import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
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

    return Semantics(
      container: true,
      liveRegion: true,
      label: localizations.sorting_headline,
      child: SimpleDialog(
        title: Text(localizations.sorting_headline),
        children: [
          _buildSortTile(
            title: localizations.sorting_by_date,
            icon: Icons.date_range,
            selected: userPreferences.sortWarningsBy == SortingCategories.data,
            onTap: () {
              userPreferencesService.setSortWarningsBy(SortingCategories.data);
              _announceSelection(localizations.sorting_by_date);
              navigator.pop();
            },
          ),
          _buildSortTile(
            title: localizations.sorting_by_warning_level,
            icon: Icons.warning,
            selected:
                userPreferences.sortWarningsBy == SortingCategories.severity,
            onTap: () {
              userPreferencesService.setSortWarningsBy(
                SortingCategories.severity,
              );
              _announceSelection(localizations.sorting_by_warning_level);
              navigator.pop();
            },
          ),
          _buildSortTile(
            title: localizations.sorting_by_source,
            icon: Icons.source,
            selected:
                userPreferences.sortWarningsBy == SortingCategories.source,
            onTap: () {
              userPreferencesService.setSortWarningsBy(
                SortingCategories.source,
              );
              _announceSelection(localizations.sorting_by_source);
              navigator.pop();
            },
          ),
        ],
      ),
    );
  }

  /// Build one sort option. The currently selected option gets a distinct
  /// background color (>= 3:1 contrast) and a `selected` semantic trait so
  /// screen readers announce it as a choice (WCAG 1.4.3 / 1.3.1 / 4.1.2).
  Widget _buildSortTile({
    required String title,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    var theme = Theme.of(context);
    return ListTile(
      title: Text(title),
      leading: Padding(padding: const EdgeInsets.all(8.0), child: Icon(icon)),
      selected: selected,
      selectedColor: theme.colorScheme.primary,
      selectedTileColor: theme.colorScheme.primaryContainer,
      onTap: onTap,
    );
  }

  /// announce the new sort order to screen readers (WCAG 4.1.3)
  void _announceSelection(String title) {
    SemanticsService.sendAnnouncement(
      View.of(context),
      title,
      Directionality.of(context),
    );
  }
}
