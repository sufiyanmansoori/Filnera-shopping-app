import 'package:material_ui/material_ui.dart';
import 'package:filnera/features/orders/data/models/tracking_event_model.dart';
import 'package:filnera/features/orders/presentation/widgets/order_timeline_widget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('classifies completed and pending tracking statuses', () {
    expect(const TrackingEvent(status: 'packed').isCompleted, isTrue);
    expect(const TrackingEvent(status: 'pending_payment').isCompleted, isFalse);
  });

  testWidgets('shows tracking details and pending future steps', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OrderTimelineWidget(
            currentStatus: 'shipped',
            events: [
              TrackingEvent(
                status: 'confirmed',
                message: 'Order confirmed by seller',
                timestamp: DateTime.parse('2026-12-22T10:00:00.000Z'),
              ),
              TrackingEvent(
                status: 'shipped',
                message: 'Package left the hub',
                location: 'Lucknow Hub',
                timestamp: DateTime.parse('2026-12-22T12:00:00.000Z'),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Order placed'), findsOneWidget);
    expect(find.text('Shipped'), findsOneWidget);
    expect(find.textContaining('Package left the hub'), findsOneWidget);
    expect(find.textContaining('Lucknow Hub'), findsOneWidget);
    expect(find.textContaining('2026'), findsNWidgets(2));
    expect(find.text('Out for delivery'), findsOneWidget);
    expect(find.byIcon(Icons.radio_button_unchecked), findsWidgets);
    expect(find.byIcon(Icons.check_circle), findsNWidgets(3));
  });
}
