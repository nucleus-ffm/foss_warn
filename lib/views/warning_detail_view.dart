import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_alert_archive.dart';
import 'package:foss_warn/class/class_area.dart';
import 'package:foss_warn/class/class_notification_service.dart';
import 'package:foss_warn/class/class_user_preferences.dart';
import 'package:foss_warn/class/class_warn_message.dart';
import 'package:foss_warn/enums/severity.dart';
import 'package:foss_warn/extensions/context.dart';
import 'package:foss_warn/extensions/list.dart';
import 'package:foss_warn/services/alert_text_parser.dart';
import 'package:foss_warn/services/translate_and_colorize_warning.dart';
import 'package:foss_warn/services/url_launcher.dart';
import 'package:foss_warn/services/warnings.dart';
import 'package:foss_warn/utils/responsive_layout.dart';
import 'package:foss_warn/widgets/dialogs/warning_severity_explanation.dart';
import 'package:foss_warn/widgets/formatted_alert_text.dart';
import 'package:foss_warn/widgets/map_widget.dart';
import 'package:latlong2/latlong.dart';

import 'package:share_plus/share_plus.dart';

import '../routes.dart';
import '../widgets/dialogs/warning_response_type_explanation.dart';

List<String> _generateAreaDescriptionList({
  required WarnMessage alert,
  required int length,
}) {
  List<String> result = [];
  int counter = 0;
  bool addAll = false;
  if (length == -1) {
    addAll = true;
  }
  for (Area area in alert.info[0].area) {
    List<String> splitDescription = area.description.split(",");
    for (int i = 0; i < splitDescription.length; i++) {
      String areaDescritpion = splitDescription[i];
      if ((counter <= length || addAll) &&
          areaDescritpion != "polygonal event area") {
        result.add(areaDescritpion);
        counter++;
      } else {
        break;
      }
    }
  }
  return result;
}

/// Finds the warning with [fpasId], preferring the copy for [subscriptionId]
/// but accepting any copy of the same alert.
///
/// The live store can hold the same CAP alert once per subscribed place, while
/// the archive stores a single copy (deduplicated by FPAS id). When the user
/// comes from the archive, the place id in the route belongs to the archived
/// copy and may not match the place id of any live copy - and the detail
/// content only depends on the FPAS id - so matching on the id alone is a safe
/// fallback and prevents the "alert gone" redirect for a live alert that just
/// arrived under a slightly different place.
WarnMessage? _findWarningForRoute(
  List<WarnMessage> alerts,
  String fpasId,
  String subscriptionId,
) {
  return alerts.firstWhereOrNull(
        (alert) => alert.fpasId == fpasId && alert.placeId == subscriptionId,
      ) ??
      alerts.firstWhereOrNull((alert) => alert.fpasId == fpasId);
}

// @TODO(Nucleus) think about moving code to better place and think about replacing this with something better
String _replaceHTMLTags(String text) {
  String replacedText = text;
  replacedText = replacedText.replaceAll("<br/>", "\n");
  replacedText = replacedText.replaceAll("<br />", "\n");
  replacedText = replacedText.replaceAll("<br>", "\n");
  replacedText = replacedText.replaceAll("br>", "\n");
  replacedText = replacedText.replaceAll("&nbsp;", " ");
  replacedText = replacedText.replaceAll("\\n", "\n");
  replacedText = replacedText.replaceAll("\\\n", " ");
  return replacedText;
}

class DetailScreen extends ConsumerStatefulWidget {
  final String warningFPASIdentifer;
  final String subscriptionId;

  const DetailScreen({
    required this.warningFPASIdentifer,
    required this.subscriptionId,
    super.key,
  });

