import 'package:directo/domain/models/brand.dart';
import 'package:directo/domain/models/menu.dart';
import 'package:directo/domain/models/order.dart';
import 'package:directo/domain/models/printer.dart';
import 'package:directo/domain/models/user.dart';

/// Mock restaurant location.
class Location {
  const Location({required this.id, required this.name, required this.isOpen});
  final String id;
  final String name;
  final bool isOpen;
}

/// All mock data for Directo. One physical restaurant "Panuozzo Group" with 4 brands
/// and 3 channels each. Prices in EUR.
class MockData {
  /// Order timestamps are relative to app start so "age" timers look realistic.
  static final DateTime _startedAt = DateTime.now();
  static DateTime _minutesAgo(int minutes) => _startedAt.subtract(Duration(minutes: minutes));

  static const locationPanuozzo = Location(id: 'loc_1', name: 'Panuozzo Group – Saint-Germain', isOpen: true);
  static const locationOberkampf = Location(id: 'loc_2', name: 'Panuozzo Group – Oberkampf', isOpen: true);

  static const List<Location> locations = [locationPanuozzo, locationOberkampf];

  static const List<Channel> _baseChannels = [
    Channel(id: 'ch_directo', name: 'Site Directo', provider: 'directo', isPaused: false),
    Channel(id: 'ch_uber', name: 'Uber Eats', provider: 'uber', isPaused: false),
    Channel(id: 'ch_deliveroo', name: 'Deliveroo', provider: 'deliveroo', isPaused: false),
  ];

  static const List<Brand> brands = [
    Brand(
      id: 'brand_woodi',
      name: 'Woodi Pizza',
      locationId: 'loc_1',
      channels: _baseChannels,
      menuId: 'menu_woodi',
      isPaused: false,
      openingHours: {
        '0': OpeningSlot(isOpen: true, openTime: '11:00', closeTime: '23:00'),
        '1': OpeningSlot(isOpen: true, openTime: '11:00', closeTime: '23:00'),
        '2': OpeningSlot(isOpen: true, openTime: '11:00', closeTime: '23:00'),
        '3': OpeningSlot(isOpen: true, openTime: '11:00', closeTime: '23:00'),
        '4': OpeningSlot(isOpen: true, openTime: '11:00', closeTime: '00:00'),
        '5': OpeningSlot(isOpen: true, openTime: '11:00', closeTime: '00:00'),
        '6': OpeningSlot(isOpen: false, openTime: '12:00', closeTime: '22:00'),
      },
      prepTimeOffsetMinutes: 0,
      autoAcceptEnabled: false,
    ),
    Brand(
      id: 'brand_panuozzo',
      name: 'Panuozzo',
      locationId: 'loc_1',
      channels: _baseChannels,
      menuId: 'menu_panuozzo',
      isPaused: false,
      openingHours: {
        '0': OpeningSlot(isOpen: true, openTime: '11:30', closeTime: '22:30'),
        '1': OpeningSlot(isOpen: true, openTime: '11:30', closeTime: '22:30'),
        '2': OpeningSlot(isOpen: true, openTime: '11:30', closeTime: '22:30'),
        '3': OpeningSlot(isOpen: true, openTime: '11:30', closeTime: '22:30'),
        '4': OpeningSlot(isOpen: true, openTime: '11:30', closeTime: '23:30'),
        '5': OpeningSlot(isOpen: true, openTime: '11:30', closeTime: '23:30'),
        '6': OpeningSlot(isOpen: true, openTime: '12:00', closeTime: '22:00'),
      },
      prepTimeOffsetMinutes: 0,
      autoAcceptEnabled: false,
    ),
    Brand(
      id: 'brand_mythai',
      name: 'Mythai',
      locationId: 'loc_1',
      channels: _baseChannels,
      menuId: 'menu_mythai',
      isPaused: false,
      openingHours: {
        '0': OpeningSlot(isOpen: true, openTime: '11:30', closeTime: '22:30'),
        '1': OpeningSlot(isOpen: true, openTime: '11:30', closeTime: '22:30'),
        '2': OpeningSlot(isOpen: true, openTime: '11:30', closeTime: '22:30'),
        '3': OpeningSlot(isOpen: true, openTime: '11:30', closeTime: '22:30'),
        '4': OpeningSlot(isOpen: true, openTime: '11:30', closeTime: '23:30'),
        '5': OpeningSlot(isOpen: true, openTime: '11:30', closeTime: '23:30'),
        '6': OpeningSlot(isOpen: true, openTime: '12:00', closeTime: '22:00'),
      },
      prepTimeOffsetMinutes: 0,
      autoAcceptEnabled: false,
    ),
    Brand(
      id: 'brand_mythai_street',
      name: 'Mythai Street Food',
      locationId: 'loc_2',
      channels: _baseChannels,
      menuId: 'menu_mythai_street',
      isPaused: false,
      openingHours: {
        '0': OpeningSlot(isOpen: true, openTime: '11:00', closeTime: '23:00'),
        '1': OpeningSlot(isOpen: true, openTime: '11:00', closeTime: '23:00'),
        '2': OpeningSlot(isOpen: true, openTime: '11:00', closeTime: '23:00'),
        '3': OpeningSlot(isOpen: true, openTime: '11:00', closeTime: '23:00'),
        '4': OpeningSlot(isOpen: true, openTime: '11:00', closeTime: '00:00'),
        '5': OpeningSlot(isOpen: true, openTime: '11:00', closeTime: '00:00'),
        '6': OpeningSlot(isOpen: true, openTime: '12:00', closeTime: '22:00'),
      },
      prepTimeOffsetMinutes: 0,
      autoAcceptEnabled: false,
    ),
  ];

