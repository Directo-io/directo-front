/// Realistic French fast-food demo data.
///
/// Pure Dart (domain types only) so it is unit-testable without
/// Flutter. Demo mode is the default: the tablet must look alive
/// the second it is unboxed, before any backend is configured.
library;

import 'dart:math';

import '../domain/order.dart';

/// One catalog entry: dish name, price in cents, menu category.
typedef DemoDish = ({String name, int priceCents, String category});

class DemoOrderGenerator {
  DemoOrderGenerator([Random? random]) : _random = random ?? Random();

  final Random _random;

  /// Next display number to hand out. Seed orders start at #1043
  /// and the counter keeps climbing for live arrivals, so numbers
  /// are always sequential within a session.
  int _nextNumber = 1043;

  /// The menu. Prices in cents.
  static const List<DemoDish> catalog = [
    (name: 'Tacos XL 3 viandes', priceCents: 1390, category: 'Tacos'),
    (name: 'Tacos M poulet', priceCents: 990, category: 'Tacos'),
    (name: 'Burger double cheese', priceCents: 1250, category: 'Burgers'),
    (name: 'Pizza 4 fromages', priceCents: 1300, category: 'Pizzas'),
    (name: 'Assiette kebab', priceCents: 1450, category: 'Kebabs'),
    (name: 'Sandwich kebab', priceCents: 890, category: 'Kebabs'),
    (name: 'Frites cheddar', priceCents: 590, category: 'Accompagnements'),
    (name: 'Salade César', priceCents: 1090, category: 'Salades'),
    (name: 'Tiramisu', priceCents: 550, category: 'Desserts'),
    (name: 'Coca-Cola 33 cl', priceCents: 250, category: 'Boissons'),
  ];

  /// Per-brand demo catalogs: Produits selector really switches
  /// menu. Shared drinks/desserts appended to every brand.
  static const List<DemoDish> _shared = [
    (name: 'Frites cheddar', priceCents: 590, category: 'Accompagnements'),
    (name: 'Tiramisu', priceCents: 550, category: 'Desserts'),
    (name: 'Coca-Cola 33 cl', priceCents: 250, category: 'Boissons'),
    (name: 'Eau minérale 50 cl', priceCents: 180, category: 'Boissons'),
  ];

  static const Map<String, List<DemoDish>> catalogsByBrand = {
    'tacos-co': [
      (name: 'Tacos XL 3 viandes', priceCents: 1390, category: 'Tacos'),
      (name: 'Tacos M poulet', priceCents: 990, category: 'Tacos'),
      (name: 'Tacos L kebab', priceCents: 1190, category: 'Tacos'),
      (name: 'Assiette kebab', priceCents: 1450, category: 'Kebabs'),
      (name: 'Sandwich kebab', priceCents: 890, category: 'Kebabs'),
      ..._shared,
    ],
    'pizza-napoli': [
      (name: 'Pizza Margherita', priceCents: 990, category: 'Pizzas'),
      (name: 'Pizza 4 fromages', priceCents: 1300, category: 'Pizzas'),
      (name: 'Pizza Diavola', priceCents: 1350, category: 'Pizzas'),
      (name: 'Pizza Regina', priceCents: 1250, category: 'Pizzas'),
      (name: 'Salade César', priceCents: 1090, category: 'Salades'),
      ..._shared,
    ],
    'thai-street': [
      (name: 'Pad Thaï poulet', priceCents: 1290, category: 'Woks'),
      (name: 'Curry rouge bœuf', priceCents: 1390, category: 'Currys'),
      (name: 'Bobun poulet', priceCents: 1190, category: 'Bobuns'),
      (name: 'Nems poulet x4', priceCents: 690, category: 'Entrées'),
      (name: 'Riz cantonais', priceCents: 990, category: 'Woks'),
      ..._shared,
    ],
    'burger-house': [
      (name: 'Burger double cheese', priceCents: 1250, category: 'Burgers'),
      (name: 'Smash burger', priceCents: 1090, category: 'Burgers'),
      (name: 'Chicken burger', priceCents: 1050, category: 'Burgers'),
      (name: 'Nuggets x9', priceCents: 790, category: 'Accompagnements'),
      (name: 'Salade César', priceCents: 1090, category: 'Salades'),
      ..._shared,
    ],
  };

  static List<DemoDish> catalogForBrand(String brandId) =>
      catalogsByBrand[brandId] ?? catalog;

  /// Everyday modifiers, some paid, most free.
  static const List<OrderModifier> modifierPool = [
    OrderModifier(name: 'Sauce fromagère', priceCents: 100),
    OrderModifier(name: 'Sauce algérienne'),
    OrderModifier(name: 'Sans oignon'),
    OrderModifier(name: 'Sans salade'),
    OrderModifier(name: 'Extra cheddar', priceCents: 150),
    OrderModifier(name: 'Viande bien cuite'),
    OrderModifier(name: 'Frites maison', priceCents: 200),
    OrderModifier(name: 'Piment doux'),
  ];