  @override
  ConsumerState<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends ConsumerState<DetailScreen> {
  final MapController mapController = MapController();

  /// Set when the alert is not part of the live list but was found in the
  /// local archive (the archive does not write into the live store, so the
  /// detail screen has to look it up there).
  WarnMessage? _archivedWarning;

  /// Whether the archive was already consulted for this alert. This gates the
  /// "alert gone" redirect: without it, every archive alert would bounce back
  /// to the home screen before the async lookup has finished.
  bool _lookedUpArchive = false;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      var warning = _findWarningForRoute(
        ref.read(processedAlertsProvider),
        widget.warningFPASIdentifer,
        widget.subscriptionId,
      );

      if (warning != null) {
        // update the read state of the alert
        var alertsService = ref.read(processedAlertsProvider.notifier);
        alertsService.updateAlert(warning.copyWith(read: true));

        // cancel the notification
        await NotificationService.cancelOneNotification(
          warning.fpasId.hashCode,
        );
        return;
      }

      // not a live alert - maybe the user came from the local archive
      final store = await ref.read(alertArchiveStoreProvider.future);
      final archived = await store.read();
      final archivedWarning = _findWarningForRoute(
        archived,
        widget.warningFPASIdentifer,
        widget.subscriptionId,
      );
      if (!mounted) return;
      setState(() {
        _archivedWarning = archivedWarning;
        _lookedUpArchive = true;
      });
    });
  }

  @override
  void dispose() {
    mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var theme = Theme.of(context);
    var localizations = context.localizations;

    var userPreferences = ref.watch(userPreferencesProvider);

    WarnMessage? liveWarning = ref.watch(
      processedAlertsProvider.select(
        (value) => _findWarningForRoute(
          value,
          widget.warningFPASIdentifer,
          widget.subscriptionId,
        ),
      ),
    );
    final warning = liveWarning ?? _archivedWarning;

    // check if the waring still exists, and return user to home screen if not
    if (warning == null) {
      if (!_lookedUpArchive) {
        // the archive lookup is still running; do not redirect yet
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      debugPrint("Alert gone, returning to home screen");
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        var routes = ref.read(routesProvider);
        routes.go("/");
      });
      return const Scaffold(body: Center(child: Text("No alert to display.")));
    }

    List<String> areaDescriptionList = _generateAreaDescriptionList(
      alert: warning,
      length: -1,
    );

    Future<void> onSharePressed() async {
      var instructionText = alertTextToPlainText(warning.info[0].instruction);

      var shareText = warning.info[0].headline;
      shareText +=
          "\n\n${localizations.warning_from(formatSentDate(warning.sent, context))}";
      shareText += "\n\n${localizations.warning_context_information}";
      shareText +=
          "\n${localizations.warning_type(warning.messageType.getLocalizedName(context))}";
      shareText +=
          "\n${localizations.warning_severity(warning.info[0].severity.getLocalizedName(context))}";
      shareText +=
          "\n\n${localizations.warning_region(areaDescriptionList.toString().substring(1, areaDescriptionList.toString().length - 1))}";
      shareText +=
          "\n\n${localizations.warning_description(alertTextToPlainText(warning.info[0].description))}";
      shareText +=
          "\n\n${localizations.warning_recommended_action(instructionText.isNotEmpty ? instructionText : "n.a.")}";
      shareText += "\n\n${localizations.warning_source(warning.sender)}";
      shareText += "\n\n-- ${localizations.warning_shared_by_foss_warn} --";
      String shareSubject = warning.info[0].headline;

      var box = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          text: shareText,
          subject: shareSubject,
          sharePositionOrigin: box!.localToGlobal(Offset.zero) & box.size,
        ),
      );
    }

    Widget buildHeadline() {
      return Text(
        warning.info[0].headline,
        style: theme.textTheme.displayLarge,
      );
    }

    Widget buildDateInformation() {
      final dateStyle = TextStyle(
        fontSize: userPreferences.warningFontSize,
        fontWeight: FontWeight.bold,
      );

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "${localizations.warning_from_title}: ${formatSentDate(warning.sent, context)}",
            style: dateStyle,
          ),
          if (warning.info[0].effective != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 1),
              child: Text(
                "${localizations.warning_effective} ${formatSentDate(warning.info[0].effective ?? "n.a.", context)}",
                style: dateStyle,
              ),
            ),
          ],
          if (warning.info[0].onset != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 1, bottom: 1),
              child: Text(
                "${localizations.warning_onset} ${formatSentDate(warning.info[0].onset ?? "n.a.", context)}",
                style: dateStyle,
              ),
            ),
          ],
          if (warning.info[0].expires != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 1, bottom: 1),
              child: Text(
                "${localizations.warning_expires} ${formatSentDate(warning.info[0].expires ?? "n.a.", context)}",
                style: dateStyle,
              ),
            ),
          ],
        ],
      );
    }

    Widget buildDescription() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Description(alert: warning),
          if (warning.info[0].instruction != null) ...[
            _Instruction(instruction: warning.info[0].instruction!),
          ],
        ],
      );
    }

    Widget buildTagsRegionAndMap() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Tags(alert: warning),
          const SizedBox(height: 20),
          _Region(alert: warning),
          const SizedBox(height: 20),
          if (warning.info.first.area.first.geoJson != "{}") ...[
            _Map(
              mapController: mapController,
              alert: warning,
              ref: ref,
              height: context.isExpandedWindow ? 240 : 200,
            ),
            const SizedBox(height: 20),
          ],
        ],
      );
    }

    Widget buildSources() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Source(alert: warning),
          const SizedBox(height: 20),
          if (warning.info[0].contact != null) ...[
            _Contact(alert: warning),
            const SizedBox(height: 20),
          ],
          if (warning.info[0].web != null) ...[_Web(alert: warning)],
        ],
      );
    }

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        buildHeadline(),
        const SizedBox(height: 10),
        buildDateInformation(),
      ],
    );

    final content = context.isExpandedWindow
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    header,
                    const SizedBox(height: 20),
                    buildDescription(),
                  ],
                ),
              ),
              const SizedBox(width: 32),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [buildTagsRegionAndMap(), buildSources()],
                ),
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              header,
              const SizedBox(height: 20),
              buildTagsRegionAndMap(),
              buildDescription(),
              const SizedBox(height: 20),
              buildSources(),
            ],
          );

    return Scaffold(
      appBar: AppBar(
        title: Text(warning.info[0].headline),
        actions: [
          IconButton(
            tooltip: localizations.warning_share,
            onPressed: onSharePressed,
            icon: const Icon(Icons.share),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        child: ResponsiveContent(
          maxWidth: 1200,
          padding: EdgeInsets.symmetric(
            horizontal: context.isCompactWindow ? 16 : 24,
            vertical: 16,
          ),
          child: content,
        ),
      ),
    );
  }
}