  static Brand brandById(String id) => brands.firstWhere((b) => b.id == id);
  static List<Brand> brandsAtLocation(String locationId) => brands.where((b) => b.locationId == locationId).toList();

  static final List<Order> mockOrders = [
    Order(
      id: 'ord_1001',
      restaurantId: 'rest_panuozzo',
      brandId: 'brand_woodi',
      brandName: 'Woodi Pizza',
      channelId: 'ch_uber',
      channelName: 'Uber Eats',
      source: OrderSource.uberEats,
      status: OrderStatus.nouvelle,
      type: OrderType.livraison,
      items: [
        OrderItem(name: 'Margherita', qty: 2, price: 12.50),
        OrderItem(name: 'Eau minérale', qty: 1, price: 2.50),
      ],
      total: 27.50,
      totalCents: 2750,
      customerName: 'Thomas L.',
      createdAt: _minutesAgo(4),
      prepTimeMinutes: 20,
      courier: CourierInfo(name: 'Uber coursier', phone: '+33 6 00 00 00 01', etaMinutes: 12),
      late: false,
      printed: true,
    ),
    Order(
      id: 'ord_1002',
      restaurantId: 'rest_panuozzo',
      brandId: 'brand_panuozzo',
      brandName: 'Panuozzo',
      channelId: 'ch_directo',
      channelName: 'Site Directo',
      source: OrderSource.directo,
      status: OrderStatus.preparation,
      type: OrderType.emporter,
      items: [
        OrderItem(name: 'Panuozzo à la truffe', qty: 1, price: 14.00),
        OrderItem(name: 'Tiramisu', qty: 1, price: 7.50),
      ],
      total: 21.50,
      totalCents: 2150,
      customerName: 'Sophie R.',
      createdAt: _minutesAgo(9),
      prepTimeMinutes: 25,
      notes: 'Sans oignon, s’il vous plaît.',
      late: true,
      printed: true,
    ),
    Order(
      id: 'ord_1003',
      restaurantId: 'rest_panuozzo',
      brandId: 'brand_mythai',
      brandName: 'Mythai',
      channelId: 'ch_deliveroo',
      channelName: 'Deliveroo',
      source: OrderSource.deliveroo,
      status: OrderStatus.nouvelle,
      type: OrderType.livraison,
      items: [
        OrderItem(name: 'Pad Thaï aux crevettes', qty: 1, price: 15.00),
        OrderItem(name: 'Rouleaux de printemps', qty: 2, price: 8.00),
      ],
      total: 31.00,
      totalCents: 3100,
      customerName: 'Mei L.',
      createdAt: _minutesAgo(14),
      prepTimeMinutes: 18,
      late: false,
      printed: false,
    ),
    Order(
      id: 'ord_1004',
      restaurantId: 'rest_panuozzo',
      brandId: 'brand_woodi',
      brandName: 'Woodi Pizza',
      channelId: 'ch_deliveroo',
      channelName: 'Deliveroo',
      source: OrderSource.deliveroo,
      status: OrderStatus.prete,
      type: OrderType.livraison,
      items: [
        OrderItem(name: 'Quatre fromages', qty: 1, price: 14.50),
        OrderItem(name: 'Coca-Cola', qty: 1, price: 3.00),
      ],
      total: 17.50,
      totalCents: 1750,
      customerName: 'Lucas D.',
      createdAt: _minutesAgo(2),
      prepTimeMinutes: 15,
      late: true,
      printed: true,
    ),
    Order(
      id: 'ord_1005',
      restaurantId: 'rest_panuozzo',
      brandId: 'brand_mythai_street',
      brandName: 'Mythai Street Food',
      channelId: 'ch_uber',
      channelName: 'Uber Eats',
      source: OrderSource.uberEats,
      status: OrderStatus.terminee,
      type: OrderType.livraison,
      items: [
        OrderItem(name: 'Bo bun', qty: 1, price: 13.50),
      ],
      total: 13.50,
      totalCents: 1350,
      customerName: 'Julien P.',
      createdAt: _minutesAgo(52),
      prepTimeMinutes: 22,
      late: false,
      printed: true,
    ),
    Order(
      id: 'ord_1006',
      restaurantId: 'rest_panuozzo',
      brandId: 'brand_panuozzo',
      brandName: 'Panuozzo',
      channelId: 'ch_uber',
      channelName: 'Uber Eats',
      source: OrderSource.uberEats,
      status: OrderStatus.rejetee,
      type: OrderType.livraison,
      items: [
        OrderItem(name: 'Panuozzo jambon', qty: 1, price: 13.00),
      ],
      total: 13.00,
      totalCents: 1300,
      customerName: 'Claire M.',
      createdAt: _minutesAgo(38),
      rejectedReason: 'Rupture de stock',
      late: false,
      printed: false,
    ),
  ];

