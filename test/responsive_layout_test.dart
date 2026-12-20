import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foss_warn/utils/responsive_layout.dart';

Future<void> pumpAtWidth(
  WidgetTester tester,
  double width,
  Widget child,
) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = Size(width, 800);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
}

void main() {
  group('windowSizeClassForWidth', () {
    test('uses the Material 3 breakpoints', () {
      expect(windowSizeClassForWidth(320), WindowSizeClass.compact);
      expect(windowSizeClassForWidth(599), WindowSizeClass.compact);
      expect(windowSizeClassForWidth(600), WindowSizeClass.medium);
      expect(windowSizeClassForWidth(839), WindowSizeClass.medium);
      expect(windowSizeClassForWidth(840), WindowSizeClass.expanded);
      expect(windowSizeClassForWidth(1199), WindowSizeClass.expanded);
      expect(windowSizeClassForWidth(1200), WindowSizeClass.large);
      expect(windowSizeClassForWidth(1920), WindowSizeClass.large);
    });
  });

  group('responsiveColumnCount', () {
    test('fits as many columns as the available width allows', () {
      expect(responsiveColumnCount(320), 1);
      expect(responsiveColumnCount(679, minColumnWidth: 340), 1);
      expect(responsiveColumnCount(680, minColumnWidth: 340), 2);
      expect(responsiveColumnCount(1020, minColumnWidth: 340), 3);
      expect(
        responsiveColumnCount(1600, minColumnWidth: 340, maxColumns: 4),
        4,
      );
    });

    test('never returns less than one column', () {
      expect(responsiveColumnCount(0), 1);
      expect(responsiveColumnCount(-100), 1);
      expect(responsiveColumnCount(double.infinity), 1);
      expect(responsiveColumnCount(1000, maxColumns: 0), 1);
    });
  });

  testWidgets('ResponsiveMultiColumn stacks its children on phones', (
    tester,
  ) async {
    const keys = [Key('a'), Key('b'), Key('c')];

    await pumpAtWidth(
      tester,
      400,
      ResponsiveMultiColumn(
        minColumnWidth: 340,
        children: [
          SizedBox(key: keys[0], height: 10),
          SizedBox(key: keys[1], height: 10),
          SizedBox(key: keys[2], height: 10),
        ],
      ),
    );

    final horizontalPositions = {
      for (final key in keys) tester.getTopLeft(find.byKey(key)).dx,
    };
    expect(horizontalPositions, hasLength(1));
  });

  testWidgets('ResponsiveMultiColumn uses two columns on small tablets', (
    tester,
  ) async {
    const keys = [Key('a'), Key('b'), Key('c')];

    await pumpAtWidth(
      tester,
      800,
      ResponsiveMultiColumn(
        minColumnWidth: 340,
        children: [
          SizedBox(key: keys[0], height: 10),
          SizedBox(key: keys[1], height: 10),
          SizedBox(key: keys[2], height: 10),
        ],
      ),
    );

    final horizontalPositions = {
      for (final key in keys) tester.getTopLeft(find.byKey(key)).dx,
    };
    expect(horizontalPositions, hasLength(2));
  });

  testWidgets('ResponsiveMultiColumn uses three columns on desktop', (
    tester,
  ) async {
    const keys = [Key('a'), Key('b'), Key('c')];

    await pumpAtWidth(
      tester,
      1200,
      ResponsiveMultiColumn(
        minColumnWidth: 340,
        children: [
          SizedBox(key: keys[0], height: 10),
          SizedBox(key: keys[1], height: 10),
          SizedBox(key: keys[2], height: 10),
        ],
      ),
    );

    final horizontalPositions = {
      for (final key in keys) tester.getTopLeft(find.byKey(key)).dx,
    };
    expect(horizontalPositions, hasLength(3));
  });

  testWidgets('ResponsiveContent limits the content width on large screens', (
    tester,
  ) async {
    await pumpAtWidth(
      tester,
      1600,
      const ResponsiveContent(
        maxWidth: 600,
        child: SizedBox(
          key: Key('content'),
          width: double.infinity,
          height: 20,
        ),
      ),
    );

    expect(tester.getSize(find.byKey(const Key('content'))).width, 600);
  });
}