class _Region extends ConsumerStatefulWidget {
  const _Region({required this.alert});

  final WarnMessage alert;

  @override
  ConsumerState<_Region> createState() => _RegionState();
}

class _RegionState extends ConsumerState<_Region> {
  bool showMore = false;

  @override
  Widget build(BuildContext context) {
    var localizations = context.localizations;

    var userPreferences = ref.watch(userPreferencesProvider);

    var areaDescriptionList = _generateAreaDescriptionList(
      alert: widget.alert,
      length: -1,
    );

    var regionsString =
        _generateAreaDescriptionList(
          alert: widget.alert,
          length: 10,
        ).toString().substring(
          1,
          _generateAreaDescriptionList(
                alert: widget.alert,
                length: 10,
              ).toString().length -
              1,
        );
    if (showMore) {
      regionsString = areaDescriptionList.toString().substring(
        1,
        areaDescriptionList.toString().length - 1,
      );
    }

    void onShowMorePressed() {
      showMore = !showMore;
      setState(() {});
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.map),
            const SizedBox(width: 5),
            Text(
              localizations.warning_region_title,
              style: TextStyle(
                fontSize: userPreferences.warningFontSize + 5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        SelectableText(
          regionsString,
          style: TextStyle(fontSize: userPreferences.warningFontSize),
        ),
        if (areaDescriptionList.length > 10) ...[
          InkWell(
            onTap: onShowMorePressed,
            child: showMore
                ? Text(
                    localizations.warning_show_less,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
                    ),
                  )
                : Text(
                    localizations.warning_show_more,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.green,
                    ),
                  ),
          ),
        ],
      ],
    );
  }
}

