import 'dart:convert';

import 'package:directo/data/api_client.dart';
import 'package:directo/domain/order.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('menu parse: Options, pictured, exclusive provider keys', () {
    final item = DirectoApiClient.parseMenuItem({
      'id': 'opaque/1',
      'brandId': 'b1',
      'name': 'Nectar de mangue',
      'category': 'Boissons',
      'priceCents': 390,
      'imageUrl': 'https://example.test/mango.jpg',
      'providerPrices': {'uber': 390},
      'providerAvailability': {'uber': 'available'},
      'available': true,
    });
    expect(item.providers, [Provider.uberEats]);
    expect(item.providerPrices[Provider.deliveroo], isNull);
    expect(item.imageUrl, contains('mango'));
  });

  test('fetchMenu bare array + brand query', () async {
    late http.Request seen;
    final api = DirectoApiClient(
      baseUrl: 'https://api.example',
      client: MockClient((request) async {
        seen = request;
        return http.Response(
            jsonEncode([
              {
                'id': 'x',
                'name': 'Eau plate',
                'category': 'Boissons',
                'priceCents': 190,
                'providerPrices': {'uber': 190, 'deliveroo': 200},
                'providerAvailability': {
                  'uber': 'available',
                  'deliveroo': 'available'
                },
                'available': true,
              }
            ]),
            200);
      }),
    );
    final menu = await api.fetchMenu('acc 1', 'brand/1');
    expect(seen.url.path, '/owner/accounts/acc%201/menu');
    expect(seen.url.queryParameters['brandId'], 'brand/1');
    expect(menu.single.providerPrices[Provider.deliveroo], 200);
  });

  test('availability scope all, success:false on 200 throws', () async {
    late http.Request seen;
    final api = DirectoApiClient(
      baseUrl: 'https://api.example',
      client: MockClient((request) async {
        seen = request;
        return http.Response(jsonEncode({'success': false}), 200);
      }),
    );
    await expectLater(
      api.setMenuAvailability('opaque/1', false, scope: 'all'),
      throwsA(isA<ApiException>()),
    );
    expect(seen.method, 'PATCH');
    expect(seen.url.path, '/menu/items/opaque%2F1/availability');
    expect(jsonDecode(seen.body), {'available': false, 'scope': 'all'});
  });

  test('foreign menu 403 surfaces', () async {
    final api = DirectoApiClient(
      baseUrl: 'https://api.example',
      client: MockClient((_) async =>
          http.Response(jsonEncode({'error': 'Access denied'}), 403)),
    );
    await expectLater(
      api.fetchMenu('acc', 'foreign'),
      throwsA(predicate(
          (e) => e is ApiException && e.statusCode == 403)),
    );
  });
}
