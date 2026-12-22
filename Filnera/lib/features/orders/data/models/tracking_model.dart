import 'tracking_event_model.dart';

class TrackingModel {
  const TrackingModel({
    required this.orderId,
    required this.status,
    required this.location,
    required this.updatedAt,
    required this.timeline,
    this.events = const <TrackingEvent>[],
  });

  final String orderId;
  final String status;
  final String location;
  final DateTime updatedAt;
  final List<String> timeline;
  final List<TrackingEvent> events;

  factory TrackingModel.fromJson(Map<String, dynamic> json) {
    final rawEvents = json['events'] ?? json['statusHistory'];
    return TrackingModel(
      orderId: json['orderId']?.toString() ?? '',
      status: json['status']?.toString() ?? 'in_transit',
      location: json['location']?.toString() ?? 'Pickup Center',
      updatedAt:
          DateTime.tryParse(json['updatedAt']?.toString() ?? '') ??
          DateTime.now(),
      timeline: (json['timeline'] as List? ?? const <dynamic>[])
          .map((item) => item.toString())
          .toList(),
      events: rawEvents is List
          ? rawEvents
                .whereType<Map>()
                .map(
                  (item) => TrackingEvent.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList()
          : const <TrackingEvent>[],
    );
  }

  Map<String, dynamic> toJson() => {
    'orderId': orderId,
    'status': status,
    'location': location,
    'updatedAt': updatedAt.toIso8601String(),
    'timeline': timeline,
    'events': events.map((event) => event.toJson()).toList(),
  };
}
