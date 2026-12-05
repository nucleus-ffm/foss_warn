import 'package:material_ui/material_ui.dart';

/// A single-select list item for selection dialogs.
///
/// Material 3 uses radio buttons for lists where only one item can be
/// selected. The selected list item itself also gets the Material 3 selected
/// container color, so both the radio and the row show the selection.
///
/// This widget must be used below a [RadioGroup] that manages the group value.
class SelectionListTile<T> extends StatelessWidget {
  const SelectionListTile({
    super.key,
    required this.value,
    required this.title,
    this.subtitle,
    this.icon,
    this.selected = false,
  });

  final T value;
  final Widget title;
  final String? subtitle;
  final IconData? icon;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return RadioListTile<T>(
      value: value,
      title: title,
      subtitle: subtitle == null ? null : Text(subtitle!),
      secondary: icon == null ? null : Icon(icon),
      selected: selected,
      selectedTileColor: colorScheme.secondaryContainer,
      activeColor: colorScheme.primary,
    );
  }
}
