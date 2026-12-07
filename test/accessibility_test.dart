import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foss_warn/class/class_app_state.dart';
import 'package:foss_warn/class/class_area.dart';
import 'package:foss_warn/class/class_bounding_box.dart';
import 'package:foss_warn/class/class_fpas_place.dart';
import 'package:foss_warn/class/class_info.dart';
import 'package:foss_warn/class/class_user_preferences.dart';
import 'package:foss_warn/class/class_warn_message.dart';
import 'package:foss_warn/enums/alert_service.dart';
import 'package:foss_warn/enums/category.dart';
import 'package:foss_warn/enums/certainty.dart';
import 'package:foss_warn/enums/message_type.dart';
import 'package:foss_warn/enums/sorting_categories.dart';
import 'package:foss_warn/enums/response_type.dart';
import 'package:foss_warn/enums/scope.dart';
import 'package:foss_warn/enums/severity.dart';
import 'package:foss_warn/enums/status.dart';
import 'package:foss_warn/enums/urgency.dart';
import 'package:foss_warn/l10n/app_localizations.dart';
import 'package:foss_warn/services/list_handler.dart';
import 'package:foss_warn/services/warnings.dart';
import 'package:foss_warn/views/my_places_view.dart';
import 'package:foss_warn/widgets/dialogs/alert_archive_retention_dialog.dart';
import 'package:foss_warn/widgets/dialogs/category_explanation.dart';
import 'package:foss_warn/widgets/dialogs/choose_theme_dialog.dart';
import 'package:foss_warn/widgets/dialogs/confirm_no_push_subscription.dart';
import 'package:foss_warn/widgets/dialogs/delete_place_dialog.dart';
import 'package:foss_warn/widgets/dialogs/disclaimer_dialog.dart';
import 'package:foss_warn/widgets/dialogs/font_size_dialog.dart';
import 'package:foss_warn/widgets/dialogs/message_type_explanation.dart';
import 'package:foss_warn/widgets/dialogs/no_up_distributor_found_dialog.dart';
import 'package:foss_warn/widgets/dialogs/privacy_dialog.dart';
import 'package:foss_warn/widgets/dialogs/select_alert_service.dart';
import 'package:foss_warn/widgets/dialogs/sort_by_dialog.dart';
import 'package:foss_warn/widgets/dialogs/warning_response_type_explanation.dart';
import 'package:foss_warn/widgets/dialogs/warning_severity_explanation.dart';
import 'package:foss_warn/widgets/notification_preferences_list_tile_widget.dart';
import 'package:latlong2/latlong.dart';
import 'package:foss_warn/widgets/connection_error_widget.dart';
import 'package:foss_warn/widgets/warning_widget.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'helpers/test_preferences.dart';

/// Build a minimal but valid [WarnMessage] for widget tests.
WarnMessage buildWarnMessage({bool read = false, MessageType? messageType}) {
  return WarnMessage(
    fpasId: "fp-1",
    identifier: "id-1",
    placeId: "place-1",
    publisher: "",
    sender: "sender@example.org",
    sent: "2026-08-19T10:00:00+02:00",
    status: Status.actual,
    messageType: messageType ?? MessageType.alert,
    scope: Scope.public,
    read: read,
    info: [
      Info(
        category: const [Category.met],
        event: "GEWITTER",
        urgency: Urgency.immediate,
        severity: Severity.severe,
        certainty: Certainty.likely,
        headline: "Amtliche WARNUNG vor GEWITTER",
        description: "Es treten Gewitter auf.",
        area: [Area(areaDesc: "Kreis Musterstadt", geoJson: "{}")],
      ),
    ],
  );
}

/// Intercepts accessibility announcements ([SemanticsService]) so tests can
/// assert that a state change is announced to the screen reader.
List<String> captureAnnouncements(WidgetTester tester) {
  final announcements = <String>[];
  tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
    SystemChannels.accessibility,
    (Object? message) async {
      final event = message as Map<Object?, Object?>;
      if (event["type"] == "announce") {
        final data = event["data"] as Map<Object?, Object?>;
        announcements.add(data["message"] as String);
      }
      return null;
    },
  );
  addTearDown(() {
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
      SystemChannels.accessibility,
      null,
    );
  });
  return announcements;
}

/// Wraps a [WarningWidget] so it is rebuilt with the alert from the store
/// whenever the read state changes - mirroring how the real app renders it.
class _WarningHost extends ConsumerWidget {
  const _WarningHost({required this.warnMessage});