  static List<Order> ordersAtBrand(String brandId) => mockOrders.where((o) => o.brandId == brandId).toList();
  static List<Order> ordersAtChannel(String channelId) => mockOrders.where((o) => o.channelId == channelId).toList();
  static Order orderById(String id) => mockOrders.firstWhere((o) => o.id == id);

  static const List<Printer> printers = [
    Printer(
      id: 'prn_kitchen_1',
      name: 'Cuisine – Woodi',
      model: 'EPSON TM-T88VI',
      location: 'Cuisine centrale',
      status: PrinterStatus.online,
      assignedBrandId: 'brand_woodi',
      assignedStation: PrinterStation.kitchen,
      copies: 1,
      ipAddress: '192.168.1.101',
    ),
    Printer(
      id: 'prn_receipt_1',
      name: 'Caisse – Réception',
      model: 'Star Micronics TSP143',
      location: 'Caisse',
      status: PrinterStatus.online,
      assignedBrandId: null,
      assignedStation: PrinterStation.receipt,
      copies: 2,
      ipAddress: '192.168.1.102',
    ),
    Printer(
      id: 'prn_kitchen_2',
      name: 'Cuisine – Thai',
      model: 'EPSON TM-T88VI',
      location: 'Cuisine asiatique',
      status: PrinterStatus.paperOut,
      assignedBrandId: 'brand_mythai',
      assignedStation: PrinterStation.kitchen,
      copies: 1,
      ipAddress: '192.168.1.103',
    ),
  ];

