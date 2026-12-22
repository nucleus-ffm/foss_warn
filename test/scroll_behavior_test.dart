import 'package:flutter_test/flutter_test.dart';
import 'package:foss_warn/class/class_scroll_behavior.dart';
import 'package:material_ui/material_ui.dart';

const _behavior = FossWarnScrollBehavior();
const _child = SizedBox.shrink();
const _details = ScrollableDetails(direction: AxisDirection.down);

/// Builds a context below a [MediaQuery] with the given animations setting.
Widget buildMediaQueryContext({
  required bool disableAnimations,
  required ValueChanged<BuildContext> onContext,
}) {
  return MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: Builder(
      builder: (context) {
        onContext(context);
        return const SizedBox.shrink();
      },
    ),
  );
}

void main() {
  testWidgets('omits the overscroll indicator when animations are disabled', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      buildMediaQueryContext(
        disableAnimations: true,
        onContext: (value) => context = value,
      ),
    );

    expect(
      _behavior.buildOverscrollIndicator(context, _child, _details),
      same(_child),
    );
  });

  testWidgets('keeps the overscroll indicator when animations are enabled', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      buildMediaQueryContext(
        disableAnimations: false,
        onContext: (value) => context = value,
      ),
    );

    final indicator = _behavior.buildOverscrollIndicator(
      context,
      _child,
      _details,
    );
    expect(indicator, isNot(same(_child)));
    expect(
      indicator,
      anyOf(
        isA<GlowingOverscrollIndicator>(),
        isA<StretchingOverscrollIndicator>(),
      ),
    );
  });
}
