import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/extensions/context.dart';
import 'package:foss_warn/services/warnings.dart';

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
        //check if myPlaceList is empty, if not show list else show text
        if (places.isNotEmpty) ...[
          SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 65),
              child: Column(
                children: [
                  ConnectionError(
                    onNotificationSelfCheckPressed:
                        widget.onNotificationSelfCheckPressed,
                  ),
                  ...places.map(
                    (place) => MyPlaceWidget(
                      place: place,
                      onPressed: widget.onPlacePressed,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ] else ...[
          Column(
            mainAxisSize: MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              ConnectionError(
                onNotificationSelfCheckPressed:
                    widget.onNotificationSelfCheckPressed,
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.max,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      localizations.all_warnings_no_places_chosen,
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
                ),
              ),
            ],
          ),
          // decorative curved arrow that points at the add-place button,
          // it is intentionally not interactive
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: CustomPaint(
                  painter: _CurvedArrowToAddButtonPainter(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ),
          ),
        ],
        Positioned(
          bottom: 10,
          right: 10,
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

/// Draws a decorative curved arrow that points at the add-place button in the
/// bottom right corner, guiding the user from the empty-state text to the
/// floating action button.
class _CurvedArrowToAddButtonPainter extends CustomPainter {
  const _CurvedArrowToAddButtonPainter({required this.color});

  /// the colour of the arrow
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // the FAB is positioned at bottom:10, right:10 and has a default size of
    // 56x56, so its centre sits at these coordinates
    final fabCenter = Offset(size.width - 10 - 28, size.height - 10 - 28);
    const fabRadius = 28.0;
    // how far the arrow head stops before the button
    const headPadding = 10.0;

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // start below the empty-state text, run straight down and then turn right
    // into the button, ending at its left side with some padding
    final start = Offset(size.width * 0.45, size.height * 0.58);
    final end = Offset(fabCenter.dx - fabRadius - headPadding, fabCenter.dy);

    final curve = Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(
        start.dx,
        end.dy, // keep the curve vertical on the way down
        end.dx,
        end.dy, // then pull it right towards the button
        end.dx,
        end.dy,
      );
    canvas.drawPath(curve, stroke);

    // arrow head pointing right at the button, still ending before it
    const direction = Offset(1, 0);
    const normal = Offset(0, -1);
    const headLength = 22.0;

    final tip = end;
    final back = tip - direction * headLength;
    final wing1 = back + normal * headLength * 0.6;
    final wing2 = back - normal * headLength * 0.6;

    final head = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(wing1.dx, wing1.dy)
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(wing2.dx, wing2.dy);
    canvas.drawPath(head, stroke);
  }

  @override
  bool shouldRepaint(_CurvedArrowToAddButtonPainter oldDelegate) =>
      oldDelegate.color != color;
}
