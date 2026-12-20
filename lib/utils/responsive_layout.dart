import 'package:material_ui/material_ui.dart';

/// Width based window size classes, following the Material 3 breakpoints.
///
/// * [WindowSizeClass.compact] - phones in portrait
/// * [WindowSizeClass.medium] - phones in landscape and small tablets
/// * [WindowSizeClass.expanded] - tablets in landscape and small desktop
///   windows
/// * [WindowSizeClass.large] - desktop windows
enum WindowSizeClass { compact, medium, expanded, large }

/// Minimum width of the medium window size class.
const double compactBreakpoint = 600;

/// Minimum width of the expanded window size class.
const double mediumBreakpoint = 840;

/// Minimum width of the large window size class.
const double expandedBreakpoint = 1200;

WindowSizeClass windowSizeClassForWidth(double width) {
  if (width < compactBreakpoint) {
    return WindowSizeClass.compact;
  }
  if (width < mediumBreakpoint) {
    return WindowSizeClass.medium;
  }
  if (width < expandedBreakpoint) {
    return WindowSizeClass.expanded;
  }
  return WindowSizeClass.large;
}

extension ResponsiveBuildContext on BuildContext {
  WindowSizeClass get windowSizeClass =>
      windowSizeClassForWidth(MediaQuery.sizeOf(this).width);

  bool get isCompactWindow => windowSizeClass == WindowSizeClass.compact;

  bool get isMediumWindow => windowSizeClass == WindowSizeClass.medium;

  bool get isExpandedWindow =>
      windowSizeClass == WindowSizeClass.expanded ||
      windowSizeClass == WindowSizeClass.large;

  bool get isLargeWindow => windowSizeClass == WindowSizeClass.large;

  /// Whether the adaptive navigation should use a [NavigationRail] instead of
  /// a [NavigationBar].
  bool get useNavigationRail => !isCompactWindow;
}

/// Number of columns that fit in [width] when every column should be at least
/// [minColumnWidth] wide.
int responsiveColumnCount(
  double width, {
  double minColumnWidth = 340,
  int maxColumns = 3,
}) {
  if (!width.isFinite ||
      width <= 0 ||
      !minColumnWidth.isFinite ||
      minColumnWidth <= 0) {
    return 1;
  }

  final columnLimit = maxColumns < 1 ? 1 : maxColumns;
  return (width / minColumnWidth).floor().clamp(1, columnLimit);
}

/// Centers its child and limits the content width on large screens.
///
/// Long text and full width list tiles are hard to read on tablets and
/// desktops, so pages that are mainly a single column of content should be
/// wrapped in this widget.
class ResponsiveContent extends StatelessWidget {
  const ResponsiveContent({
    required this.child,
    this.maxWidth = 960,
    this.padding = EdgeInsets.zero,
    this.alignment = Alignment.topCenter,
    super.key,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Arranges [children] in one or more columns, depending on the available
/// width.
///
/// Unlike a [GridView] this keeps the natural height of every child, which is
/// important for warning cards because their height depends on the alert text
/// and the user selected font size. The children are distributed row by row,
/// so the visual reading order stays left to right.
class ResponsiveMultiColumn extends StatelessWidget {
  const ResponsiveMultiColumn({
    required this.children,
    this.minColumnWidth = 340,
    this.maxColumns = 3,
    this.spacing = 12,
    super.key,
  });

  final List<Widget> children;
  final double minColumnWidth;
  final int maxColumns;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final columnCount = responsiveColumnCount(
          constraints.maxWidth,
          minColumnWidth: minColumnWidth,
          maxColumns: maxColumns,
        );

        if (columnCount == 1) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _withVerticalSpacing(children, spacing),
          );
        }

        final columns = List.generate(columnCount, (_) => <Widget>[]);
        for (var index = 0; index < children.length; index++) {
          columns[index % columnCount].add(children[index]);
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var column = 0; column < columnCount; column++) ...[
              if (column > 0) SizedBox(width: spacing),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _withVerticalSpacing(columns[column], spacing),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  static List<Widget> _withVerticalSpacing(List<Widget> items, double spacing) {
    if (items.length <= 1) {
      return items;
    }

    return [
      for (var index = 0; index < items.length; index++) ...[
        if (index > 0) SizedBox(height: spacing),
        items[index],
      ],
    ];
  }
}
