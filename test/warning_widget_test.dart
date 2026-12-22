import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foss_warn/class/class_area.dart';
import 'package:foss_warn/class/class_info.dart';
import 'package:foss_warn/class/class_warn_message.dart';
import 'package:foss_warn/enums/category.dart';
import 'package:foss_warn/enums/certainty.dart';
import 'package:foss_warn/enums/message_type.dart';
import 'package:foss_warn/enums/scope.dart';
import 'package:foss_warn/enums/severity.dart';
import 'package:foss_warn/enums/status.dart';
import 'package:foss_warn/enums/urgency.dart';
import 'package:foss_warn/l10n/app_localizations.dart';
import 'package:foss_warn/widgets/warning_widget.dart';
import 'package:material_ui/material_ui.dart';

WarnMessage buildAlert(List<String> areaDescriptions) => WarnMessage(
  fpasId: "alert-1",
  identifier: "alert-1",
  placeId: "place-1",
  publisher: "",
  sender: "sender@example.org",
  sent: "2026-08-19T10:00:00+02:00",
  status: Status.actual,
  messageType: MessageType.alert,
  scope: Scope.public,
  info: [
    Info(
      category: const [Category.met],
      event: "GEWITTER",
      urgency: Urgency.immediate,
      severity: Severity.severe,
      certainty: Certainty.likely,
      headline: "GEWITTER",
      description: "description",
      instruction: null,
      area: areaDescriptions
          .map((String areaDesc) => Area(areaDesc: areaDesc, geoJson: ""))
          .toList(),
    ),
  ],
);

Future<void> pumpWarningWidget(WidgetTester tester, WarnMessage alert) async {
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: WarningWidget(
              warnMessage: alert,
              isMyPlaceWarning: true,
              onAlertPressed: (String id, String subscriptionId) {},
              onAlertUpdateThreadPressed: () {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('area list of the warning card', () {
    testWidgets('counts names separated by "," or ";" as separate areas', (
      tester,
    ) async {
      await pumpWarningWidget(
        tester,
        buildAlert(["Kreis Musterstadt", "Berlin; Potsdam"]),
      );

      expect(find.text("Kreis Musterstadt and 2 other"), findsOneWidget);
    });

    testWidgets('counts areas of a semicolon separated description', (
      tester,
    ) async {
      await pumpWarningWidget(tester, buildAlert(["Berlin; Potsdam"]));

      expect(find.text("Berlin and 1 other"), findsOneWidget);
    });

    testWidgets('a trailing separator does not produce a phantom area', (
      tester,
    ) async {
      await pumpWarningWidget(tester, buildAlert(["Berlin,"]));

      expect(find.text("Berlin"), findsOneWidget);
      expect(find.text("Berlin and 1 other"), findsNothing);
    });

    testWidgets('an empty area description falls back to the unknown label', (
      tester,
    ) async {
      await pumpWarningWidget(tester, buildAlert([""]));

      expect(find.text("unknown"), findsOneWidget);
    });
  });
}
