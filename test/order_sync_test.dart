/// Real-time sync tests (TABLET_STREAM.md): SSE parsing, changes
/// merge/reset, Retry-After, 401 refresh-once, window cache.
import 'dart:convert';
import 'dart:math';

import 'package:directo/data/api_client.dart';
import 'package:directo/data/order_sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> rawOrder(String id, {String status = 'received'}) => {
      'id': id,
      'provider': 'uber',
      'canonicalStatus': status,
      'displayId': id.toUpperCase(),
      'customerName': 'Client $id',
      'totalCents': 1200,
      'createdAt': '2026-12-29T20:00:00Z',
      'items': [
        {'name': 'Burger', 'qty': 1, 'unitPriceCents': 1200}
      ],
    };

void main() {
  group('SseParser', () {
    test('sync event, heartbeat comment, multi-line data', () {
      final parser = SseParser();
      expect(parser.addLine(': ping')?.isHeartbeat, isTrue);
      expect(parser.addLine('event: sync'), isNull);
      expect(parser.addLine('data: {}'), isNull);
      final e = parser.addLine('');
      expect(e?.isSync, isTrue);
      expect(e?.data, '{}');
      parser.addLine('data: {"a":');
      parser.addLine('data: 1}');
      expect(parser.addLine('')?.data, '{"a":\n1}');
      expect(parser.addLine(''), isNull);
    });
  });

  group('mergeOrderWindow', () {
    test('reset replaces window in ids order', () {
      final result = mergeOrderWindow(
        current: const [],
        currentRaw: [rawOrder('old')],
        changes: OrderChanges(
          cursor: 'c1',
          reset: true,
          ids: ['b', 'a'],
          rawOrders: [rawOrder('a'), rawOrder('b')],
        ),
      );
      expect(result.orders.map((o) => o.id), ['b', 'a']);
      expect(result.needsFullRefetch, isFalse);
    });

    test('incremental upserts, prunes evicted, reorders', () {
      final result = mergeOrderWindow(
        current: const [],
        currentRaw: [rawOrder('a'), rawOrder('gone')],
        changes: OrderChanges(
          cursor: 'c2',
          reset: false,
          ids: ['c', 'a'],
          rawOrders: [rawOrder('c'), rawOrder('a', status: 'accepted')],
        ),
      );
      expect(result.orders.map((o) => o.id), ['c', 'a']);
      expect(result.orders.last.status.name, 'preparation');
    });

    test('unknown id after merge needs full refetch', () {
      final result = mergeOrderWindow(
        current: const [],
        currentRaw: const [],
        changes: const OrderChanges(
            cursor: 'c', reset: false, ids: ['x'], rawOrders: []),
      );
      expect(result.needsFullRefetch, isTrue);
    });
  });

  test('parseRetryAfter seconds and date', () {
    expect(parseRetryAfter('45'), const Duration(seconds: 45));
    expect(parseRetryAfter(null), isNull);
    expect(parseRetryAfter('junk'), isNull);
    final now = DateTime.utc(2026, 12, 29, 20);
    expect(
      parseRetryAfter('2026-12-29T20:01:00Z', now: now),
      const Duration(minutes: 1),
    );
  });

  test('reconnect backoff 1s..30s with jitter bounds', () {
    final rng = Random(7);
    for (var attempt = 0; attempt < 8; attempt++) {
      final d = reconnectBackoff(attempt, random: rng);
      expect(d.inMilliseconds, inInclusiveRange(700, 37500));
    }
    expect(reconnectBackoff(0, random: Random(1)).inSeconds, lessThan(2));
  });

  group('api changes/stream', () {
    test('fetchOrderChanges sends cursor + Bearer, parses payload',
        () async {
      late http.Request seen;
      final api = DirectoApiClient(
        baseUrl: 'https://api.example',
        tokenProvider: () async => 'tok',
        client: MockClient((request) async {
          seen = request;
          return http.Response(
            jsonEncode({
              'cursor': 'cur2',
              'reset': false,
              'ids': ['a'],
              'orders': [rawOrder('a')],
            }),
            200,
          );
        }),
      );
      final changes = await api.fetchOrderChanges(since: 'cur 1');
      expect(seen.url.path, '/orders/changes');
      expect(seen.url.queryParameters['since'], 'cur 1');
      expect(seen.headers['Authorization'], 'Bearer tok');
      expect(changes.cursor, 'cur2');
      expect(changes.orders.single.id, 'a');
    });

    test('stream emits sync + heartbeat, Accept event-stream', () async {
      late http.BaseRequest seen;
      final api = DirectoApiClient(
        baseUrl: 'https://api.example',
        tokenProvider: () async => 'tok',
        client: MockClient.streaming((request, body) async {
          seen = request;
          return http.StreamedResponse(
            Stream.fromIterable([
              utf8.encode('event: sync\ndata: {}\n\n'),
              utf8.encode(': heartbeat\n\n'),
              utf8.encode('event: sync\ndata: {}\n\n'),
            ]),
            200,
            headers: {'content-type': 'text/event-stream'},
          );
        }),
      );
      final events = await api.openOrderStream().toList();
      expect(seen.headers['Accept'], 'text/event-stream');
      expect(seen.headers['Authorization'], 'Bearer tok');
      expect(events.where((e) => e.isSync).length, 2);
      expect(events.where((e) => e.isHeartbeat).length, 1);
    });

    test('503 carries Retry-After and never signs out', () async {
      var signOuts = 0;
      final api = DirectoApiClient(
        baseUrl: 'https://api.example',
        tokenProvider: () async => 'tok',
        onUnauthorized: () async => signOuts++,
        client: MockClient((request) async => http.Response(
              '{"error":"unavailable"}',
              503,
              headers: {'retry-after': '30'},
            )),
      );
      await expectLater(
        api.fetchOrderChanges(),
        throwsA(isA<ApiException>()
            .having((e) => e.statusCode, 'status', 503)
            .having((e) => e.retryAfter, 'retryAfter',
                const Duration(seconds: 30))),
      );
      expect(signOuts, 0);
    });

    test('401 refreshes token once then succeeds', () async {
      var calls = 0;
      final api = DirectoApiClient(
        baseUrl: 'https://api.example',
        tokenProvider: () async => 'old',
        tokenRefresher: () async => 'fresh',
        client: MockClient((request) async {
          calls++;
          if (request.headers['Authorization'] != 'Bearer fresh') {
            return http.Response('{"error":"unauthorized"}', 401);
          }
          return http.Response(
              jsonEncode(
                  {'cursor': 'c', 'reset': true, 'ids': [], 'orders': []}),
              200);
        }),
      );
      final changes = await api.fetchOrderChanges();
      expect(changes.reset, isTrue);
      expect(calls, 2);
    });

    test('401 after refresh signs out once', () async {
      var signOuts = 0;
      final api = DirectoApiClient(
        baseUrl: 'https://api.example',
        tokenProvider: () async => 'old',
        tokenRefresher: () async => 'fresh',
        onUnauthorized: () async => signOuts++,
        client: MockClient(
            (request) async => http.Response('{"error":"no"}', 401)),
      );
      await expectLater(api.fetchOrderChanges(),
          throwsA(isA<ApiException>().having((e) => e.statusCode, 's', 401)));
      expect(signOuts, 1);
    });
  });

  test('window cache round-trip + clear, scope isolation', () async {
    SharedPreferences.setMockInitialValues({});
    final scopeA = OrderWindowCache.scopeFor(
        uid: 'u1', accountId: 'a1', baseUrl: 'https://api.example');
    final scopeB = OrderWindowCache.scopeFor(
        uid: 'u2', accountId: 'a1', baseUrl: 'https://api.example');
    expect(scopeA, isNot(scopeB));
    final cache = OrderWindowCache(scopeA);
    await cache.save(
      cursor: 'cur',
      rawOrders: [rawOrder('a')],
      announcedIds: {'a'},
    );
    final loaded = await cache.load();
    expect(loaded?.cursor, 'cur');
    expect(loaded?.orders.single.id, 'a');
    expect(loaded?.announcedIds, {'a'});
    expect(await OrderWindowCache(scopeB).load(), isNull);
    await cache.clear();
    expect(await cache.load(), isNull);
  });
}
