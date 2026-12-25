class OrderItemModel {
  final String id;
  final String orderId;
  final String? productId;
  final String? supplierId;
  final String productName;
  final double unitPriceUsd;
  final int quantity;
  final double lineTotalUsd;

  const OrderItemModel({
    required this.id,
    required this.orderId,
    this.productId,
    this.supplierId,
    required this.productName,
    required this.unitPriceUsd,
    required this.quantity,
    required this.lineTotalUsd,
  });

  factory OrderItemModel.fromJson(Map<String, dynamic> json) {
    return OrderItemModel(
      id: json['id'] as String,
      orderId: json['order_id'] as String,
      productId: json['product_id'] as String?,
      supplierId: json['supplier_id'] as String?,
      productName: (json['product_name'] as String? ?? 'Product').trim(),
      unitPriceUsd: (json['unit_price_usd'] as num?)?.toDouble() ?? 0.0,
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      lineTotalUsd: (json['line_total_usd'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class OrderModel {
  final String id;
  final String orderNumber;
  final String buyerId;
  final double totalUsd;
  final String deliveryName;
  final String deliveryPhone;
  final String deliveryAddress;
  final String deliveryCity;
  final String? notes;
  final String orderStatus;
  final String paymentStatus;
  final String paymentMethod;
  final DateTime? createdAt;
  final List<OrderItemModel> items;

  const OrderModel({
    required this.id,
    required this.orderNumber,
    required this.buyerId,
    required this.totalUsd,
    required this.deliveryName,
    required this.deliveryPhone,
    required this.deliveryAddress,
    required this.deliveryCity,
    this.notes,
    required this.orderStatus,
    required this.paymentStatus,
    required this.paymentMethod,
    this.createdAt,
    this.items = const [],
  });

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['order_items'] as List<dynamic>?) ?? const [];
    return OrderModel(
      id: json['id'] as String,
      orderNumber: (json['order_number'] as String? ?? '').trim(),
      buyerId: json['buyer_id'] as String,
      totalUsd: (json['total_usd'] as num?)?.toDouble() ?? 0.0,
      deliveryName: (json['delivery_name'] as String? ?? '').trim(),
      deliveryPhone: (json['delivery_phone'] as String? ?? '').trim(),
      deliveryAddress: (json['delivery_address'] as String? ?? '').trim(),
      deliveryCity: (json['delivery_city'] as String? ?? '').trim(),
      notes: json['notes'] as String?,
      orderStatus: (json['order_status'] as String? ?? 'pending').trim(),
      paymentStatus: (json['payment_status'] as String? ?? 'unpaid').trim(),
      paymentMethod:
          (json['payment_method'] as String? ?? 'pending_gateway').trim(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(OrderItemModel.fromJson)
          .toList(),
    );
  }
}