  static const User mockUser = User(
    id: 'user_1',
    email: 'gerant@panuozzo.fr',
    name: 'Gérant Panuozzo',
    role: UserRole.owner,
    restaurantId: 'rest_panuozzo',
    pinLockEnabled: false,
  );

  static const String mockPassword = 'Directo2026!';

  // Menu skeletons are generated per brand on demand (see mock repositories).
  static Menu menuForBrand(String brandId) {
    switch (brandId) {
      case 'brand_woodi':
        return _woodiMenu;
      case 'brand_panuozzo':
        return _panuozzoMenu;
      case 'brand_mythai':
        return _mythaiMenu;
      case 'brand_mythai_street':
        return _mythaiStreetMenu;
      default:
        return Menu(id: 'menu_unknown', brandId: brandId, brandName: 'Inconnue', categories: [], updatedAt: DateTime.now());
    }
  }

  static final Menu _woodiMenu = Menu(
    id: 'menu_woodi',
    brandId: 'brand_woodi',
    brandName: 'Woodi Pizza',
    categories: [
      MenuCategory(
        id: 'cat_woodi_pizzas',
        name: 'Pizzas',
        position: 0,
        items: [
          MenuItem(
            id: 'item_woodi_marg',
            name: 'Margherita',
            description: 'Tomate, mozzarella, basilic',
            price: 12.50,
            categoryId: 'cat_woodi_pizzas',
            allergens: ['gluten', 'lait'],
            tags: ['végétarien'],
            channelPrices: [
              ChannelPrice(channelId: 'ch_directo', channelName: 'Site Directo', price: 12.50, visible: true),
              ChannelPrice(channelId: 'ch_uber', channelName: 'Uber Eats', price: 13.50, visible: true),
              ChannelPrice(channelId: 'ch_deliveroo', channelName: 'Deliveroo', price: 13.50, visible: true),
            ],
            optionGroups: [
              MenuOptionGroup(
                id: 'optg_woodi_base',
                name: 'Pâte',
                minSelect: 0,
                maxSelect: 1,
                options: [
                  MenuOption(id: 'opt_woodi_classique', name: 'Classique', priceDelta: 0, available: true),
                  MenuOption(id: 'opt_woodi_complete', name: 'Complète', priceDelta: 2.00, available: true),
                ],
              ),
            ],
          ),
          MenuItem(
            id: 'item_woodi_quattro',
            name: 'Quatre fromages',
            description: 'Mozzarella, gorgonzola, parmesan, chèvre',
            price: 14.50,
            categoryId: 'cat_woodi_pizzas',
            allergens: ['gluten', 'lait'],
            tags: ['végétarien'],
            channelPrices: [
              ChannelPrice(channelId: 'ch_directo', channelName: 'Site Directo', price: 14.50, visible: true),
              ChannelPrice(channelId: 'ch_uber', channelName: 'Uber Eats', price: 15.50, visible: true),
              ChannelPrice(channelId: 'ch_deliveroo', channelName: 'Deliveroo', price: 15.50, visible: true),
            ],
          ),
          MenuItem(
            id: 'item_woodi_pepperoni',
            name: 'Pepperoni',
            description: 'Tomate, mozzarella, pepperoni',
            price: 13.50,
            categoryId: 'cat_woodi_pizzas',
            allergens: ['gluten', 'lait'],
            tags: ['viande'],
            channelPrices: [
              ChannelPrice(channelId: 'ch_directo', channelName: 'Site Directo', price: 13.50, visible: true),
              ChannelPrice(channelId: 'ch_uber', channelName: 'Uber Eats', price: 14.50, visible: true),
              ChannelPrice(channelId: 'ch_deliveroo', channelName: 'Deliveroo', price: 14.50, visible: true),
            ],
            available: false,
            availabilityScope: ItemAvailabilityScope.untilResumed,
          ),
        ],
      ),
      MenuCategory(
        id: 'cat_woodi_boissons',
        name: 'Boissons',
        position: 1,
        items: [
          MenuItem(
            id: 'item_woodi_coca',
            name: 'Coca-Cola',
            description: '33cl',
            price: 3.00,
            categoryId: 'cat_woodi_boissons',
            allergens: [],
            tags: ['fraîcheur'],
            channelPrices: [
              ChannelPrice(channelId: 'ch_directo', channelName: 'Site Directo', price: 3.00, visible: true),
              ChannelPrice(channelId: 'ch_uber', channelName: 'Uber Eats', price: 3.50, visible: true),
              ChannelPrice(channelId: 'ch_deliveroo', channelName: 'Deliveroo', price: 3.50, visible: true),
            ],
          ),
        ],
      ),
    ],
    updatedAt: DateTime(2026, 12, 8, 10, 0),
  );

