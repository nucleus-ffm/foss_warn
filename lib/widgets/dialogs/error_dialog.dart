import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_app_state.dart';
import 'package:foss_warn/class/class_error_logger.dart';
import 'package:foss_warn/extensions/context.dart';

class ErrorDialog extends ConsumerStatefulWidget {
  const ErrorDialog({super.key});

  @override
  ConsumerState<ErrorDialog> createState() => _ErrorDialogState();
}

class _ErrorDialogState extends ConsumerState<ErrorDialog> {
  // used to scroll horizontal and vertical at the same time
  final ScrollController _horizontal = ScrollController(),
      _vertical = ScrollController();

  @override
  void dispose() {
    _horizontal.dispose();
    _vertical.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var localization = context.localizations;

    // we are just reading the appState value once to avoid rebuilding the
    // widget everytime the update loop sets the error state to true which
    // result in a short time where the dialog is hidden. Reading it just once
    // leads to a stable dialog
    var appState = ref.read(appStateProvider);

    return FutureBuilder<String>(
      future: ErrorLogger.readLog(
        errorMessage: localization.error_log_read_failed,
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done) {
          if (snapshot.hasData) {
            final String log = snapshot.data!;
            return Semantics(
              container: true,
              liveRegion: true,
              label:
                  "${localization.error_dialog_headline}. "
                  "${localization.error_dialog_description}",
              child: AlertDialog(
                title: Text(localization.error_dialog_headline),
                content: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      localization.error_dialog_description,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(localization.error_dialog_privacy),
                    const SizedBox(height: 5),
                    Text(
                      localization.error_dialog_instruction_headline,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(localization.error_dialog_instruction_body),
                    const Padding(
                      padding: EdgeInsets.all(8.0),
                      child: Divider(),
                    ),
                    Expanded(
                      child: Scrollbar(
                        controller: _horizontal,
                        thumbVisibility: true,
                        trackVisibility: true,
                        notificationPredicate: (notify) => notify.depth == 1,
                        child: SingleChildScrollView(
                          controller: _vertical,
                          scrollDirection: Axis.vertical,
                          child: SingleChildScrollView(
                            controller: _horizontal,
                            scrollDirection: Axis.horizontal,
                            child: Text(log),
                          ),
                        ),
                      ),
                    ),
                    MergeSemantics(
                      child: Row(
                        children: [
                          Checkbox(
                            value: !appState.error,
                            onChanged: (value) {
                              setState(() {
                                var appStateService = ref.read(
                                  appStateProvider.notifier,
                                );
                                appStateService.setError(!(value ?? true));
                              });
                            },
                          ),
                          Expanded(
                            child: Text(
                              localization.error_dialog_hide_error_bar,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                actions: <Widget>[
                  TextButton(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: log));
                      final snackBar = SnackBar(
                        content: Text(
                          localization.error_dialog_copy_success,
                          style: const TextStyle(color: Colors.black),
                        ),
                        backgroundColor: Colors.green[100],
                      );
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(snackBar);
                    },
                    child: Text(
                      localization.error_dialog_copy,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.secondary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                    child: Text(
                      localization.main_dialog_close,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.secondary,
                      ),
                    ),
                  ),
                ],
              ),
            );
          } else {
            debugPrint("Error getting system information: ${snapshot.error}");
            return Text(
              localization.generic_error,
              style: const TextStyle(color: Colors.red),
            );
          }
        } else {
          return const CircularProgressIndicator();
        }
      },
    );
  }
}
