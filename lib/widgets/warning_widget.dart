import 'package:material_ui/material_ui.dart';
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
        return const IconButton(
          onPressed: null,
          icon: Icon(Icons.warning_amber_outlined, color: Colors.grey),
        );
      }

      return IconButton(
        onPressed: () async {
          var alertsService = ref.read(processedAlertsProvider.notifier);
          alertsService.updateAlert(
            _warnMessage.copyWith(read: !_warnMessage.read),
          );
        },
        icon: _warnMessage.read
            ? const Icon(Icons.mark_chat_read, color: Colors.green)
            : const Icon(Icons.warning_amber_outlined, color: Colors.red),
      );
    }

    areaList = generateAreaList();

    var theme = Theme.of(context);

    Widget buildTag({
      required Color color,
      required Widget child,
      required VoidCallback onTap,
    }) {
      return Material(
        color: color,
        borderRadius: BorderRadius.circular(4),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          child: Padding(padding: const EdgeInsets.all(5), child: child),
        ),
      );
    }

    var areaText = areaList.length > 1
        ? "${areaList.first} ${localizations.warning_widget_and} ${areaList.length - 1} ${localizations.warning_widget_other}"
        : areaList.isNotEmpty
        ? areaList.first
        : localizations.warning_widget_unknown;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onAlertPressed(_warnMessage.fpasId, _warnMessage.placeId),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              buildReadStateButton(),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (_warnMessage.info[0].category.isNotEmpty)
                          buildTag(
                            color: Colors.indigo,
                            child: Text(
                              _warnMessage.info[0].category[0].getLocalizedName(
                                context,
                              ),
                              style: Theme.of(context).textTheme.displaySmall,
                            ),
                            onTap: () {
                              showDialog(
                                context: context,
                                builder: (BuildContext context) {
                                  return const CategoryExplanation();
                                },
                              );
                            },
                          ),
                        buildTag(
                          color: _warnMessage.messageType.color,
                          child: Text(
                            _warnMessage.messageType.getLocalizedName(context),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.white,
                            ),
                          ),
                          onTap: () {
                            showDialog(
                              context: context,
                              builder: (BuildContext context) {
                                return const MessageTypeExplanation();
                              },
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _warnMessage.info[0].headline,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.place_outlined,
                          size: 14,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            areaText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatSentDate(_warnMessage.sent, context),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: () => onAlertPressed(
                      _warnMessage.fpasId,
                      _warnMessage.placeId,
                    ),
                    icon: const Icon(Icons.read_more),
                  ),
                  if (_updateThread != null && _updateThread.length > 1)
                    IconButton(
                      tooltip:
                          localizations.warning_widget_update_thread_tooltip,
                      onPressed: () {
                        ref
                            .read(alertUpdateThreadViewModelProvider.notifier)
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
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
