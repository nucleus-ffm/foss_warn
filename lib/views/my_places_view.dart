import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/extensions/context.dart';
import 'package:foss_warn/services/warnings.dart';
import 'package:foss_warn/utils/responsive_layout.dart';

import '../widgets/my_place_widget.dart';
import '../services/list_handler.dart';
import '../widgets/connection_error_widget.dart';

class MyPlacesView extends ConsumerStatefulWidget {
  const MyPlacesView({
    required this.onAddPlacePressed,
    required this.onPlacePressed,
    required this.onNotificationSelfCheckPressed,
    super.key,
  });

  final VoidCallback onAddPlacePressed;
  final void Function(String placeSubscriptionId) onPlacePressed;
  final VoidCallback onNotificationSelfCheckPressed;

  @override
  ConsumerState<MyPlacesView> createState() => _MyPlacesState();
}

class _MyPlacesState extends ConsumerState<MyPlacesView>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var localizations = context.localizations;

    var places = ref.watch(myPlacesProvider);
    // watching the alerts keeps the polling timer running and feeds the
    // alert count of every place widget
    ref.watch(alertsProvider);

    return Stack(
      fit: StackFit.expand,
      children: [
        Column(
          children: [
            ConnectionError(
              onNotificationSelfCheckPressed:
                  widget.onNotificationSelfCheckPressed,
            ),
            Expanded(
              child: places.isEmpty
                  ? Column(
                      mainAxisSize: MainAxisSize.max,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          localizations.all_warnings_no_places_chosen,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          localizations.all_warnings_no_places_chosen_text,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    )
                  : SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
                      child: ResponsiveContent(
                        maxWidth: 1600,
                        child: ResponsiveMultiColumn(
                          minColumnWidth: 340,
                          maxColumns: 3,
                          children: places
                              .map(
                                (place) => MyPlaceWidget(
                                  place: place,
                                  onPressed: widget.onPlacePressed,
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ),
            ),
          ],
        ),
        Positioned(
          bottom: 16,
          right: 16,
          child: FloatingActionButton(
            tooltip: localizations.my_places_view_add_new_place_button_tooltip,
            onPressed: widget.onAddPlacePressed,
            child: const Icon(Icons.add),
          ),
        ),
      ],
    );
  }
}
