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
      token: 'tok',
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
    final api = clientWith({'POST /orders/o1/accept': {'success': true}});
    await api.acceptOrder('o1', 15);
    expect(jsonDecode(requests.single.body), {'prepTimeSeconds': 900});
    expect(requests.single.headers['Authorization'], 'Bearer tok');
  });

  test('prep stage emballage uses verified enum', () async {
    final api = clientWith({'POST /orders/o1/prep-stage': {'success': true}});
    await api.setPrepStage('o1', PrepStage.emballage);
    expect(jsonDecode(requests.single.body),
        {'stage': 'ready_for_collection_soon'});
  });

  test('deliveroo handoff is prep-stage collected', () async {
    final api = clientWith({'POST /orders/o1/prep-stage': {'success': true}});
    await api.handoffOrder('o1', provider: Provider.deliveroo);
    expect(jsonDecode(requests.single.body), {'stage': 'collected'});
  });

  test('sync-status is the Deliveroo ack body', () async {
    final api = clientWith({'POST /orders/o1/sync-status': {'success': true}});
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
    final api = clientWith(
        {'POST /uber/delivery/store/ext-1/update-store-status': {}});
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
}
