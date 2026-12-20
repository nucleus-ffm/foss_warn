import 'package:material_ui/material_ui.dart';

/// Scroll behavior that turns off the overscroll glow/stretch when the user
/// asked the system to remove animations.
///
/// Flutter's default behavior ignores [MediaQueryData.disableAnimations], so
/// the indicator still animates on every over-scroll.
class FossWarnScrollBehavior extends MaterialScrollBehavior {
  const FossWarnScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    if (MediaQuery.of(context).disableAnimations) {
      return child;
    }
    return super.buildOverscrollIndicator(context, child, details);
  }
}
