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

/// Deliveroo preparation stage (rider timing). Backend enum
/// values sent to POST /orders/:id/prep-stage as {stage: apiValue}.
/// Verified DirectoBack enum: in_kitchen | ready_for_collection_soon |
/// ready_for_collection | collected (ready/collected via ready/handoff).
enum PrepStage { enPreparation, emballage, preteRecuperation, recuperee }

extension PrepStageX on PrepStage {
  String get label => switch (this) {
        PrepStage.enPreparation => 'En cuisine',
        PrepStage.emballage => 'Bientôt prête',
        PrepStage.preteRecuperation => 'Prête à récupérer',
        PrepStage.recuperee => 'Récupérée',
      };

  String get apiValue => switch (this) {
        PrepStage.enPreparation => 'in_kitchen',
        PrepStage.emballage => 'ready_for_collection_soon',
        PrepStage.preteRecuperation => 'ready_for_collection',
        PrepStage.recuperee => 'collected',
      };
}

PrepStage? prepStageFromApi(String? raw) {
  switch ((raw ?? '').trim().toLowerCase()) {
    case 'in_kitchen':
    case 'en_preparation':
    case 'preparing':
      return PrepStage.enPreparation;
    case 'ready_for_collection_soon':
    case 'packaging':
    case 'emballage':
    case 'packing':
      return PrepStage.emballage;
    case 'ready_for_collection':
      return PrepStage.preteRecuperation;
    case 'collected':
      return PrepStage.recuperee;
    default:
      return null;
  }
}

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
    this.uberCourierStatus,
    this.currency = 'EUR',
    this.promisedAt,
    this.prepMinutes = 15,
    this.note,
    this.customerPhone,
    this.deliveryPin,
    this.customerOrderCount,
    this.brandName = '',
    this.brandId,
    this.storeId,
    this.locationId,
    this.readyAt,
    this.scheduledFor,
    this.prepStage,
    this.discountCents = 0,
    this.cutleryCount,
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

  /// Uber courier lifecycle (PR #2), separate from kitchen
  /// progress: never infer delivery/kitchen state from it.
  final String? uberCourierStatus;

  String? get courierStatusLabel {
    final raw = uberCourierStatus?.trim();
    if (raw == null || raw.isEmpty) return null;
    return switch (raw.toLowerCase()) {
      'assigned' || 'courier_assigned' => 'Livreur assigné',
      'en_route' || 'arriving' || 'nearby' => 'Livreur en route',
      'arrived' => 'Livreur arrivé',
      'picked_up' || 'collected' => 'Récupérée par le livreur',
      'delivered' => 'Livrée',
      'scheduled' || 'pending' || 'searching' => 'Recherche d\'un livreur',
      _ => 'Livreur en cours d\'assignation',
    };
  }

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

  /// Backend brand id (multi-brand kitchens). Null when the
  /// backend only stamps a flat [brandName] or single-brand.
  final String? brandId;

  /// Backend store id: one brand x provider storefront
  /// (e.g. Panuozzo on Uber). Null when unknown.
  final String? storeId;

  /// Backend location (physical kitchen) id. Null when unknown.
  final String? locationId;

  /// Short brand label for chips: "Tacos & Co — Lyon 7e" -> "Tacos & Co".
  String get brandLabel {
    final name = brandName.trim();
    if (name.isEmpty) return '';
    return name.split('—').first.trim();
  }

  /// True when this order belongs to brand [id] (by id when both
  /// sides know it, else by exact name for legacy flat payloads).
  bool matchesBrand(String? id, {String? name}) {
    if (id == null) return true;
    if (brandId != null) return brandId == id;
    if (name != null && brandName.isNotEmpty) return brandName == name;
    return false;
  }

  /// When the order was marked ready (courier-late detection).
  final DateTime? readyAt;

  /// Deliveroo prep stage, when set/known.
  final PrepStage? prepStage;

  /// For scheduled orders: when preparation should start / the
  /// customer expects it. Null = ASAP order.
  final DateTime? scheduledFor;
  final int discountCents;
  final int? cutleryCount;

  bool get isScheduled => scheduledFor != null;

  /// Minutes until the scheduled fire time (negative = due).
  int? get scheduledInMinutes =>
      scheduledFor?.difference(DateTime.now()).inMinutes;

  /// True while a scheduled order should stay quiet: ring only
  /// from 15 minutes before its fire time.
  bool get scheduledQuiet =>
      isScheduled &&
      scheduledFor!.isAfter(DateTime.now().add(Duration(minutes: 15)));

  bool get alertDue => !status.isDone && !scheduledQuiet && !isStale;

  /// Abandoned/sandbox leftovers: still open after 6h. Hidden
  /// from En cours so retard 600+ min never pollutes service.
  bool get isStale =>
      !status.isDone &&
      DateTime.now().difference(receivedAt) > Duration(hours: 6);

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

  List<String> get allergyWarnings => [
        for (final item in items)
          for (final modifier in item.modifiers)
            if (modifier.isWarning) modifier.name,
      ];
  bool get hasAllergy => allergyWarnings.isNotEmpty;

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
    PrepStage? prepStage,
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
      uberCourierStatus: uberCourierStatus,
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
      brandId: brandId,
      storeId: storeId,
      locationId: locationId,
      readyAt: readyAt ?? this.readyAt,
      scheduledFor: scheduledFor,
      prepStage: prepStage ?? this.prepStage,
      discountCents: discountCents,
      cutleryCount: cutleryCount,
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
    this.brandId,
    this.imageUrl,
    this.providerPrices = const {},
    this.providerAvailability = const {},
  });

  final String id;
  final String name;
  final int priceCents;

  /// False = épuisé / 86'd: hidden or unorderable on the platforms.
  final bool available;

  final String category;

  /// Brand whose catalog this dish belongs to. Null = shared/legacy.
  final String? brandId;
  final String? imageUrl;

  /// Keys present = listed there; missing = no listing.
  final Map<Provider, int> providerPrices;
  final Map<Provider, String> providerAvailability;

  List<Provider> get providers => providerPrices.keys.toList();

  MenuItem copyWith({bool? available}) {
    return MenuItem(
      id: id,
      name: name,
      priceCents: priceCents,
      available: available ?? this.available,
      category: category,
      brandId: brandId,
      imageUrl: imageUrl,
      providerPrices: providerPrices,
      providerAvailability: providerAvailability,
    );
  }
}

