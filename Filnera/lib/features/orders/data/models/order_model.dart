import 'order_item_model.dart';

class OrderModel {
  const OrderModel({
    required this.id,
    required this.userId,
    required this.status,
    required this.createdAt,
    required this.total,
    required this.items,
    required this.shippingAddress,
    required this.trackingCode,
    this.orderNumber = '',
    this.estimatedDelivery,
    this.paymentMethod = 'cod',
    this.paymentStatus = 'pending',
    this.statusHistory = const <Map<String, dynamic>>[],
    this.notifications = const <Map<String, dynamic>>[],
  });

  final String id;
  final String userId;
  final String status;
  final DateTime createdAt;
  final double total;
  final List<OrderItemModel> items;
  final String shippingAddress;
  final String trackingCode;
  final String orderNumber;
  final DateTime? estimatedDelivery;
  final String paymentMethod;
  final String paymentStatus;
  final List<Map<String, dynamic>> statusHistory;
  final List<Map<String, dynamic>> notifications;

  List<Map<String, dynamic>> get latestCustomerNotifications {
    final latestByChannel = <String, Map<String, dynamic>>{};
    for (final notification in notifications) {
      final channel = notification['channel']?.toString();
      if (channel != null && (channel == 'email' || channel == 'sms')) {
        latestByChannel[channel] = notification;
      }
    }
    return latestByChannel.values.toList(growable: false);
  }

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    final address = json['shippingAddress'] ?? json['shipping_address'];
    final rawStatusHistory = json['statusHistory'] ?? json['status_history'];
    final addressText = address is Map
        ? [
                address['house'],
                address['city'],
                address['state'],
                address['pincode'],
              ]
              .where((part) => part != null && part.toString().isNotEmpty)
              .join(', ')
        : address?.toString();
    return OrderModel(
      id: json['id']?.toString() ?? json['_id']?.toString() ?? '',
      userId: json['userId']?.toString() ?? json['user_id']?.toString() ?? '',
      status: json['status']?.toString() ?? 'processing',
      createdAt:
          DateTime.tryParse(
            (json['createdAt'] ?? json['created_at'])?.toString() ?? '',
          ) ??
          DateTime.now(),
      total: (json['total'] is num) ? (json['total'] as num).toDouble() : 0.0,
      items: (json['items'] as List? ?? const <dynamic>[])
          .map(
            (item) => OrderItemModel.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList(),
      shippingAddress: addressText ?? json['address']?.toString() ?? '',
      trackingCode:
          json['trackingCode']?.toString() ??
          json['tracking_code']?.toString() ??
          '',
      orderNumber:
          json['orderNumber']?.toString() ??
          json['order_number']?.toString() ??
          '',
      estimatedDelivery: DateTime.tryParse(
        (json['estimatedDelivery'] ?? json['estimated_delivery'])?.toString() ??
            '',
      ),
      paymentMethod:
          json['paymentMethod']?.toString() ??
          json['payment_method']?.toString() ??
          'cod',
      paymentStatus:
          json['paymentStatus']?.toString() ??
          json['payment_status']?.toString() ??
          'pending',
      statusHistory: rawStatusHistory is List
          ? rawStatusHistory
                .whereType<Map>()
                .map((event) => Map<String, dynamic>.from(event))
                .toList()
          : const <Map<String, dynamic>>[],
      notifications: (json['notifications'] as List? ?? const <dynamic>[])
          .whereType<Map>()
          .map((event) => Map<String, dynamic>.from(event))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'userId': userId,
    'status': status,
    'createdAt': createdAt.toIso8601String(),
    'total': total,
    'items': items.map((item) => item.toJson()).toList(),
    'shippingAddress': shippingAddress,
    'trackingCode': trackingCode,
    'orderNumber': orderNumber,
    'estimatedDelivery': estimatedDelivery?.toIso8601String(),
    'paymentMethod': paymentMethod,
    'paymentStatus': paymentStatus,
    'statusHistory': statusHistory,
    'notifications': notifications,
  };
}
