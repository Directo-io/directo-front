/// Domain model for the Directo kitchen tablet.
///
/// Pure Dart on purpose: no Flutter, no I/O. Everything the UI renders
/// and everything the data layer produces is expressed with these types.
/// All money is integer cents; all user-facing labels are French.
library;

/// Delivery platform an order came from.
enum Provider { uberEats, deliveroo }

extension ProviderX on Provider {
  /// French UI label: "Uber Eats" / "Deliveroo".
  String get label => switch (this) {
        Provider.uberEats => 'Uber Eats',
        Provider.deliveroo => 'Deliveroo',
      };

  /// Value used in Directo API paths/payloads: "uber" / "deliveroo".
  String get apiValue => switch (this) {
        Provider.uberEats => 'uber',
        Provider.deliveroo => 'deliveroo',
      };
}

/// Maps a raw backend provider string to a [Provider].
///
/// Anything mentioning Deliveroo is Deliveroo; everything else
/// ("uber", "uber_eats", "ubereats", unknown values) is Uber Eats,
/// which is the safer default for badge rendering.
Provider providerFromApi(String raw) => raw.toLowerCase().contains('deliveroo')
    ? Provider.deliveroo
    : Provider.uberEats;

/// Lifecycle of an order on the kitchen tablet.
enum OrderStatus { nouvelle, preparation, prete, terminee, refusee }

extension OrderStatusX on OrderStatus {
  /// French UI label.
  String get label => switch (this) {
        OrderStatus.nouvelle => 'Nouvelle',
        OrderStatus.preparation => 'En préparation',
        OrderStatus.prete => 'Prête',
        OrderStatus.terminee => 'Terminée',
        OrderStatus.refusee => 'Refusée',
      };

  /// True once the order needs no more kitchen attention.
  bool get isDone =>
      this == OrderStatus.terminee || this == OrderStatus.refusee;
}

/// Maps a raw backend status string to an [OrderStatus].
///
/// Case-insensitive; unknown values fall back to
/// [OrderStatus.nouvelle] so an unrecognised order still rings
/// instead of silently disappearing.
OrderStatus orderStatusFromApi(String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'received':
    case 'confirmed':
    case 'new':
    case 'pending':
      return OrderStatus.nouvelle;
    case 'accepted':
    case 'preparing':
    case 'in_preparation':
      return OrderStatus.preparation;
    case 'ready':
      return OrderStatus.prete;
    case 'picked_up':
    case 'delivered':
    case 'completed':
      return OrderStatus.terminee;
    case 'rejected':
    case 'denied':
    case 'cancelled':
    case 'canceled':
      return OrderStatus.refusee;
    default:
      return OrderStatus.nouvelle;
  }
}

/// Filter tabs above the order list (RusHour-style: three tabs).
enum OrderFilter { enCours, terminees, annulees }

extension OrderFilterX on OrderFilter {
  /// French tab label.
  String get label => switch (this) {
        OrderFilter.enCours => 'En cours',
        OrderFilter.terminees => 'Terminées',
        OrderFilter.annulees => 'Annulées',
      };

  /// Whether [order] belongs under this tab.
  bool matches(KitchenOrder order) => switch (this) {
        OrderFilter.enCours => !order.status.isDone,
        OrderFilter.terminees => order.status == OrderStatus.terminee,
        OrderFilter.annulees => order.status == OrderStatus.refusee,
      };
}

/// One option/extra on an [OrderItem], e.g. "Sauce fromagère" or
/// "ALLERGIE ARACHIDE".
class OrderModifier {
  const OrderModifier({
    required this.name,
    this.priceCents = 0,
    this.quantity = 1,
  });

  final String name;

  /// Extra charge for one unit of this modifier, in cents.
  final int priceCents;

  final int quantity;

  /// Short alias used by some widgets.
  int get qty => quantity;

  /// Allergy warnings must be impossible to miss in the kitchen.
  bool get isWarning => name.toUpperCase().contains('ALLERGIE');

  int get totalCents => priceCents * quantity;
}

/// One line of an order: a dish, how many, at what unit price.
class OrderItem {
  const OrderItem({
    required this.name,
    required this.quantity,
    required this.unitPriceCents,
    this.modifiers = const [],
    this.instructions,
  });

  final String name;
  final int quantity;

  /// Price of one unit (without modifiers), in cents.
  final int unitPriceCents;

  final List<OrderModifier> modifiers;

  /// Free-text per-item instructions from the customer, if any.
  final String? instructions;

  /// Short aliases used by some widgets.
  int get qty => quantity;
  int get priceCents => unitPriceCents;

  bool get hasWarnings => modifiers.any((m) => m.isWarning);

  /// Line total including modifiers, in cents.
  int get lineTotalCents {
    final modifiersCents =
        modifiers.fold<int>(0, (sum, m) => sum + m.totalCents);
    return quantity * unitPriceCents + modifiersCents;
  }
}

/// Sentinel distinguishing "leave unchanged" from "set to null"
/// in [KitchenOrder.copyWith].
const Object _unset = Object();

/// A single delivery order as the kitchen sees it.
class KitchenOrder {
  const KitchenOrder({
    required this.id,
    required this.displayNumber,
    required this.provider,
    required this.status,
    required this.customerName,
    required this.items,
    required this.totalCents,
    required this.receivedAt,
    this.courierName,
    this.courierEtaMinutes,
    this.currency = 'EUR',
    this.promisedAt,
    this.prepMinutes = 15,
    this.note,
    this.customerPhone,
    this.deliveryPin,
    this.customerOrderCount,
    this.brandName = '',
    this.readyAt,
    this.scheduledFor,
  });