  final WarnMessage warnMessage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(processedAlertsProvider);
    final current =
        alerts.where((a) => a.fpasId == warnMessage.fpasId).firstOrNull ??
        warnMessage;
    return WarningWidget(
      warnMessage: current,
      isMyPlaceWarning: true,
      onAlertPressed: (_, _) {},
      onAlertUpdateThreadPressed: () {},
    );
  }
}

Future<void> pumpWithLocalizations(
  WidgetTester tester,
  Widget child, {
  bool emptyPlaces = false,
  bool pushNotificationSetupError = false,
}) async {
  final userPreferences = createUserPreferences();
  // mirror the fallback logic of lib/main.dart: English first, then all
  // generated locales
  final supportedLocales = <Locale>[
    const Locale("en"),
    ...AppLocalizations.supportedLocales,
  ];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        userPreferencesProvider.overrideWith(
          (ref) => UserPreferencesService(
            userPreferences,
            sharedPreferences: SharedPreferencesState.instance,
          ),
        ),
        if (emptyPlaces)
          myPlacesProvider.overrideWith((ref) => MyPlacesService(const [])),
        if (emptyPlaces) alertsFutureProvider.overrideWith((ref) async {}),
        if (pushNotificationSetupError)
          appStateProvider.overrideWith(
            (ref) => AppStateService(
              AppState(
                error: false,
                areWarningsFromCache: false,
                isFirstFetch: false,
                pushNotificationSetupError: true,
                reSubscriptionInProgress: false,
                unifiedPushRegistered: false,
              ),
            ),
          ),
      ],
      child: MaterialApp(
        // same localizations setup as lib/main.dart
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: supportedLocales,
        theme: ThemeData(useMaterial3: true),
        home: child,
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await SharedPreferencesState.initialize();
  });

  setUp(() async {
    await SharedPreferencesState.instance.clear();
  });

  group('Issue 9: read/unread toggle announces its state', () {
    testWidgets(
      'the read-state button has a tooltip and announces the change',
      (tester) async {
        final announcements = captureAnnouncements(tester);
        await pumpWithLocalizations(
          tester,
          _WarningHost(warnMessage: buildWarnMessage()),
        );

        final button = find.byIcon(Icons.warning_amber_outlined);
        expect(button, findsOneWidget);

        // tooltip explains the action (WCAG 1.1.1 / 2.4.4)
        final iconButton = tester.widget<IconButton>(
          find.ancestor(of: button, matching: find.byType(IconButton)),
        );
        expect(iconButton.tooltip, "Mark as read");

        await tester.tap(button);
        await tester.pumpAndSettle();

        // icon + tooltip flipped to the new state
        expect(find.byIcon(Icons.mark_chat_read), findsOneWidget);
        expect(
          tester
              .widget<IconButton>(
                find.ancestor(
                  of: find.byIcon(Icons.mark_chat_read),
                  matching: find.byType(IconButton),
                ),
              )
              .tooltip,
          "Mark as unread",
        );
        // the state change was announced to the screen reader (WCAG 4.1.3)
        expect(announcements, contains("Marked as read"));
      },
    );
  });

  group('Issue 7: category/message type chips have a minimum target size', () {
    testWidgets('the chips enforce a 24x24 minimum target', (tester) async {
      await pumpWithLocalizations(
        tester,
        WarningWidget(
          warnMessage: buildWarnMessage(),
          isMyPlaceWarning: true,
          onAlertPressed: (_, _) {},
          onAlertUpdateThreadPressed: () {},
        ),
      );

      // both explanation chips carry a tap action (interactive tags)
      final tappableChips = find.byWidgetPredicate(
        (widget) => widget is InkWell && widget.onTap != null,
      );
      expect(tappableChips, findsAtLeastNWidgets(2));

      // the tappable area itself, not just the inner content, must reach the
      // minimum target size (WCAG 2.5.8)
      for (final element in tappableChips.evaluate()) {
        final box = element.renderObject! as RenderBox;
        expect(box.size.width, greaterThanOrEqualTo(24));
        expect(box.size.height, greaterThanOrEqualTo(24));
      }
    });
  });

  group('Issue 1: add-place confirmation popup is announced', () {
    testWidgets('the dialog is named by its headline and the body once', (
      tester,
    ) async {
      await pumpWithLocalizations(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => const ConfirmNoPushDialog(),
              ),
              child: const Text("open"),
            ),
          ),
        ),
      );

      await tester.tap(find.text("open"));
      await tester.pumpAndSettle();

      expect(
        find.text("No push-notification configured - continue?"),
        findsOneWidget,
      );
      // The route is named after the headline instead of the generic "Alert"
      // (WCAG 4.1.2).
      expect(
        tester.widget<AlertDialog>(find.byType(AlertDialog)).semanticLabel,
        "No push-notification configured - continue?",
      );
      // The body is announced once as a live region, not duplicated by a
      // combined label (WCAG 4.1.3).
      final bodyNode = tester.getSemantics(
        find.textContaining("FOSSWarn could not register"),
      );
      expect(bodyNode.getSemanticsData().flagsCollection.isLiveRegion, isTrue);
      expect(
        find.bySemanticsLabel(
          RegExp("^No push-notification configured - continue\\?\\. "),
        ),
        findsNothing,
      );
    });
  });

  group('Issue 10: sort dialog selection', () {
    testWidgets('the selected option is visually distinct and announced', (
      tester,
    ) async {
      final announcements = captureAnnouncements(tester);
      await pumpWithLocalizations(tester, const SortByDialog());

      // default preference is sorting by severity
      final severityTile = tester.widget<RadioListTile<SortingCategories>>(
        find.widgetWithText(
          RadioListTile<SortingCategories>,
          "by warning level (highest first)",
        ),
      );
      expect(severityTile.selected, isTrue);
      expect(severityTile.selectedTileColor, isNotNull);

      // choosing a new option announces the change (WCAG 4.1.3)
      await tester.tap(
        find.widgetWithText(
          RadioListTile<SortingCategories>,
          "By date of issue (latest first)",
        ),
      );
      await tester.pumpAndSettle();
      expect(announcements, contains("By date of issue (latest first)"));
    });
  });

  group('selection dialogs use radio list tiles', () {
    testWidgets('font size dialog marks the current size', (tester) async {
      await pumpWithLocalizations(tester, const FontSizeDialog());

      final current = tester.widget<RadioListTile<double>>(
        find.widgetWithText(RadioListTile<double>, "Normal"),
      );
      expect(current.selected, isTrue);
      expect(current.selectedTileColor, isNotNull);
    });

    testWidgets('archive retention dialog marks the current option', (
      tester,
    ) async {
      await pumpWithLocalizations(tester, const AlertArchiveRetentionDialog());

      final current = tester.widget<RadioListTile<int>>(
        find.widgetWithText(RadioListTile<int>, "6 months"),
      );
      expect(current.selected, isTrue);
      expect(current.selectedTileColor, isNotNull);
    });

    testWidgets('alert service dialog marks the current service', (
      tester,
    ) async {
      await pumpWithLocalizations(tester, const SelectAlertServiceDialog());

      final current = tester.widget<RadioListTile<AlertService>>(
        find.widgetWithText(
          RadioListTile<AlertService>,
          "Push notifications (recommended)",
        ),
      );
      expect(current.selected, isTrue);
      expect(current.selectedTileColor, isNotNull);
    });
  });

  group('Issue 8: theme color buttons have accessible names', () {
    testWidgets('selected brightness and color show a check mark', (
      tester,
    ) async {
      await pumpWithLocalizations(tester, const ChooseThemeDialog());

      // one check on the selected brightness button and one on the selected
      // accent color, so selection is not communicated by color alone.
      expect(find.byIcon(Icons.check), findsNWidgets(2));
    });

    testWidgets('every accent color button exposes a tooltip and semantics', (
      tester,
    ) async {
      await pumpWithLocalizations(tester, const ChooseThemeDialog());

      // light themes are offered for the light mode; each has a tooltip name
      for (final name in [
        "Green",
        "Orange",
        "Purple",
        "Blue",
        "Yellow",
        "Indigo",
      ]) {
        expect(find.byTooltip(name), findsOneWidget, reason: "missing $name");
        expect(find.bySemanticsLabel(name), findsAtLeastNWidgets(1));
      }
    });
  });

  group('dialogs expose an accessible name', () {
    testWidgets('disclaimer dialog', (tester) async {
      await pumpWithLocalizations(tester, const DisclaimerDialog());
      expect(
        tester.widget<AlertDialog>(find.byType(AlertDialog)).semanticLabel,
        "Disclaimer",
      );
      // The route name is exposed to the semantics tree and the content is not
      // duplicated into a combined label.
      expect(find.bySemanticsLabel("Disclaimer"), findsAtLeastNWidgets(1));
      expect(find.bySemanticsLabel(RegExp("^Disclaimer\\. ")), findsNothing);
      expect(find.textContaining("This app was created"), findsOneWidget);
    });

    testWidgets('category explanation dialog', (tester) async {
      await pumpWithLocalizations(tester, const CategoryExplanation());
      expect(
        tester.widget<AlertDialog>(find.byType(AlertDialog)).semanticLabel,
        "Explanation",
      );
      expect(find.byType(RichText), findsWidgets);
    });

    testWidgets('warning level explanation dialog', (tester) async {
      await pumpWithLocalizations(tester, const MessageTypeExplanation());
      expect(
        tester.widget<AlertDialog>(find.byType(AlertDialog)).semanticLabel,
        "Warning levels",
      );
    });

    testWidgets('severity explanation dialog', (tester) async {
      await pumpWithLocalizations(tester, const WarningSeverityExplanation());
      expect(
        tester.widget<AlertDialog>(find.byType(AlertDialog)).semanticLabel,
        "Severity",
      );
    });

    testWidgets('response type explanation dialog', (tester) async {
      await pumpWithLocalizations(
        tester,
        const WarningResponseTypeExplanation(
          responseTypes: [ResponseType.shelter],
        ),
      );
      expect(
        tester.widget<AlertDialog>(find.byType(AlertDialog)).semanticLabel,
        "Response type",
      );
    });

    testWidgets('missing distributor dialog', (tester) async {
      await pumpWithLocalizations(tester, const NoUPDistributorFoundDialog());
      expect(
        tester.widget<AlertDialog>(find.byType(AlertDialog)).semanticLabel,
        "No push distributor found",
      );
    });

    testWidgets('privacy dialog', (tester) async {
      await pumpWithLocalizations(tester, const PrivacyDialog());
      expect(
        tester.widget<AlertDialog>(find.byType(AlertDialog)).semanticLabel,
        "Privacy",
      );
    });

    testWidgets('delete place dialog', (tester) async {
      final place = Place(
        id: "place-1",
        name: "Kreis Musterstadt",
        boundingBox: BoundingBox(
          minLatLng: const LatLng(50.0, 8.0),
          maxLatLng: const LatLng(51.0, 9.0),
        ),
      );

      await pumpWithLocalizations(tester, DeletePlaceDialog(myPlace: place));
      expect(
        tester.widget<AlertDialog>(find.byType(AlertDialog)).semanticLabel,
        "Delete place?",
      );
    });

    testWidgets('theme dialog', (tester) async {
      await pumpWithLocalizations(tester, const ChooseThemeDialog());
      expect(
        tester.widget<SimpleDialog>(find.byType(SimpleDialog)).semanticLabel,
        "Select color theme",
      );
    });
  });

  group('notification severity slider', () {
    testWidgets('announces the localized severity instead of a percentage', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpWithLocalizations(
        tester,
        const Scaffold(
          body: NotificationPreferencesListTileWidget(name: "Weather"),
        ),
      );

      final slider = find.byType(Slider);
      expect(slider, findsOneWidget);

      final data = tester.getSemantics(slider).getSemanticsData();
      expect(data.label, "Minimum severity to notify");
      expect(data.value, "Minor Messages");
      expect(data.value, isNot(contains("%")));
      expect(data.flagsCollection.isSlider, isTrue);
      handle.dispose();
    });
  });

  group('empty my places exposes an accessible add-place action', () {
    testWidgets('the empty state keeps one add-place FAB with a tooltip', (
      tester,
    ) async {
      var addPressed = false;
      await pumpWithLocalizations(
        tester,
        MyPlacesView(
          onAddPlacePressed: () => addPressed = true,
          onPlacePressed: (_) {},
          onNotificationSelfCheckPressed: () {},
        ),
        emptyPlaces: true,
      );

      // only one button exists and it is the FAB with an accessible tooltip
      final fabTooltip = find.byTooltip("open new page to add a place");
      expect(fabTooltip, findsOneWidget);

      await tester.tap(fabTooltip);
      expect(addPressed, isTrue);
    });
  });

  group('F5: push setup error banner is one semantic element', () {
    testWidgets('the tappable banner carries the combined label', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpWithLocalizations(
        tester,
        const Scaffold(
          body: ConnectionError(onNotificationSelfCheckPressed: _noop),
        ),
        emptyPlaces: true,
        pushNotificationSetupError: true,
      );

      // The banner is rendered (both text lines) …
      expect(find.byType(InkWell), findsWidgets);
      // … and the label is attached to the tappable node itself, so screen
      // readers do not focus an unlabeled button next to the text.
      final data = tester.getSemantics(find.byType(InkWell)).getSemanticsData();
      expect(
        data.label,
        "Detected problem with push notifications. "
        "Tap here for more information",
      );
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      handle.dispose();
    });
  });
}

/// placeholder used for the ConnectionError test
void _noop() {}
