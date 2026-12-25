import 'package:directo/data/api_client.dart';
import 'package:directo/data/providers.dart';
import 'package:directo/domain/order.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('order brand/store/location parsing', () {
    test('flat fields', () {
      final order = DirectoApiClient.parseOrder({
        'id': 'o1',
        'provider': 'uber',
        'status': 'received',
        'brandId': 'panuozzo',
        'brandName': 'Panuozzo — Bougival',
        'storeId': 'store-uber-1',
        'locationId': 'loc-1',
        'items': [],
        'totalCents': 1000,
      });
      expect(order.brandId, 'panuozzo');
      expect(order.brandName, 'Panuozzo — Bougival');
      expect(order.brandLabel, 'Panuozzo');
      expect(order.storeId, 'store-uber-1');
      expect(order.locationId, 'loc-1');
    });

    test('nested brand/store/location objects are not dropped', () {
      final order = DirectoApiClient.parseOrder({
        'id': 'o2',
        'provider': 'deliveroo',
        'status': 'preparing',
        'brand': {'id': 'my-thai', 'name': 'My Thai Street Food'},
        'store': {'_id': 'store-dlv-9'},
        'location': {'id': 'loc-bougival', 'name': 'Bougival'},
        'items': [],
        'totalCents': 2330,
      });
      expect(order.brandId, 'my-thai');
      expect(order.brandName, 'My Thai Street Food');
      expect(order.storeId, 'store-dlv-9');
      expect(order.locationId, 'loc-bougival');
    });

    test('snake_case ids and legacy flat name', () {
      final order = DirectoApiClient.parseOrder({
        'id': 'o3',
        'brand_id': 'woodi',
        'brandName': 'Woodi Pizza',
        'store_id': 's3',
        'items': [],
      });
      expect(order.brandId, 'woodi');
      expect(order.storeId, 's3');
      expect(order.locationId, isNull);
    });
  });

  group('brand parsing (GET /brands)', () {
    test('stores, paused flags, location', () {
      final brand = DirectoApiClient.parseBrand({
        'id': 'panuozzo',
        'name': 'Panuozzo — Bougival',
        'paused': true,
        'location': {'id': 'loc-1', 'name': 'Bougival'},
        'stores': [
          {'id': 'st-uber', 'provider': 'uber', 'open': true},
          {'storeId': 'st-dlv', 'provider': 'deliveroo', 'paused': true},
        ],
      });
      expect(brand.open, isFalse);
      expect(brand.locationId, 'loc-1');
      expect(brand.locationName, 'Bougival');
      expect(brand.stores.length, 2);
      expect(brand.storeFor(Provider.uberEats)!.open, isTrue);
      expect(brand.storeFor(Provider.deliveroo)!.open, isFalse);
    });
  });

  group('deriveBrandsFromOrders fallback', () {
    test('groups by brand, collects stores', () {
      KitchenOrder o(String id, String brandId, Provider p, String store) =>
          KitchenOrder(
            id: id,
            displayNumber: '#1',
            provider: p,
            status: OrderStatus.nouvelle,
            customerName: 'Client',
            items: const [],
            totalCents: 0,
            receivedAt: DateTime(2026, 12, 25),
            brandId: brandId,
            brandName: brandId,
            storeId: store,
            locationId: 'loc-1',
          );
      final brands = deriveBrandsFromOrders([
        o('1', 'a', Provider.uberEats, 'a-uber'),
        o('2', 'a', Provider.deliveroo, 'a-dlv'),
        o('3', 'b', Provider.uberEats, 'b-uber'),
        o('4', 'a', Provider.uberEats, 'a-uber'),
      ]);
      expect(brands.length, 2);
      expect(brands.firstWhere((b) => b.id == 'a').stores.length, 2);
      expect(brands.firstWhere((b) => b.id == 'b').stores.length, 1);
    });
  });

  group('brand filter matching', () {
    test('matchesBrand by id, legacy by name, null = all', () {
      final withId = KitchenOrder(
        id: '1',
        displayNumber: '#1',
        provider: Provider.uberEats,
        status: OrderStatus.nouvelle,
        customerName: 'Client',
        items: const [],
        totalCents: 0,
        receivedAt: DateTime(2026, 12, 25),
        brandId: 'a',
        brandName: 'Brand A',
      );
      final legacy = KitchenOrder(
        id: '2',
        displayNumber: '#2',
        provider: Provider.uberEats,
        status: OrderStatus.nouvelle,
        customerName: 'Client',
        items: const [],
        totalCents: 0,
        receivedAt: DateTime(2026, 12, 25),
        brandName: 'Brand A',
      );
      expect(withId.matchesBrand('a'), isTrue);
      expect(withId.matchesBrand('b'), isFalse);
      expect(withId.matchesBrand(null), isTrue);
      expect(legacy.matchesBrand('a', name: 'Brand A'), isTrue);
      expect(legacy.matchesBrand('a', name: 'Brand B'), isFalse);
    });
  });

  group('pause rollback (live)', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('brand pause rolls back and returns French error', () async {
      final notifier = BrandsNotifier(
        null,
        isDemo: () => false,
        pauseRemote: (_, __) async => throw const ApiException('boom'),
      );
      final brand = notifier.state.first;
      final error = await notifier.setOpen(brand.id, false);
      expect(error, contains('Échec de la pause'));
      expect(notifier.byId(brand.id)!.open, isTrue);
      notifier.dispose();
    });

    test('brand pause success keeps state', () async {
      String? pausedId;
      final notifier = BrandsNotifier(
        null,
        isDemo: () => false,
        pauseRemote: (id, paused) async => pausedId = '$id:$paused',
      );
      final brand = notifier.state.first;
      final error = await notifier.setOpen(brand.id, false);
      expect(error, isNull);
      expect(pausedId, '${brand.id}:true');
      expect(notifier.byId(brand.id)!.open, isFalse);
      notifier.dispose();
    });

    test('store pause rolls back independently', () async {
      final notifier = BrandsNotifier(
        null,
        isDemo: () => false,
        storeRemote: (_, __) async => throw const ApiException('down'),
      );
      final brand = notifier.state.first;
      final store = brand.stores.first;
      final error =
          await notifier.setStoreOpen(brand.id, store.storeId, false);
      expect(error, contains('Échec'));
      expect(
        notifier.byId(brand.id)!.storeFor(store.provider)!.open,
        isTrue,
      );
      notifier.dispose();
    });

    test('menu 86 rolls back on failure', () async {
      final menu = MenuNotifier(
        null,
        remoteToggle: (_) async => throw const ApiException('down'),
      );
      final brandId = demoBrands.first.id;
      final item = menu.itemsFor(brandId).first;
      final error = await menu.toggle(brandId, item.id);
      expect(error, contains('Échec'));
      expect(
        menu.itemsFor(brandId).firstWhere((i) => i.id == item.id).available,
        item.available,
      );
      menu.dispose();
    });

    test('demo catalogs differ per brand', () {
      final menu = MenuNotifier(null);
      final tacos = menu.itemsFor('tacos-co').map((i) => i.name).toSet();
      final pizza = menu.itemsFor('pizza-napoli').map((i) => i.name).toSet();
      expect(tacos, contains('Tacos XL 3 viandes'));
      expect(pizza, contains('Pizza Margherita'));
      expect(pizza, isNot(contains('Tacos XL 3 viandes')));
      menu.dispose();
    });
  });
}