  /// Allergy modifiers — rendered as warnings everywhere.
  static const List<OrderModifier> warningModifiers = [
    OrderModifier(name: 'ALLERGIE ARACHIDE'),
    OrderModifier(name: 'ALLERGIE LACTOSE'),
    OrderModifier(name: 'ALLERGIE GLUTEN'),
  ];

  static const List<String> _customerNames = [
    'Karim B.',
    'Léa M.',
    'Sofia R.',
    'Hugo D.',
    'Inès L.',
    'Mehdi T.',
    'Chloé P.',
    'Yanis K.',
    'Emma G.',
    'Lucas F.',
    'Nour A.',
    'Jade V.',
  ];

  static const List<String> _courierNames = [
    'Amine',
    'Bilal',
    'Thomas',
    'Rayan',
    'Ibrahim',
    'Maxime',
  ];

  static const List<String> _notes = [
    'Sonner deux fois, interphone en panne',
    'Sans couverts, merci',
    'Laisser devant la porte',
    'Appeler en arrivant',
  ];

  /// The opening board: ~9 orders across statuses, including one
  /// allergy order still "nouvelle" so the warning UI is visible
  /// immediately. Display numbers run sequentially from #1043.
  List<KitchenOrder> seedOrders(DateTime now) {
    // (status, minutes ago, provider) — a believable Friday rush.
    const plan = <(OrderStatus, int, Provider)>[
      (OrderStatus.nouvelle, 1, Provider.uberEats), // allergy, see below
      (OrderStatus.nouvelle, 3, Provider.deliveroo),
      (OrderStatus.nouvelle, 5, Provider.uberEats),
      (OrderStatus.preparation, 8, Provider.deliveroo),
      (OrderStatus.preparation, 11, Provider.uberEats),
      (OrderStatus.preparation, 14, Provider.deliveroo),
      (OrderStatus.prete, 17, Provider.uberEats),
      (OrderStatus.prete, 21, Provider.deliveroo),
      (OrderStatus.terminee, 34, Provider.uberEats),
    ];

    final orders = <KitchenOrder>[];
    for (var i = 0; i < plan.length; i++) {
      final (status, minutesAgo, provider) = plan[i];
      final receivedAt = now.subtract(Duration(minutes: minutesAgo));
      final brand = demoBrands[i % demoBrands.length];
      final items = _randomItems(allergy: i == 0, brandId: brand.id);
      orders.add(KitchenOrder(
        id: 'demo-$_nextNumber',
        displayNumber: '#${_nextNumber++}',
        provider: provider,
        status: status,
        customerName: _pick(_customerNames),
        courierName:
            status == OrderStatus.nouvelle ? null : _pick(_courierNames),
        courierEtaMinutes: switch (status) {
          OrderStatus.prete => 2 + _random.nextInt(6),
          OrderStatus.preparation => 6 + _random.nextInt(10),
          _ => null,
        },
        items: items,
        totalCents: _totalOf(items),
        receivedAt: receivedAt,
        promisedAt: status == OrderStatus.nouvelle
            ? null
            : receivedAt.add(const Duration(minutes: 15)),
        prepMinutes: 15,
        note: i == 0
            ? 'ALLERGIE ARACHIDE — aucun contact, merci !'
            : (_random.nextInt(4) == 0 ? _pick(_notes) : null),
        customerPhone: '06 ${10 + _random.nextInt(89)} '
            '${10 + _random.nextInt(89)} ${10 + _random.nextInt(89)} '
            '${10 + _random.nextInt(89)}',
        deliveryPin: '${1000 + _random.nextInt(9000)}',
        customerOrderCount: _random.nextInt(12),
        brandName: brand.name,
        brandId: brand.id,
        storeId: brand.storeFor(provider)?.storeId,
        locationId: brand.locationId,
        readyAt: status == OrderStatus.prete
            ? now.subtract(Duration(minutes: i == 6 ? 13 : 4))
            : null,
        scheduledFor: i == 2 ? now.add(const Duration(minutes: 25)) : null,
        // Courier assigned from preparation onwards in demo so the
        // drawer header (courier + ETA) is visible right away.
      ));
    }
    return orders;
  }

