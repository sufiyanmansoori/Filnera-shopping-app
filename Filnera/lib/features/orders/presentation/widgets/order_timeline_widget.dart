import 'package:material_ui/material_ui.dart';

import '../../data/models/tracking_event_model.dart';

class OrderTimelineWidget extends StatelessWidget {
  const OrderTimelineWidget({
    super.key,
    required this.events,
    this.currentStatus,
  });

  final List<TrackingEvent> events;
  final String? currentStatus;

  static const _statuses = [
    'pending_payment',
    'confirmed',
    'processing',
    'packed',
    'shipped',
    'out_for_delivery',
    'delivered',
  ];

  static const _titles = {
    'pending_payment': 'Payment pending',
    'confirmed': 'Order placed',
    'processing': 'Processing',
    'packed': 'Packed',
    'shipped': 'Shipped',
    'out_for_delivery': 'Out for delivery',
    'delivered': 'Delivered',
    'cancelled': 'Cancelled',
  };

  @override
  Widget build(BuildContext context) {
    final orderedEvents = List<TrackingEvent>.of(events)
      ..sort((left, right) {
        final leftTime = left.timestamp;
        final rightTime = right.timestamp;
        if (leftTime == null) return rightTime == null ? 0 : -1;
        if (rightTime == null) return 1;
        return leftTime.compareTo(rightTime);
      });
    final normalizedEvents = orderedEvents
        .map(
          (event) => {
            ...event.toJson(),
            'status': _normalizeStatus(event.status),
          },
        )
        .toList();
    final status = _normalizeStatus(
      currentStatus ??
          (normalizedEvents.isEmpty
              ? 'confirmed'
              : normalizedEvents.last['status'] as String),
    );
    final currentIndex = _statuses.indexOf(status);
    final visibleStatuses = status == 'pending_payment'
        ? _statuses
        : _statuses.skip(1).toList();
    final eventByStatus = <String, Map<String, dynamic>>{
      for (final event in normalizedEvents) event['status'] as String: event,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Order progress',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            for (var index = 0; index < visibleStatuses.length; index++)
              _buildStep(
                context,
                status: visibleStatuses[index],
                event: eventByStatus[visibleStatuses[index]],
                index: index,
                count: visibleStatuses.length,
                currentIndex: status == 'pending_payment'
                    ? 0
                    : currentIndex - 1,
              ),
            if (status == 'cancelled' || eventByStatus.containsKey('cancelled'))
              _buildStep(
                context,
                status: 'cancelled',
                event: eventByStatus['cancelled'],
                index: 0,
                count: 1,
                currentIndex: 0,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep(
    BuildContext context, {
    required String status,
    required Map<String, dynamic>? event,
    required int index,
    required int count,
    required int currentIndex,
  }) {
    final isCancelled = status == 'cancelled';
    final isComplete = isCancelled || index < currentIndex;
    final isCurrent = !isCancelled && index == currentIndex;
    final color = isComplete
        ? Colors.green
        : isCurrent
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.outlineVariant;
    final icon = isCancelled
        ? Icons.cancel_outlined
        : isComplete
        ? Icons.check_circle
        : isCurrent
        ? Icons.local_shipping
        : Icons.radio_button_unchecked;
    final title = _titles[status] ?? status;
    final message = event?['message']?.toString() ?? '';
    final location = event?['location']?.toString() ?? '';
    final timestamp = DateTime.tryParse(event?['timestamp']?.toString() ?? '');
    final details = <String>[
      if (message.isNotEmpty && message != title) message,
      if (location.isNotEmpty) location,
      if (timestamp != null)
        MaterialLocalizations.of(context).formatFullDate(timestamp.toLocal()),
    ];

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 30,
            child: Column(
              children: [
                Icon(icon, size: 22, color: color),
                if (index < count - 1)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: isComplete
                          ? Colors.green
                          : Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: isCurrent || isComplete
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isCurrent || isComplete
                          ? Theme.of(context).colorScheme.onSurface
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (details.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      details.join('\n'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _normalizeStatus(String raw) {
    final value = raw.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');
    return switch (value) {
      'order_placed' || 'order_received' || 'ordered' => 'confirmed',
      'payment_pending' => 'pending_payment',
      'outfordelivery' => 'out_for_delivery',
      _ => value,
    };
  }
}
