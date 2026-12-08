import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_app_state.dart';
import 'package:foss_warn/extensions/context.dart';
import 'package:foss_warn/logging.dart';
import 'package:material_ui/material_ui.dart';

class ErrorDialog extends ConsumerStatefulWidget {
  const ErrorDialog({super.key});

  @override
  ConsumerState<ErrorDialog> createState() => _ErrorDialogState();
}

class _ErrorDialogState extends ConsumerState<ErrorDialog> {
  static const int _maxEntries = 50;

  final ScrollController _vertical = ScrollController();

  // Loaded once per dialog instead of on every build: the old code created a
  // new Future inside build(), so every setState re-read the whole log file.
  late final Future<List<LogEntry>> _logEntries = AppLogger.readEntries(
    maxEntries: _maxEntries,
  );

  @override
  void dispose() {
    _vertical.dispose();
    super.dispose();
  }

  String _render(List<LogEntry> entries) {
    if (entries.isEmpty) return 'No log entries recorded.';
    return entries.map((entry) => entry.displayText).join('\n');
  }

  @override
  Widget build(BuildContext context) {
    var localization = context.localizations;

    // we are just reading the appState value once to avoid rebuilding the
    // widget everytime the update loop sets the error state to true which
    // result in a short time where the dialog is hidden. Reading it just once
    // leads to a stable dialog
    var appState = ref.read(appStateProvider);

    return FutureBuilder<List<LogEntry>>(
      future: _logEntries,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }

        final log = _render(snapshot.data ?? const []);

        return AlertDialog(
          semanticLabel: localization.error_dialog_headline,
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
              const Padding(padding: EdgeInsets.all(8.0), child: Divider()),
              Expanded(
                child: Scrollbar(
                  controller: _vertical,
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    controller: _vertical,
                    child: SelectableText(
                      log,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),
              ),
              Row(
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
                  Text(localization.error_dialog_hide_error_bar),
                ],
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
        );
      },
    );
  }
}