  /// One fresh live arrival from an open provider channel.
  ///
  /// Throws [StateError] when [openProviders] is empty — callers
  /// are expected to check/skip silently when both channels are
  /// paused, this guard just makes the misuse loud in tests.
  KitchenOrder nextOrder({
    required List<Provider> openProviders,
    required DateTime now,
    required int prepMinutes,
    List<Brand>? openBrands,
  }) {
    if (openProviders.isEmpty) {
      throw StateError('nextOrder called with no open provider');
    }
    // Pick an open brand x provider store combo when brands are
    // known, so pausing a brand/store really stops its arrivals.
    final combos = <(Brand, Provider)>[
      for (final brand in openBrands ?? demoBrands)
        for (final provider in openProviders)
          if (brand.open &&
              (brand.storeFor(provider)?.open ?? true))
            (brand, provider),
    ];
    final (brand, provider) = combos.isEmpty
        ? (_pick(demoBrands), openProviders[_random.nextInt(openProviders.length)])
        : combos[_random.nextInt(combos.length)];
    final allergy = _random.nextInt(10) == 0;
    final items = _randomItems(allergy: allergy, brandId: brand.id);
    return KitchenOrder(
      id: 'demo-$_nextNumber',
      displayNumber: '#${_nextNumber++}',
      provider: provider,
      status: OrderStatus.nouvelle,
      customerName: _pick(_customerNames),
      items: items,
      totalCents: _totalOf(items),
      receivedAt: now,
      prepMinutes: prepMinutes,
      note: allergy
          ? 'ALLERGIE — voir le détail de la commande'
          : (_random.nextInt(5) == 0 ? _pick(_notes) : null),
      customerPhone: '06 ${10 + _random.nextInt(89)} '
          '${10 + _random.nextInt(89)} ${10 + _random.nextInt(89)} '
          '${10 + _random.nextInt(89)}',
      deliveryPin: '${1000 + _random.nextInt(9000)}',
      customerOrderCount: _random.nextInt(12),
      brandName: brand.name,
      brandId: brand.id,
      storeId: brand.storeFor(provider)?.storeId,
      locationId: brand.locationId,
    );
  }

  /// Demo menu mirroring [catalog]; one dish starts épuisé so the
  /// availability toggle state is visible right away.
  List<MenuItem> seedMenu() => seedMenuForBrand(demoBrands.first.id);

  /// Demo catalog of one brand; one dish starts épuisé so the
  /// availability toggle state is visible right away. Item ids are
  /// brand-prefixed: same dish name on two brands = two 86 states.
  List<MenuItem> seedMenuForBrand(String brandId) {
    return [
      for (final dish in catalogForBrand(brandId))
        MenuItem(
          id: '$brandId:${_slug(dish.name)}',
          name: dish.name,
          priceCents: dish.priceCents,
          available: dish.name != 'Salade César',
          category: dish.category,
          brandId: brandId,
        ),
    ];
  }

  Map<String, List<MenuItem>> seedMenusByBrand() => {
        for (final brand in demoBrands) brand.id: seedMenuForBrand(brand.id),
      };

  // ------------------------------------------------------------------

  List<OrderItem> _randomItems({bool allergy = false, String? brandId}) {
    final count = 1 + _random.nextInt(3); // 1..3 lines
    final dishes = [...(brandId == null ? catalog : catalogForBrand(brandId))]
      ..shuffle(_random);
    final items = <OrderItem>[];
    for (var i = 0; i < count; i++) {
      final dish = dishes[i];
      final modifiers = <OrderModifier>[];
      // Drinks/desserts rarely carry modifiers; mains often do.
      final modifierChance = dish.category == 'Boissons' ? 0 : 2;
      if (_random.nextInt(3) < modifierChance) {
        modifiers.add(_pick(modifierPool));
        if (_random.nextInt(4) == 0) {
          final extra = _pick(modifierPool);
          if (!modifiers.contains(extra)) modifiers.add(extra);
        }
      }
      if (allergy && i == 0) {
        modifiers.add(warningModifiers.first);
      }
      items.add(OrderItem(
        name: dish.name,
        quantity: _random.nextInt(4) == 0 ? 2 : 1,
        unitPriceCents: dish.priceCents,
        modifiers: modifiers,
      ));
    }
    return items;
  }

  int _totalOf(List<OrderItem> items) =>
      items.fold<int>(0, (sum, item) => sum + item.lineTotalCents);

  T _pick<T>(List<T> values) => values[_random.nextInt(values.length)];

  /// "Tacos XL 3 viandes" → "tacos-xl-3-viandes" (stable menu ids).
  String _slug(String name) {
    const accents = {
      'à': 'a',
      'â': 'a',
      'ä': 'a',
      'é': 'e',
      'è': 'e',
      'ê': 'e',
      'ë': 'e',
      'î': 'i',
      'ï': 'i',
      'ô': 'o',
      'ö': 'o',
      'ù': 'u',
      'û': 'u',
      'ü': 'u',
      'ç': 'c',
    };
    final buffer = StringBuffer();
    for (final char in name.toLowerCase().split('')) {
      final plain = accents[char] ?? char;
      if (RegExp(r'[a-z0-9]').hasMatch(plain)) {
        buffer.write(plain);
      } else if (buffer.isNotEmpty && !buffer.toString().endsWith('-')) {
        buffer.write('-');
      }
    }
    var slug = buffer.toString();
    if (slug.endsWith('-')) slug = slug.substring(0, slug.length - 1);
    return slug;
  }
}