class _Tags extends ConsumerWidget {
  const _Tags({required this.alert});

  final WarnMessage alert;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var localizations = context.localizations;

    var userPreferences = ref.watch(userPreferencesProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.tag),
            const SizedBox(width: 5),
            Text(
              localizations.warning_tags,
              style: TextStyle(
                fontSize: userPreferences.warningFontSize + 5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Wrap(
          children: [
            _TagButton(
              color: Colors.deepPurple,
              eventType: localizations.warning_event,
              info: alert.info[0].event,
            ),
            _TagButton(
              color: alert.messageType.color,
              eventType: localizations.warning_type_title,
              info: alert.messageType.getLocalizedName(context),
            ),
            _TagButton(
              color: Severity.getColorForSeverity(alert.info[0].severity),
              eventType: localizations.warning_severity_title,
              info: alert.info[0].severity.getLocalizedName(context),
              dialogAction: () => const WarningSeverityExplanation(),
            ),
            if (alert.info[0].responseType != null &&
                alert.info[0].responseType!.isNotEmpty) ...[
              _TagButton(
                color: Colors.lightGreen,
                eventType: localizations.warning_response_type_title,
                info: alert.info[0].responseType!
                    .map((element) => element.getLocalizedName(context))
                    .toString(),
                dialogAction: () => WarningResponseTypeExplanation(
                  responseTypes: alert.info.first.responseType!,
                ),
              ),
            ],
            // display more metadata button if enabled in the settings
            if (userPreferences.showExtendedMetadata) ...[
              Wrap(
                children: [
                  _TagButton(
                    color: Colors.green,
                    eventType: localizations.warning_urgency,
                    info: alert.info[0].urgency.getLocalizedName(context),
                  ),
                  _TagButton(
                    color: Colors.blueGrey,
                    eventType: localizations.warning_certainty,
                    info: alert.info[0].certainty.getLocalizedName(context),
                  ),
                  _TagButton(
                    color: Colors.amber,
                    eventType: localizations.warning_scope,
                    info: alert.scope.getLocalizedName(context),
                  ),
                  _TagButton(
                    color: Colors.lightBlue[200]!,
                    eventType: localizations.warning_identifier,
                    info: alert.identifier,
                  ),
                  _TagButton(
                    color: Colors.orangeAccent,
                    eventType: localizations.warning_sender,
                    info: alert.sender,
                  ),
                  _TagButton(
                    color: Colors.tealAccent,
                    eventType: localizations.warning_status,
                    info: alert.status.getLocalizedName(context),
                  ),
                  _TagButton(
                    color: Colors.purpleAccent,
                    eventType: localizations.warning_reference,
                    info: alert.references?.identifier.toString() ?? "None",
                  ),
                  _TagButton(
                    color: Colors.lightGreenAccent,
                    eventType: localizations.warning_restriction,
                    info: alert.restriction ?? "None",
                  ),
                  _TagButton(
                    color: Colors.deepPurpleAccent,
                    eventType: localizations.warning_addresses,
                    info: alert.addresses ?? "None",
                  ),
                  _TagButton(
                    color: Colors.lightBlueAccent,
                    eventType: localizations.warning_code,
                    info: alert.code ?? "None",
                  ),
                  _TagButton(
                    color: Colors.pinkAccent,
                    eventType: localizations.warning_note,
                    info: alert.note ?? "None",
                  ),
                  _TagButton(
                    color: Colors.cyanAccent,
                    eventType: localizations.warning_incidents,
                    info: alert.incidents ?? "None",
                  ),
                  _TagButton(
                    color: Colors.teal,
                    eventType: "FPAS ID",
                    info: alert.fpasId,
                    action: () {
                      Clipboard.setData(ClipboardData(text: alert.fpasId));
                      var scaffoldMessenger = ScaffoldMessenger.of(context);
                      final snackBar = SnackBar(
                        content: Text(
                          localizations.system_information_copy_confirmation,
                          style: const TextStyle(color: Colors.black),
                        ),
                        backgroundColor: Colors.green[100],
                      );

                      scaffoldMessenger.showSnackBar(snackBar);
                    },
                  ),
                ],
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _TagButton extends ConsumerWidget {
  const _TagButton({
    required this.color,
    required this.eventType,
    required this.info,
    this.dialogAction,
    this.action,
  });

  final Color color;
  final Widget Function()? dialogAction;
  final void Function()? action;
  final String eventType;
  final String info;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var userPreferences = ref.watch(userPreferencesProvider);

    Future<void> onPressed() async {
      if (dialogAction != null) {
        await showDialog(
          context: context,
          builder: (BuildContext context) {
            return dialogAction!();
          },
        );
      } else if (action != null) {
        return action?.call();
      }
    }

    // hide buttons without values
    if (info == "None") return const SizedBox();

    Widget body = Text(
      "$eventType: $info",
      style: TextStyle(
        color: color.computeLuminance() > 0.5 ? Colors.black : Colors.white,
        fontSize: userPreferences.warningFontSize,
      ),
    );

    if (dialogAction != null || action != null) {
      body = InkWell(
        onTap: onPressed,
        child: Text(
          "$eventType: $info",
          style: TextStyle(
            color: Colors.white,
            fontSize: userPreferences.warningFontSize,
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.all(3),
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: color,
      ),
      child: body,
    );
  }
}

class _Map extends StatelessWidget {
  const _Map({
    required this.mapController,
    required this.alert,
    required this.ref,
    this.height = 200,
  });

  final MapController mapController;
  final WarnMessage alert;
  final WidgetRef ref;
  final double height;

  @override
  Widget build(BuildContext context) {
    var localizations = context.localizations;

    CameraFit createInitCameraFit() {
      List<LatLng> polygonPoints = Area.getListWithAllPolygons(
        alert.info.first.area,
      );

      if (polygonPoints.isNotEmpty) {
        return CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(polygonPoints),
          padding: const EdgeInsets.all(30),
        );
      } else {
        return CameraFit.bounds(
          // set the bounds to the northpol if we don't have any points
          bounds: LatLngBounds.fromPoints([const LatLng(90.0, 0.0)]),
          padding: const EdgeInsets.all(30),
        );
      }
    }

    return SizedBox(
      height: height,
      child: MapWidget(
        smallAttribution: true,
        mapController: mapController,
        initialCameraFit: createInitCameraFit(),
        geoJsonLayers: Area.createListOfPolygonsForAreas(
          alert.info.first.area,
          ref,
        ),
        widgets: [
          Align(
            alignment: Alignment.bottomLeft,
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: FloatingActionButton(
                tooltip: localizations
                    .warning_detail_view_map_center_map_button_tooltip,
                onPressed: () {
                  mapController.fitCamera(createInitCameraFit());
                },
                child: const Icon(Icons.center_focus_strong),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Description extends ConsumerWidget {
  const _Description({required this.alert});

  final WarnMessage alert;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var localizations = context.localizations;

    var userPreferences = ref.watch(userPreferencesProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.description),
            const SizedBox(width: 5),
            Text(
              localizations.warning_description_title,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: userPreferences.warningFontSize + 5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        FormattedAlertText(text: alert.info[0].description),
      ],
    );
  }
}

class _Instruction extends ConsumerWidget {
  const _Instruction({required this.instruction});

  final String instruction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var localizations = context.localizations;

    var userPreferences = ref.watch(userPreferencesProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            const SizedBox(height: 20),
            Row(
              children: [
                const Icon(Icons.shield_rounded),
                const SizedBox(width: 5),
                Text(
                  localizations.warning_recommended_action_title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: userPreferences.warningFontSize + 5,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 2),
        FormattedAlertText(text: instruction),
      ],
    );
  }
}

class _Source extends ConsumerWidget {
  const _Source({required this.alert});

  final WarnMessage alert;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var localizations = context.localizations;

    var userPreferences = ref.watch(userPreferencesProvider);

    var sender = alert.sender.isNotEmpty
        ? alert.sender
        : localizations.alert_publisher_unknown;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.info_outline),
            const SizedBox(width: 5),
            Text(
              localizations.warning_source_title,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: userPreferences.warningFontSize + 5,
              ),
            ),
          ],
        ),
        Text(
          sender,
          style: TextStyle(fontSize: userPreferences.warningFontSize),
        ),
      ],
    );
  }
}

class _Contact extends ConsumerWidget {
  const _Contact({required this.alert});

  final WarnMessage alert;

  /// generate a TextSpan with tappable telephone numbers
  List<TextSpan> _generateContactBody(
    String text, {
    required BuildContext context,
  }) {
    var theme = Theme.of(context);

    List<TextSpan> result = [];
    List<String?> allPhoneNumbers = extractAllPhoneNumbers(text);

    if (allPhoneNumbers.isEmpty) {
      result.add(TextSpan(text: text));
      return result;
    }

    int pointer = 0;
    for (String? phoneNumber in allPhoneNumbers) {
      if (phoneNumber == null) {
        continue;
      }

      int startPos = text.indexOf(phoneNumber, pointer);
      if (startPos == -1) {
        continue;
      }

      int endPos = startPos + phoneNumber.length;

      // add the text before the telephone number to a TextSpan
      result.add(TextSpan(text: text.substring(pointer, startPos)));
      // add the clickable telephone number
      result.add(
        TextSpan(
          text: phoneNumber,
          style: TextStyle(color: theme.colorScheme.tertiary),
          // @TODO(Nucleus): Dispose rapGestureRecognizer?
          recognizer: TapGestureRecognizer()
            ..onTap = () {
              // print("phone number tapped");
              makePhoneCall(phoneNumber);
            },
        ),
      );
      pointer = endPos;
    }

    // add remaining text after the last telephone number
    if (pointer < text.length) {
      result.add(TextSpan(text: text.substring(pointer, text.length)));
    }

    return result;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var localizations = context.localizations;

    var userPreferences = ref.watch(userPreferencesProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.web),
            const SizedBox(width: 5),
            Text(
              localizations.warning_contact,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: userPreferences.warningFontSize + 5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            const Icon(Icons.perm_contact_cal),
            const SizedBox(width: 15),
            Flexible(
              child: SelectableText.rich(
                // key used by unit test
                key: const Key('contactFieldKey'),
                TextSpan(
                  children: _generateContactBody(
                    _replaceHTMLTags(alert.info[0].contact!),
                    context: context,
                  ),
                  style: TextStyle(fontSize: userPreferences.warningFontSize),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Web extends ConsumerWidget {
  const _Web({required this.alert});

  final WarnMessage alert;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var scaffoldMessenger = ScaffoldMessenger.of(context);
    var localizations = context.localizations;

    var userPreferences = ref.watch(userPreferencesProvider);

    Future<void> onPressed() async {
      bool success = await launchUrlInBrowser(alert.info[0].web!);

      if (!success) {
        final snackBar = SnackBar(
          content: Text(
            localizations.failed_to_open_url,
            style: const TextStyle(color: Colors.black),
          ),
          backgroundColor: Colors.red[100],
        );

        scaffoldMessenger.showSnackBar(snackBar);
      }
    }

    return Column(
      children: [
        Row(
          children: [
            const Icon(Icons.web),
            const SizedBox(width: 5),
            Text(
              localizations.warning_website,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: userPreferences.warningFontSize + 5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            const Icon(Icons.open_in_new),
            const SizedBox(width: 5),
            Flexible(
              fit: FlexFit.loose,
              child: TextButton(
                onPressed: onPressed,
                child: Text(
                  alert.info[0].web!,
                  style: TextStyle(fontSize: userPreferences.warningFontSize),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
