/// Contract tests against the verified DirectoBack routes
/// (see CONTRACT.md). Mock HTTP only — no live backend.
import 'dart:convert';

import 'package:directo/data/api_client.dart';
import 'package:directo/domain/order.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final requests = <http.Request>[];

  DirectoApiClient clientWith(Map<String, Object> responses) {
    requests.clear();
    return DirectoApiClient(
      baseUrl: 'https://api.example',
      tokenProvider: () async => 'tok',
      client: MockClient((request) async {
        requests.add(request);
        final key = '${request.method} ${request.url.path}';
        final body = responses[key];
        if (body == null) return http.Response('{"error":"nf"}', 404);
        return http.Response(jsonEncode(body), 200,
            headers: {'content-type': 'application/json'});
      }),
    );
  }

  test('accept sends prepTimeSeconds, not prepMinutes', () async {
    final api = clientWith({
      'POST /orders/o1/accept': {'success': true}
    });
    await api.acceptOrder('o1', 15);
    expect(jsonDecode(requests.single.body), {'prepTimeSeconds': 900});
    expect(requests.single.headers['Authorization'], 'Bearer tok');
  });

  test('ngrok sandbox tunnel gets skip-browser-warning header', () async {
    requests.clear();
    final api = DirectoApiClient(
      baseUrl: 'https://example.ngrok-free.dev',
      tokenProvider: () async => 'tok',
      client: MockClient((request) async {
        requests.add(request);
        return http.Response('[]', 200,
            headers: {'content-type': 'application/json'});
      }),
    );
    await api.fetchOrders(limit: 1);
    expect(requests.single.url.path, '/orders/list');
    expect(requests.single.headers['ngrok-skip-browser-warning'], '1');
  });

  test('non-ngrok host sends no ngrok header', () async {
    final api = clientWith({
      'GET /orders/list': <Object>[],
    });
    await api.fetchOrders(limit: 1);
    expect(requests.single.headers.containsKey('ngrok-skip-browser-warning'),
        isFalse);
  });

  test('prep stage emballage uses verified enum', () async {
    final api = clientWith({
      'POST /orders/o1/prep-stage': {'success': true}
    });
    await api.setPrepStage('o1', PrepStage.emballage);
    expect(jsonDecode(requests.single.body),
        {'stage': 'ready_for_collection_soon'});
  });

  test('deliveroo handoff is prep-stage collected', () async {
    final api = clientWith({
      'POST /orders/o1/prep-stage': {'success': true}
    });
    await api.handoffOrder('o1', provider: Provider.deliveroo);
    expect(jsonDecode(requests.single.body), {'stage': 'collected'});
  });

  test('sync-status is the Deliveroo ack body', () async {
    final api = clientWith({
      'POST /orders/o1/sync-status': {'success': true}
    });
    await api.sendSyncStatus('o1');
    expect(jsonDecode(requests.single.body), {'status': 'succeeded'});
  });

  test('canonicalStatus wins, courier status separate', () {
    final order = DirectoApiClient.parseOrder({
      'id': 'o7',
      'provider': 'uber',
      'status': 'done',
      'canonicalStatus': 'preparing',
      'uberCourierStatus': 'arrived',
      'totalCents': 1200,
      'createdAt': '2026-12-26T19:05:00.000Z',
      'items': [],
    });
    expect(order.status, OrderStatus.preparation);
    expect(order.courierStatusLabel, 'Livreur arrivé');
  });

  test('all four prep stages map to verified enum', () {
    expect(PrepStage.values.map((s) => s.apiValue), [
      'in_kitchen',
      'ready_for_collection_soon',
      'ready_for_collection',
      'collected',
    ]);
  });

  test('fetchBrands merges owner brands + stores', () async {
    final api = clientWith({
      'GET /owner/accounts/acc1/brands': [
        {'id': 'b1', 'name': 'Woodi', 'active': true}
      ],
      'GET /owner/accounts/acc1/stores': [
        {
          'id': 's1',
          'brandId': 'b1',
          'provider': 'uber',
          'status': 'active',
          'externalStoreId': 'ext-1'
        },
        {
          'id': 's2',
          'brandId': 'b1',
          'provider': 'deliveroo',
          'status': 'paused'
        },
      ],
    });
    final brands = await api.fetchBrands(accountId: 'acc1');
    expect(brands.single.name, 'Woodi');
    expect(brands.single.stores, hasLength(2));
    expect(brands.single.stores.first.externalId, 'ext-1');
    expect(brands.single.stores.last.open, isFalse);
  });

  test('uber store pause uses verified update-store-status', () async {
    final api =
        clientWith({'POST /uber/delivery/store/ext-1/update-store-status': {}});
    await api.setStoreOpen('s1', false,
        store: const BrandStore(
            storeId: 's1', provider: Provider.uberEats, externalId: 'ext-1'));
    expect(jsonDecode(requests.single.body), {'status': 'PAUSED'});
  });

  test('canonical order payload parses', () {
    final order = DirectoApiClient.parseOrder({
      'id': 'o9',
      'provider': 'deliveroo',
      'status': 'preparing',
      'providerStatus': 'ready_for_collection_soon',
      'displayId': 'A42',
      'brandId': 'b1',
      'brandName': 'Woodi',
      'storeId': 's2',
      'totalAmount': 18.5,
      'prepTimeMinutes': 20,
      'orderNotes': 'Sans oignon',
      'prepareFor': '2026-12-26T19:30:00.000Z',
      'createdAt': '2026-12-26T19:05:00.000Z',
      'items': [
        {'name': 'Pizza', 'quantity': 1, 'price': 18.5}
      ],
    });
    expect(order.displayNumber, 'A42');
    expect(order.totalCents, 1850);
    expect(order.prepMinutes, 20);
    expect(order.note, 'Sans oignon');
    expect(order.prepStage, PrepStage.emballage);
  });

  test('fetchOrders sends OpenAPI limit, bare array parses', () async {
    final api = clientWith({
      'GET /orders/list': [
        {'id': 'o1', 'provider': 'uber', 'items': []}
      ]
    });
    final orders = await api.fetchOrders();
    expect(orders.single.id, 'o1');
    expect(requests.single.url.query, 'limit=100');
  });

  test('Firestore timestamp createdAt parses (OpenAPI oneOf)', () {
    final order = DirectoApiClient.parseOrder({
      'id': 'o10',
      'provider': 'uber',
      'createdAt': {'_seconds': 1766792700, '_nanoseconds': 500000000},
      'items': [],
    });
    expect(order.receivedAt.millisecondsSinceEpoch, 1766792700500);
    final order2 = DirectoApiClient.parseOrder({
      'id': 'o11',
      'provider': 'uber',
      'createdAt': {'seconds': 1766792700, 'nanoseconds': 0},
      'items': [],
    });
    expect(order2.receivedAt.millisecondsSinceEpoch, 1766792700000);
  });

  test('OpenAPI item/modifier cents fields parse', () {
    final order = DirectoApiClient.parseOrder({
      'id': 'o12',
      'provider': 'deliveroo',
      'items': [
        {
          'name': 'Pizza',
          'qty': 2,
          'totalPriceCents': 2400,
          'modifiers': [
            {'name': 'Extra fromage', 'qty': 1, 'unitPriceCents': 150}
          ],
        }
      ],
    });
    expect(order.items.single.quantity, 2);
    expect(order.items.single.unitPriceCents, 1200);
    expect(order.items.single.modifiers.single.priceCents, 150);
  });

  test('inactive/disabled stores are closed + offline (OpenAPI enum)',
      () async {
    final api = clientWith({
      'GET /owner/accounts/acc1/brands': [
        {'id': 'b1', 'name': 'Woodi', 'active': true}
      ],
      'GET /owner/accounts/acc1/stores': [
        {
          'id': 's1',
          'brandId': 'b1',
          'provider': 'uber',
          'displayName': 'Woodi Uber',
          'status': 'inactive',
          'integrationEnabled': true,
          'connected': false,
        },
        {
          'id': 's2',
          'brandId': 'b1',
          'provider': 'deliveroo',
          'displayName': 'Woodi Deliveroo',
          'status': 'active',
          'integrationEnabled': true,
          'connected': true,
        },
      ],
    });
    final brands = await api.fetchBrands(accountId: 'acc1');
    expect(brands.single.stores.first.open, isFalse);
    expect(brands.single.stores.first.offline, isTrue);
    expect(brands.single.stores.last.open, isTrue);
    expect(brands.single.stores.last.offline, isFalse);
  });

  test('owner orders page + notifications wired (OpenAPI)', () async {
    final api = clientWith({
      'GET /owner/accounts/acc1/orders': {
        'orders': [
          {'id': 'o1', 'provider': 'uber', 'items': []}
        ],
        'nextCursor': 'cur2',
      },
      'GET /owner/brands/b1/notifications': {
        'accountId': 'acc1',
        'brandId': 'b1',
        'channels': {
          'inApp': {'enabled': true, 'sound': true}
        },
        'events': {'newOrder': true},
      },
      'PUT /owner/brands/b1/notifications': {'updated': true},
    });
    final page = await api.fetchOwnerOrders('acc1', brandId: 'b1');
    expect(page.orders.single.id, 'o1');
    expect(page.nextCursor, 'cur2');
    expect(requests.first.url.query, contains('brandId=b1'));
    final settings = await api.fetchNotificationSettings('b1');
    expect(settings['brandId'], 'b1');
    await api.updateNotificationSettings('b1', channels: {
      'inApp': {'enabled': true, 'sound': false}
    }, events: {
      'newOrder': true
    });
    expect(requests.last.method, 'PUT');
    expect(jsonDecode(requests.last.body)['events'], {'newOrder': true});
  });
}
