import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/extensions/context.dart';
import 'package:foss_warn/services/translate_and_colorize_warning.dart';
import 'package:foss_warn/services/warnings.dart';
import 'package:foss_warn/views/alert_update_thread_view.dart';
import 'package:foss_warn/widgets/dialogs/category_explanation.dart';
import 'package:foss_warn/widgets/dialogs/message_type_explanation.dart';

import '../class/class_warn_message.dart';
import '../class/class_area.dart';

class WarningWidget extends ConsumerWidget {
  const WarningWidget({
    required this._warnMessage,
    required this._isMyPlaceWarning,
    required this.onAlertPressed,
    required this.onAlertUpdateThreadPressed,
    this._updateThread,
    super.key,
  });

  final void Function(String id, String subscriptionId) onAlertPressed;
  final void Function() onAlertUpdateThreadPressed;
  final List<WarnMessage>? _updateThread;
  final WarnMessage _warnMessage;
  final bool _isMyPlaceWarning;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var localizations = context.localizations;

    List<String> areaList = []; //@todo rename

    List<String> generateAreaList() {
      List<String> result = [];
      for (Area myArea in _warnMessage.info[0].area) {
        // sometimes there is a long list of areas separated with ","
        // we split them to only show the first one in the overview
        List<String> listOfAreas = myArea.description.split(",");
        for (int i = 0; i < listOfAreas.length; i++) {
          result.add(listOfAreas[i]);
        }
      }
      return result;
    }

    Widget buildReadStateButton() {
      // do not show a clickable red/green button for non-my-place warnings
      // if _isMyPlaceWarning = true
      // the read state of these warning is not saved anyways

      if (!_isMyPlaceWarning) {
        return IconButton(
          onPressed: null,
          icon: Icon(
            Icons.warning_amber_outlined,
            color: Colors.grey,
            semanticLabel: localizations.warning_widget_unread,
          ),
        );
      }

      return Semantics(
        checked: _warnMessage.read,
        child: IconButton(
          tooltip: _warnMessage.read
              ? localizations.warning_widget_mark_as_unread
              : localizations.warning_widget_mark_as_read,
          onPressed: () async {
            var alertsService = ref.read(processedAlertsProvider.notifier);
            final newReadState = !_warnMessage.read;
            alertsService.updateAlert(
              _warnMessage.copyWith(read: newReadState),
            );
            // let the screen reader announce the state change (WCAG 4.1.3)
            SemanticsService.sendAnnouncement(
              View.of(context),
              newReadState
                  ? localizations.warning_widget_marked_as_read
                  : localizations.warning_widget_marked_as_unread,
              Directionality.of(context),
            );
          },
          icon: Icon(
            _warnMessage.read
                ? Icons.mark_chat_read
                : Icons.warning_amber_outlined,
            semanticLabel: _warnMessage.read
                ? localizations.warning_widget_read
                : localizations.warning_widget_unread,
            color: _warnMessage.read ? Colors.green : Colors.red,
          ),
        ),
      );
    }

    areaList = generateAreaList();

    return Card(
      child: InkWell(
        onTap: () => onAlertPressed(_warnMessage.fpasId, _warnMessage.placeId),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              buildReadStateButton(),
              const SizedBox(width: 5),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          color: Colors.indigo,
                          child: InkWell(
                            onTap: () {
                              showDialog(
                                context: context,
                                builder: (BuildContext context) {
                                  return const CategoryExplanation();
                                },
                              );
                            },
                            // category and message type chips are interactive,
                            // enforce a minimal touch target size (WCAG 2.5.8)
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minHeight: 24,
                                minWidth: 24,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Text(
                                  _warnMessage.info[0].category.isNotEmpty
                                      ? _warnMessage.info[0].category[0]
                                            .getLocalizedName(context)
                                      : "", //@todo display more then one category if available
                                  style: Theme.of(context)
                                      .textTheme
                                      .displaySmall,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          color: _warnMessage.messageType.color,
                          child: InkWell(
                            onTap: () {
                              showDialog(
                                context: context,
                                builder: (BuildContext context) {
                                  return const MessageTypeExplanation();
                                },
                              );
                            },
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minHeight: 24,
                                minWidth: 24,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Text(
                                  _warnMessage.messageType.getLocalizedName(
                                    context,
                                  ),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            width: 100,
                            child: Text(
                              areaList.length > 1
                                  ? "${areaList.first} ${localizations.warning_widget_and} ${areaList.length - 1} ${localizations.warning_widget_other}"
                                  : areaList.isNotEmpty
                                  ? areaList.first
                                  : localizations.warning_widget_unknown,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _warnMessage.info[0].headline,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 5),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          Text(
                            formatSentDate(_warnMessage.sent, context),
                            style: const TextStyle(fontSize: 12),
                          ),
                          const SizedBox(width: 20),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                children: [
                  IconButton(
                    tooltip: localizations.warning_widget_more_info_tooltip,
                    onPressed: () => onAlertPressed(
                      _warnMessage.fpasId,
                      _warnMessage.placeId,
                    ),
                    icon: const Icon(Icons.read_more),
                  ),
                  (_updateThread != null && _updateThread.length > 1)
                      ? IconButton(
                          tooltip: localizations
                              .warning_widget_update_thread_tooltip,
                          onPressed: () {
                            ref
                                .read(
                                  alertUpdateThreadViewModelProvider.notifier,
                                )
                                .state = AlertUpdateThreadViewModel(
                              latestAlert: _updateThread[0],
                              previousNowUpdatedAlerts: _updateThread.sublist(
                                1,
                                _updateThread.length,
                              ),
                            );
                            onAlertUpdateThreadPressed();
                          },
                          icon: const Icon(Icons.account_tree),
                        )
                      : const SizedBox(),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
