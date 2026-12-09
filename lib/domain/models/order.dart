import 'package:equatable/equatable.dart';

/// Order type shown to the restaurant.
enum OrderType { livraison, emporter }

/// Canonical order status used by the UI.
enum OrderStatus { nouvelle, preparation, prete, terminee, rejetee }

/// How the order came in.
enum OrderSource { directo, uberEats, deliveroo }

class OrderItemModifier extends Equatable {
  const OrderItemModifier({required this.name, required this.qty, required this.price});

  final String name;
  final int qty;
  final double price;

  factory OrderItemModifier.fromJson(Map<String, dynamic> json) {
    return OrderItemModifier(
      name: json['name'] as String,
      qty: json['qty'] as int? ?? 1,
      price: (json['price'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {'name': name, 'qty': qty, 'price': price};
  }

  @override
  List<Object?> get props => [name, qty, price];
}

class OrderItem extends Equatable {
  const OrderItem({
    required this.name,
    required this.qty,
    required this.price,
    this.modifiers = const [],
    this.notes,
  });

  final String name;
  final int qty;
  final double price;
  final List<OrderItemModifier> modifiers;
  final String? notes;

  double get total => price * qty + modifiers.fold(0.0, (s, m) => s + m.price * m.qty);

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
      name: json['name'] as String,
      qty: json['qty'] as int? ?? 1,
      price: (json['price'] as num?)?.toDouble() ?? 0,
      modifiers: (json['modifiers'] as List?)
              ?.map((e) => OrderItemModifier.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      notes: json['notes'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'qty': qty,
      'price': price,
      'modifiers': modifiers.map((e) => e.toJson()).toList(),
      'notes': notes,
    };
  }

  @override
  List<Object?> get props => [name, qty, price, modifiers, notes];
}

class CourierInfo extends Equatable {
  const CourierInfo({this.name, this.phone, this.etaMinutes});

  final String? name;
  final String? phone;
  final int? etaMinutes;

  factory CourierInfo.fromJson(Map<String, dynamic> json) {
    return CourierInfo(
      name: json['name'] as String?,
      phone: json['phone'] as String?,
      etaMinutes: json['eta_minutes'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return {'name': name, 'phone': phone, 'eta_minutes': etaMinutes};
  }

  @override
  List<Object?> get props => [name, phone, etaMinutes];
}

class Order extends Equatable {
  const Order({
    required this.id,
    required this.restaurantId,
    required this.brandId,
    required this.brandName,
    required this.channelId,
    required this.channelName,
    required this.source,
    required this.status,
    required this.type,
    required this.items,
    required this.total,
    required this.totalCents,
    required this.customerName,
    required this.createdAt,
    this.acceptDeadline,
    this.prepTimeMinutes,
    this.rejectedReason,
    this.notes,
    this.courier,
    this.address = '',
    this.late = false,
    this.autoAccepted = false,
    this.paid = true,
    this.printed = false,
  });

  final String id;
  final String restaurantId;
  final String brandId;
  final String brandName;
  final String channelId;
  final String channelName;
  final OrderSource source;
  final OrderStatus status;
  final OrderType type;
  final List<OrderItem> items;
  final double total;
  final int totalCents;
  final String customerName;
  final DateTime createdAt;
  final DateTime? acceptDeadline;
  final int? prepTimeMinutes;
  final String? rejectedReason;
  final String? notes;
  final CourierInfo? courier;
  final String address;
  final bool late;
  final bool autoAccepted;
  final bool paid;
  final bool printed;

  Order copyWith({
    OrderStatus? status,
    int? prepTimeMinutes,
    String? rejectedReason,
    bool? late,
    bool? autoAccepted,
    bool? printed,
    CourierInfo? courier,
    DateTime? acceptDeadline,
  }) {
    return Order(
      id: id,
      restaurantId: restaurantId,
      brandId: brandId,
      brandName: brandName,
      channelId: channelId,
      channelName: channelName,
      source: source,
      status: status ?? this.status,
      type: type,
      items: items,
      total: total,
      totalCents: totalCents,
      customerName: customerName,
      createdAt: createdAt,
      acceptDeadline: acceptDeadline ?? this.acceptDeadline,
      prepTimeMinutes: prepTimeMinutes ?? this.prepTimeMinutes,
      rejectedReason: rejectedReason ?? this.rejectedReason,
      notes: notes,
      courier: courier ?? this.courier,
      address: address,
      late: late ?? this.late,
      autoAccepted: autoAccepted ?? this.autoAccepted,
      paid: paid,
      printed: printed ?? this.printed,
    );
  }

  factory Order.fromJson(Map<String, dynamic> json) {
    return Order(
      id: json['id'] as String,
      restaurantId: json['restaurant_id'] as String,
      brandId: json['brand_id'] as String,
      brandName: json['brand_name'] as String,
      channelId: json['channel_id'] as String,
      channelName: json['channel_name'] as String,
      source: OrderSource.values.firstWhere(
        (e) => e.name == json['source'],
        orElse: () => OrderSource.directo,
      ),
      status: OrderStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => OrderStatus.nouvelle,
      ),
      type: OrderType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => OrderType.livraison,
      ),
      items: (json['items'] as List)
          .map((e) => OrderItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      total: (json['total'] as num).toDouble(),
      totalCents: json['total_cents'] as int? ?? ((json['total'] as num) * 100).round(),
      customerName: json['customer_name'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      acceptDeadline: json['accept_deadline'] == null
          ? null
          : DateTime.parse(json['accept_deadline'] as String),
      prepTimeMinutes: json['prep_time_minutes'] as int?,
      rejectedReason: json['reject_reason'] as String?,
      notes: json['notes'] as String?,
      courier: json['courier'] == null
          ? null
          : CourierInfo.fromJson(json['courier'] as Map<String, dynamic>),
      address: json['address'] as String? ?? '',
      late: json['late'] as bool? ?? false,
      autoAccepted: json['auto_accepted'] as bool? ?? false,
      paid: json['paid'] as bool? ?? true,
      printed: json['printed'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'restaurant_id': restaurantId,
      'brand_id': brandId,
      'brand_name': brandName,
      'channel_id': channelId,
      'channel_name': channelName,
      'source': source.name,
      'status': status.name,
      'type': type.name,
      'items': items.map((e) => e.toJson()).toList(),
      'total': total,
      'total_cents': totalCents,
      'customer_name': customerName,
      'created_at': createdAt.toIso8601String(),
      'accept_deadline': acceptDeadline?.toIso8601String(),
      'prep_time_minutes': prepTimeMinutes,
      'reject_reason': rejectedReason,
      'notes': notes,
      'courier': courier?.toJson(),
      'address': address,
      'late': late,
      'auto_accepted': autoAccepted,
      'paid': paid,
      'printed': printed,
    };
  }

  @override
  List<Object?> get props => [
        id,
        restaurantId,
        brandId,
        brandName,
        channelId,
        channelName,
        source,
        status,
        type,
        items,
        total,
        totalCents,
        customerName,
        createdAt,
        acceptDeadline,
        prepTimeMinutes,
        rejectedReason,
        notes,
        courier,
        address,
        late,
        autoAccepted,
        paid,
        printed,
      ];
}