  static final Menu _panuozzoMenu = Menu(
    id: 'menu_panuozzo',
    brandId: 'brand_panuozzo',
    brandName: 'Panuozzo',
    categories: [
      MenuCategory(
        id: 'cat_pan_sandwiches',
        name: 'Sandwichs',
        position: 0,
        items: [
          MenuItem(
            id: 'item_pan_truffe',
            name: 'Panuozzo à la truffe',
            description: 'Pâte à pizza, truffe, mozzarella, champignons',
            price: 14.00,
            categoryId: 'cat_pan_sandwiches',
            allergens: ['gluten', 'lait'],
            tags: ['végétarien', 'signature'],
            channelPrices: [
              ChannelPrice(channelId: 'ch_directo', channelName: 'Site Directo', price: 14.00, visible: true),
              ChannelPrice(channelId: 'ch_uber', channelName: 'Uber Eats', price: 15.00, visible: true),
              ChannelPrice(channelId: 'ch_deliveroo', channelName: 'Deliveroo', price: 15.00, visible: true),
            ],
          ),
          MenuItem(
            id: 'item_pan_jambon',
            name: 'Panuozzo jambon',
            description: 'Jambon cuit, mozzarella, roquette',
            price: 13.00,
            categoryId: 'cat_pan_sandwiches',
            allergens: ['gluten', 'lait'],
            tags: ['viande'],
            channelPrices: [
              ChannelPrice(channelId: 'ch_directo', channelName: 'Site Directo', price: 13.00, visible: true),
              ChannelPrice(channelId: 'ch_uber', channelName: 'Uber Eats', price: 14.00, visible: true),
              ChannelPrice(channelId: 'ch_deliveroo', channelName: 'Deliveroo', price: 14.00, visible: true),
            ],
          ),
        ],
      ),
      MenuCategory(
        id: 'cat_pan_desserts',
        name: 'Desserts',
        position: 1,
        items: [
          MenuItem(
            id: 'item_pan_tiramisu',
            name: 'Tiramisu',
            description: 'Café, mascarpone, cacao',
            price: 7.50,
            categoryId: 'cat_pan_desserts',
            allergens: ['gluten', 'lait', 'œufs'],
            tags: ['dessert'],
            channelPrices: [
              ChannelPrice(channelId: 'ch_directo', channelName: 'Site Directo', price: 7.50, visible: true),
              ChannelPrice(channelId: 'ch_uber', channelName: 'Uber Eats', price: 8.00, visible: true),
              ChannelPrice(channelId: 'ch_deliveroo', channelName: 'Deliveroo', price: 8.00, visible: true),
            ],
          ),
        ],
      ),
    ],
    updatedAt: DateTime(2026, 12, 8, 10, 0),
  );