  /// Backend id (or demo id). Stable identity for selection/dedup.
  final String id;

  /// Human number shown big on the card, e.g. "#1043".
  final String displayNumber;

  final Provider provider;
  final OrderStatus status;
  final String customerName;

  /// Assigned courier, once the platform names one.
  final String? courierName;

  /// Courier ETA in minutes, when the platform provides it.
  final int? courierEtaMinutes;

  final List<OrderItem> items;

  /// Order total in cents (as charged, fees included or not —
  /// whatever the backend reports).
  final int totalCents;

  final String currency;

  /// When the order landed on the tablet.
  final DateTime receivedAt;

  /// When we promised it would be ready (set on accept).
  final DateTime? promisedAt;

  /// Preparation time quoted on accept, in minutes.
  final int prepMinutes;

  /// Order-level customer note / special instructions, if any.
  final String? note;

  /// Customer phone as provided by the platform, when available.
  final String? customerPhone;

  /// Delivery PIN/code to hand over, when the platform provides one.
  final String? deliveryPin;

  /// How many orders this customer placed before, when known
  /// (0 = first order). Null = unknown.
  final int? customerOrderCount;

  /// Brand / virtual restaurant the order came through
  /// (multi-brand kitchens), empty when single-brand/unknown.
  final String brandName;

  /// When the order was marked ready (courier-late detection).
  final DateTime? readyAt;

  /// For scheduled orders: when preparation should start / the
  /// customer expects it. Null = ASAP order.
  final DateTime? scheduledFor;

  bool get isScheduled => scheduledFor != null;

  /// Ready >10 min without pickup = courier late.
  bool get courierLate =>
      status == OrderStatus.prete &&
      readyAt != null &&
      DateTime.now().difference(readyAt!).inMinutes >= 10;

  int get readyWaitMinutes =>
      readyAt == null ? 0 : DateTime.now().difference(readyAt!).inMinutes;

  /// Alias used by some widgets.
  String? get notes => note;

  /// Total number of articles (sum of quantities).
  int get itemCount => items.fold<int>(0, (sum, item) => sum + item.quantity);

  /// True when staff must read carefully before cooking: a customer
  /// note, or an allergy modifier anywhere on the order.
  bool get hasWarnings =>
      (note != null && note!.trim().isNotEmpty) ||
      items.any((item) => item.hasWarnings);

  /// Time since the order was received.
  Duration get elapsed => DateTime.now().difference(receivedAt);

  KitchenOrder copyWith({
    OrderStatus? status,
    Object? courierName = _unset,
    Object? courierEtaMinutes = _unset,
    Object? promisedAt = _unset,
    int? prepMinutes,
    Object? note = _unset,
    DateTime? readyAt,
  }) {
    return KitchenOrder(
      id: id,
      displayNumber: displayNumber,
      provider: provider,
      status: status ?? this.status,
      customerName: customerName,
      courierName: identical(courierName, _unset)
          ? this.courierName
          : courierName as String?,
      courierEtaMinutes: identical(courierEtaMinutes, _unset)
          ? this.courierEtaMinutes
          : courierEtaMinutes as int?,
      items: items,
      totalCents: totalCents,
      currency: currency,
      receivedAt: receivedAt,
      promisedAt: identical(promisedAt, _unset)
          ? this.promisedAt
          : promisedAt as DateTime?,
      prepMinutes: prepMinutes ?? this.prepMinutes,
      note: identical(note, _unset) ? this.note : note as String?,
      customerPhone: customerPhone,
      deliveryPin: deliveryPin,
      customerOrderCount: customerOrderCount,
      brandName: brandName,
      readyAt: readyAt ?? this.readyAt,
      scheduledFor: scheduledFor,
    );
  }
}

/// One dish on the restaurant menu (availability / "86" screen).
class MenuItem {
  const MenuItem({
    required this.id,
    required this.name,
    required this.priceCents,
    required this.available,
    this.category = '',
  });

  final String id;
  final String name;
  final int priceCents;

  /// False = épuisé / 86'd: hidden or unorderable on the platforms.
  final bool available;

  final String category;

  MenuItem copyWith({bool? available}) {
    return MenuItem(
      id: id,
      name: name,
      priceCents: priceCents,
      available: available ?? this.available,
      category: category,
    );
  }
}

/// One brand (virtual restaurant) operated from the kitchen.
/// Multi-brand is the RusHour model: several storefronts, one tablet.
class Brand {
  const Brand({required this.id, required this.name, this.open = true});

  final String id;
  final String name;

  /// False = suspended ("En pause"): no new orders for this brand.
  final bool open;

  Brand copyWith({bool? open}) =>
      Brand(id: id, name: name, open: open ?? this.open);
}

/// Generic demo brands (not a real operator's storefronts).
const List<Brand> demoBrands = <Brand>[
  Brand(id: 'tacos-co', name: 'Tacos & Co — Lyon 7e'),
  Brand(id: 'pizza-napoli', name: 'Pizza Napoli — Lyon 7e'),
  Brand(id: 'thai-street', name: 'Thai Street — Lyon 7e'),
  Brand(id: 'burger-house', name: 'Burger House — Lyon 7e'),
];
