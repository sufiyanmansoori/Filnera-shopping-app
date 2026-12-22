class TrackingEvent {
  static const _completedStatuses = {
    'confirmed',
    'order_placed',
    'processing',
    'packed',
    'shipped',
    'out_for_delivery',
    'delivered',
    'cancelled',
  };

  const TrackingEvent({
    required this.status,
    this.message = '',
    this.location = '',
    this.timestamp,
  });

  final String status;
  final String message;
  final String location;
  final DateTime? timestamp;

  bool get isCompleted {
    final normalizedStatus = status
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[\s-]+'), '_');
    return _completedStatuses.contains(normalizedStatus);
  }

  factory TrackingEvent.fromJson(Map<String, dynamic> json) {
    final rawTimestamp =
        json['timestamp'] ?? json['at'] ?? json['created_at'] ?? json['createdAt'];
    return TrackingEvent(
      status: json['status']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
      timestamp: DateTime.tryParse(rawTimestamp?.toString() ?? ''),
    );
  }

  Map<String, dynamic> toJson() => {
    'status': status,
    'message': message,
    'location': location,
    if (timestamp != null) 'timestamp': timestamp!.toIso8601String(),
  };
}