/// One provider storefront of a [Brand]: brand x provider, with
/// its own backend store id and open/pause state. Pausing a store
/// must never pause the brand's other platform, nor other brands
/// on the same platform.
class BrandStore {
  const BrandStore({
    required this.storeId,
    required this.provider,
    this.open = true,
    this.externalId,
    this.offline = false,
  });

  /// Backend store id (DirectoBack stores doc), used in
  /// POST /stores/:storeId/status.
  final String storeId;
  final Provider provider;
  final bool open;

  /// Provider-side id (Uber store id / Deliveroo site|brand), when known.
  final String? externalId;

  /// Platform reports the store offline (not a deliberate pause):
  /// orders silently stop — tablet must alert + offer reopen.
  final bool offline;

  BrandStore copyWith({bool? open, bool? offline}) => BrandStore(
        storeId: storeId,
        provider: provider,
        open: open ?? this.open,
        externalId: externalId,
        offline: offline ?? this.offline,
      );
}

/// One physical kitchen / location. A tenant (owner account) can
/// run several locations; each hosts one or more brands.
class KitchenLocation {
  const KitchenLocation({required this.id, required this.name, this.address});

  final String id;
  final String name;
  final String? address;
}

/// One brand (virtual restaurant) operated from the kitchen.
/// Multi-brand is the RusHour model: several storefronts, one tablet.
class Brand {
  const Brand({
    required this.id,
    required this.name,
    this.open = true,
    this.tone = 1,
    this.locationId,
    this.locationName,
    this.stores = const [],
  });

  final String id;
  final String name;

  /// False = suspended ("En pause"): no new orders for this brand.
  final bool open;

  /// Alert tone: 0 Grave / 1 Classique / 2 Aigu (per-brand sound).
  final int tone;

  final String? locationId;
  final String? locationName;

  /// Provider storefronts of this brand (Uber store, Deliveroo site).
  final List<BrandStore> stores;

  /// "Tacos & Co — Lyon 7e" -> "Tacos & Co" for chips/rows.
  String get shortName => name.split('—').first.trim();

  BrandStore? storeFor(Provider provider) {
    for (final store in stores) {
      if (store.provider == provider) return store;
    }
    return null;
  }

  Brand copyWith({
    String? name,
    bool? open,
    int? tone,
    List<BrandStore>? stores,
  }) =>
      Brand(
        id: id,
        name: name ?? this.name,
        open: open ?? this.open,
        tone: tone ?? this.tone,
        locationId: locationId,
        locationName: locationName,
        stores: stores ?? this.stores,
      );
}

/// Derive a brand list from orders (live fallback when GET /brands
/// is unavailable): one brand per distinct brandId/brandName seen,
/// with the stores observed on its orders. Open state unknown ->
/// open; pause calls still target the real brand/store ids.
List<Brand> deriveBrandsFromOrders(List<KitchenOrder> orders) {
  final byKey = <String, Brand>{};
  for (final order in orders) {
    final id = order.brandId ??
        (order.brandName.trim().isEmpty ? null : order.brandName.trim());
    if (id == null) continue;
    final existing = byKey[id];
    final stores = <BrandStore>[...?existing?.stores];
    final storeId = order.storeId;
    if (storeId != null && stores.every((s) => s.storeId != storeId)) {
      stores.add(BrandStore(storeId: storeId, provider: order.provider));
    }
    byKey[id] = Brand(
      id: id,
      name: order.brandName.trim().isEmpty ? id : order.brandName.trim(),
      open: existing?.open ?? true,
      tone: existing?.tone ?? 1,
      locationId: order.locationId ?? existing?.locationId,
      stores: stores,
    );
  }
  final brands = byKey.values.toList()
    ..sort((a, b) => a.name.compareTo(b.name));
  return brands;
}

/// Demo location: one kitchen, four brands (structure supports many).
List<KitchenLocation> demoLocations = <KitchenLocation>[
  const KitchenLocation(
    id: 'loc-lyon-7e',
    name: 'Lyon 7e — cuisine centrale',
    address: 'Lyon 7e',
  ),
];

BrandStore _demoStore(String brandId, Provider provider) => BrandStore(
      storeId: 'demo-$brandId-${provider.apiValue}',
      provider: provider,
      externalId: 'demo-ext-$brandId-${provider.apiValue}',
    );

/// Generic demo brands (not a real operator's storefronts), each
/// with an Uber + Deliveroo store and its own alert tone.
final List<Brand> demoBrands = <Brand>[
  for (final (id, name, tone) in [
    ('tacos-co', 'Tacos & Co — Lyon 7e', 1),
    ('pizza-napoli', 'Pizza Napoli — Lyon 7e', 2),
    ('thai-street', 'Thai Street — Lyon 7e', 0),
    ('burger-house', 'Burger House — Lyon 7e', 1),
  ])
    Brand(
      id: id,
      name: name,
      tone: tone,
      locationId: demoLocations.first.id,
      locationName: demoLocations.first.name,
      stores: [
        _demoStore(id, Provider.uberEats),
        _demoStore(id, Provider.deliveroo),
      ],
    ),
];