  static final Menu _mythaiMenu = Menu(
    id: 'menu_mythai',
    brandId: 'brand_mythai',
    brandName: 'Mythai',
    categories: [
      MenuCategory(
        id: 'cat_thai_plats',
        name: 'Plats',
        position: 0,
        items: [
          MenuItem(
            id: 'item_thai_padthai',
            name: 'Pad Thaï aux crevettes',
            description: 'Nouilles de riz, crevettes, œuf, cacahuètes',
            price: 15.00,
            categoryId: 'cat_thai_plats',
            allergens: ['arachide', 'crustacés', 'œufs', 'soja'],
            tags: ['épicé'],
            channelPrices: [
              ChannelPrice(channelId: 'ch_directo', channelName: 'Site Directo', price: 15.00, visible: true),
              ChannelPrice(channelId: 'ch_uber', channelName: 'Uber Eats', price: 16.00, visible: true),
              ChannelPrice(channelId: 'ch_deliveroo', channelName: 'Deliveroo', price: 16.00, visible: true),
            ],
            optionGroups: [
              MenuOptionGroup(
                id: 'optg_thai_piment',
                name: 'Piment',
                minSelect: 0,
                maxSelect: 1,
                options: [
                  MenuOption(id: 'opt_thai_doux', name: 'Doux', priceDelta: 0, available: true),
                  MenuOption(id: 'opt_thai_epice', name: 'Épicé', priceDelta: 0, available: true),
                  MenuOption(id: 'opt_thai_thai', name: 'Style thaï', priceDelta: 0, available: true),
                ],
              ),
            ],
          ),
          MenuItem(
            id: 'item_thai_bobun',
            name: 'Bo bun',
            description: 'Vermicelles, bœuf, nems, herbes',
            price: 13.50,
            categoryId: 'cat_thai_plats',
            allergens: ['gluten', 'arachide', 'soja'],
            tags: ['froid'],
            channelPrices: [
              ChannelPrice(channelId: 'ch_directo', channelName: 'Site Directo', price: 13.50, visible: true),
              ChannelPrice(channelId: 'ch_uber', channelName: 'Uber Eats', price: 14.50, visible: true),
              ChannelPrice(channelId: 'ch_deliveroo', channelName: 'Deliveroo', price: 14.50, visible: true),
            ],
          ),
        ],
      ),
      MenuCategory(
        id: 'cat_thai_entrees',
        name: 'Entrées',
        position: 1,
        items: [
          MenuItem(
            id: 'item_thai_rouleaux',
            name: 'Rouleaux de printemps',
            description: 'Légumes, nuoc-mâm',
            price: 8.00,
            categoryId: 'cat_thai_entrees',
            allergens: ['gluten'],
            tags: ['végétarien'],
            channelPrices: [
              ChannelPrice(channelId: 'ch_directo', channelName: 'Site Directo', price: 8.00, visible: true),
              ChannelPrice(channelId: 'ch_uber', channelName: 'Uber Eats', price: 9.00, visible: true),
              ChannelPrice(channelId: 'ch_deliveroo', channelName: 'Deliveroo', price: 9.00, visible: true),
            ],
            available: false,
            availabilityScope: ItemAvailabilityScope.todayOnly,
          ),
        ],
      ),
    ],
    updatedAt: DateTime(2026, 12, 8, 10, 0),
  );

  static final Menu _mythaiStreetMenu = Menu(
    id: 'menu_mythai_street',
    brandId: 'brand_mythai_street',
    brandName: 'Mythai Street Food',
    categories: [
      MenuCategory(
        id: 'cat_street_bowls',
        name: 'Bowls',
        position: 0,
        items: [
          MenuItem(
            id: 'item_street_bol_boeuf',
            name: 'Bol bœuf thaï',
            description: 'Riz, bœuf, légumes croquants',
            price: 12.50,
            categoryId: 'cat_street_bowls',
            allergens: ['soja', 'gluten'],
            tags: ['chaud'],
            channelPrices: [
              ChannelPrice(channelId: 'ch_directo', channelName: 'Site Directo', price: 12.50, visible: true),
              ChannelPrice(channelId: 'ch_uber', channelName: 'Uber Eats', price: 13.50, visible: true),
              ChannelPrice(channelId: 'ch_deliveroo', channelName: 'Deliveroo', price: 13.50, visible: true),
            ],
          ),
        ],
      ),
    ],
    updatedAt: DateTime(2026, 12, 8, 10, 0),
  );
}
