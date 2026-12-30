/// Device session tests (DirectoBack 140fa9c): /me + locations
/// parsing, X-Directo-Account on every request incl. SSE,
/// account switch clearing cache/closing stream, 403 revert,
/// staff isolation, heartbeat payload/interval, duplicate-print
/// guard, printer status mapping.
import 'dart:async';
import 'dart:convert';

import 'package:directo/core/theme.dart';
import 'package:directo/data/api_client.dart';
import 'package:directo/data/auth_service.dart';
import 'package:directo/data/device_session.dart';
import 'package:directo/data/order_sync.dart';
import 'package:directo/data/providers.dart';
import 'package:directo/domain/order.dart';
import 'package:directo/domain/refund.dart';
import 'package:directo/ui/widgets/device_session_widgets.dart';
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('MeInfo.parse', () {
    test('owner with memberships, accountId, storeIds', () {
      final me = MeInfo.parse({
        'uid': 'u1',
        'role': 'owner',
        'accountId': 'acc-a',
        'memberships': ['acc-a', 'acc-b'],
        'storeIds': ['s1', 's2'],
      });
      expect(me.uid, 'u1');
      expect(me.isAccountWide, isTrue);
      expect(me.isStaff, isFalse);
      expect(me.candidates.map((c) => c.accountId), ['acc-a', 'acc-b']);
      expect(me.locationId, isNull);
      expect(me.storeIds, ['s1', 's2']);
    });

    test('staff locked to one location, object memberships', () {
      final me = MeInfo.parse({
        'uid': 'u2',
        'role': 'staff',
        'memberships': [
          {'accountId': 'acc-a', 'name': 'Bougival'},
        ],
        'locationId': 'loc-a',
      });
      expect(me.isStaff, isTrue);
      expect(me.locationId, 'loc-a');
      expect(me.candidates.single.label, 'Bougival');
    });

    test('minimal payload + dedupe + accountId included', () {
      final me = MeInfo.parse({
        'uid': 'u3',
        'role': 'admin',
        'accountId': 'acc-x',
        'memberships': ['acc-y', 'acc-y', ''],
      });
      expect(me.candidates.map((c) => c.accountId), ['acc-x', 'acc-y']);
      expect(() => MeInfo.parse('nope'), throwsFormatException);
    });

    test('candidate label hides full id', () {
      expect(
        const AccountCandidate(accountId: 'acc-12345678').label,
        'Compte ••••5678',
      );
    });
  });

  group('selection resolution', () {
    final me = MeInfo.parse({
      'uid': 'u1',
      'role': 'owner',
      'accountId': 'acc-a',
      'memberships': ['acc-a', 'acc-b'],
    });

    test('persisted candidate wins, stale persisted ignored', () {
      expect(resolveAccountSelection(me, persistedAccountId: 'acc-b'),
          'acc-b');
      expect(resolveAccountSelection(me, persistedAccountId: 'acc-gone'),
          'acc-a');
      expect(resolveAccountSelection(me), 'acc-a');
    });

    test('no candidates = no account', () {
      final empty = MeInfo.parse({'uid': 'u', 'role': 'staff'});
      expect(resolveAccountSelection(empty), isNull);
      expect(sessionBlocked(me: empty, location: null), isTrue);
    });

    test('staff lock must be in returned locations', () {
      final locations = DeviceLocation.parseList([
        {'id': 'loc-a', 'name': 'Bougival', 'storeIds': ['s1']},
      ]);
      expect(
        resolveLocationSelection(locations, lockedLocationId: 'loc-a')?.id,
        'loc-a',
      );
      // Locked location not returned: blocked, never offered another.
      expect(
        resolveLocationSelection(locations, lockedLocationId: 'loc-other'),
        isNull,
      );
      expect(
        resolveLocationSelection(const [], lockedLocationId: 'loc-a'),
        isNull,
      );
    });

    test('persisted location per account, else first', () {
      final locations = DeviceLocation.parseList({
        'locations': [
          {'id': 'loc-a', 'name': 'A'},
          {'id': 'loc-b', 'name': 'B'},
        ],
      });
      expect(
        resolveLocationSelection(locations, persistedLocationId: 'loc-b')?.id,
        'loc-b',
      );
      expect(
        resolveLocationSelection(locations, persistedLocationId: 'loc-gone')
            ?.id,
        'loc-a',
      );
    });

    test('staff without location blocked, owner account-wide', () {
      final staff = MeInfo.parse({'uid': 'u', 'role': 'staff',
        'memberships': ['acc-a']});
      final owner = MeInfo.parse({'uid': 'u', 'role': 'owner',
        'memberships': ['acc-a']});
      expect(sessionBlocked(me: staff, location: null), isTrue);
      expect(sessionBlocked(me: owner, location: null), isFalse);
      expect(
        sessionBlocked(
          me: staff,
          location: const DeviceLocation(id: 'l', name: 'L'),
        ),
        isFalse,
      );
    });
  });

  group('X-Directo-Account header injection', () {
    late List<http.BaseRequest> requests;
    late DirectoApiClient api;

    setUp(() {
      requests = [];
      api = DirectoApiClient(
        baseUrl: 'https://example.test',
        selectedAccountId: 'acc-a',
        tokenProvider: () async => 'tok',
        client: MockClient((request) async {
          requests.add(request);
          final path = request.url.path;
          if (path == '/me') {
            return http.Response(
              jsonEncode({'uid': 'u1', 'role': 'owner',
                'memberships': ['acc-a']}),
              200,
            );
          }
          if (path == '/devices/locations') {
            return http.Response(
              jsonEncode([
                {'id': 'loc-a', 'name': 'Bougival', 'storeIds': []}
              ]),
              200,
            );
          }
          if (path == '/orders/changes') {
            return http.Response(
              jsonEncode({'cursor': 'c1', 'reset': true,
                'ids': [], 'orders': []}),
              200,
            );
          }
          if (path == '/orders/stream') {
            return http.Response('event: sync\ndata: {}\n\n', 200,
                headers: {'content-type': 'text/event-stream'});
          }
          if (path.endsWith('/menu')) return http.Response('[]', 200);
          if (path == '/orders/list') return http.Response('[]', 200);
          return http.Response('{}', 200);
        }),
      );
    });

    test('every method sends the header, incl. SSE and actions', () async {
      await api.fetchMe();
      await api.fetchLocations();
      await api.fetchOrders();
      await api.fetchOrderChanges();
      await api.acceptOrder('o1', 10);
      await api.fetchMenu('acc-a', 'brand-1');
      await api.sendHeartbeat(
        installationId: generateInstallationId(),
        locationId: 'loc-a',
        printer: PrinterStatus.offline,
      );
      final event = await api.openOrderStream().first;
      expect(event.isSync, isTrue);
      expect(requests.length, 8);
      for (final request in requests) {
        expect(request.headers['X-Directo-Account'], 'acc-a',
            reason: request.url.path);
        expect(request.headers['Authorization'], 'Bearer tok');
      }
      final heartbeat = requests
          .firstWhere((r) => r.url.path == '/devices/heartbeat')
          as http.Request;
      final body = jsonDecode(heartbeat.body) as Map<String, dynamic>;
      expect(body.keys,
          containsAll(['installationId', 'locationId', 'version', 'printer']));
      expect(body['locationId'], 'loc-a');
      expect(body['version'], '2.3.0');
      expect(body['printer'], 'offline');
      expect(isValidInstallationId(body['installationId'] as String), isTrue);
    });

    test('candidate override + omitAccount + no selection', () async {
      await api.fetchLocations(accountOverride: 'acc-b');
      expect(requests.last.headers['X-Directo-Account'], 'acc-b');
      await api.fetchMe(omitAccount: true);
      expect(requests.last.headers.containsKey('X-Directo-Account'), isFalse);

      final bare = DirectoApiClient(
        baseUrl: 'https://example.test',
        tokenProvider: () async => 'tok',
        client: MockClient((request) async {
          requests.add(request);
          return http.Response('[]', 200);
        }),
      );
      await bare.fetchOrders();
      expect(requests.last.headers.containsKey('X-Directo-Account'), isFalse);
    });

    test('403 is final: no token refresh, no sign-out, no retry', () async {
      var refreshes = 0;
      var signOuts = 0;
      var calls = 0;
      final forbidden = DirectoApiClient(
        baseUrl: 'https://example.test',
        selectedAccountId: 'acc-revoked',
        tokenProvider: () async => 'tok',
        tokenRefresher: () async {
          refreshes++;
          return 'fresh';
        },
        onUnauthorized: () async => signOuts++,
        client: MockClient((request) async {
          calls++;
          return http.Response(jsonEncode({'message': 'forbidden'}), 403);
        }),
      );
      await expectLater(
        forbidden.fetchLocations(accountOverride: 'acc-revoked'),
        throwsA(isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 403)),
      );
      expect(calls, 1);
      expect(refreshes, 0);
      expect(signOuts, 0);
    });
  });

  group('heartbeat', () {
    test('payload shape + version', () {
      final payload = heartbeatPayload(
        installationId: 'id-1',
        locationId: 'loc-a',
        printer: PrinterStatus.unknown,
      );
      expect(payload, {
        'installationId': 'id-1',
        'locationId': 'loc-a',
        'version': '2.3.0',
        'printer': 'unknown',
      });
      expect(heartbeatInterval, const Duration(seconds: 90));
    });

    test('immediate + periodic + stop', () async {
      var sends = 0;
      final service = HeartbeatService(
        send: () async {
          sends++;
          return true;
        },
        interval: const Duration(milliseconds: 30),
      );
      service.start();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(sends, 1); // immediate
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(sends, greaterThanOrEqualTo(3)); // periodic
      service.stop();
      final stoppedAt = sends;
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(sends, stoppedAt);
      service.notifyChanged(); // stopped: no-op
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(sends, stoppedAt);
    });

    test('changes during a send coalesce to one follow-up', () async {
      var sends = 0;
      final gate = Completer<void>();
      final service = HeartbeatService(
        send: () async {
          sends++;
          if (sends == 1) await gate.future;
          return true;
        },
        interval: const Duration(seconds: 90),
      );
      service.start();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      service.notifyChanged();
      service.notifyChanged();
      service.notifyChanged();
      gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(sends, 2);
      service.stop();
    });

    test('send failure is swallowed, next tick retries', () async {
      var sends = 0;
      final service = HeartbeatService(
        send: () async {
          sends++;
          if (sends == 1) throw StateError('offline');
          return true;
        },
        interval: const Duration(milliseconds: 25),
      );
      service.start();
      await Future<void>.delayed(const Duration(milliseconds: 70));
      expect(sends, greaterThanOrEqualTo(2));
      service.stop();
    });

    test('installation id is a persistent UUID v4', () async {
      SharedPreferences.setMockInitialValues({});
      final store = InstallationIdStore();
      final first = await store.loadOrCreate();
      final second = await store.loadOrCreate();
      expect(first, second);
      expect(isValidInstallationId(first), isTrue);
      expect(isValidInstallationId('not-a-uuid'), isFalse);
      expect(isValidInstallationId(null), isFalse);
    });
  });

  group('printer status mapping', () {
    test('unknown / offline / online', () {
      expect(
        resolvePrinterStatus(hasPrinter: false, probeReachable: true),
        PrinterStatus.unknown,
      );
      expect(resolvePrinterStatus(hasPrinter: true), PrinterStatus.unknown);
      expect(
        resolvePrinterStatus(hasPrinter: true, probeReachable: false),
        PrinterStatus.offline,
      );
      expect(
        resolvePrinterStatus(hasPrinter: true, lastPrintSucceeded: false),
        PrinterStatus.offline,
      );
      expect(
        resolvePrinterStatus(hasPrinter: true, probeReachable: true),
        PrinterStatus.online,
      );
      expect(
        resolvePrinterStatus(hasPrinter: true, lastPrintSucceeded: true),
        PrinterStatus.online,
      );
      expect(PrinterStatus.offline.label, 'Imprimante hors ligne');
      expect(PrinterStatus.offline.apiValue, 'offline');
    });
  });

  group('duplicate-print guard', () {
    test('persisted per account, pruned after 7 days', () async {
      SharedPreferences.setMockInitialValues({});
      final store = PrintedOrdersStore('acc-a');
      final now = DateTime(2026, 12, 30, 14, 32);
      await store.save({'o1': now});
      expect((await store.load())['o1'], now);
      // Another account scope sees nothing.
      expect(await PrintedOrdersStore('acc-b').load(), isEmpty);
      // Old entries prune on decode.
      final decoded = PrintedOrdersStore.decode(
        jsonEncode({
          'old': now.subtract(const Duration(days: 8)).toIso8601String(),
          'fresh': now.toIso8601String(),
        }),
        now: now,
      );
      expect(decoded.keys, ['fresh']);
      expect(PrintedOrdersStore.decode('garbage'), isEmpty);
    });

    test('in-flight guard + confirmation copy', () {
      final guard = PrintGuard();
      expect(guard.tryAcquire('o1'), isTrue);
      expect(guard.tryAcquire('o1'), isFalse); // double-tap
      expect(guard.tryAcquire('o2'), isTrue);
      guard.release('o1');
      expect(guard.tryAcquire('o1'), isTrue);
      expect(
        alreadyPrintedMessage(DateTime(2026, 12, 30, 9, 5)),
        'Déjà imprimé à 09:05 — Réimprimer ?',
      );
    });
  });

  group('session wiring (fake backend)', () {
    test('bootstrap, switch clears cache + closes stream, 403 reverts',
        () async {
      final api = _FakeApi(
        me: MeInfo.parse({
          'uid': 'u1',
          'role': 'owner',
          'accountId': 'acc-a',
          'memberships': ['acc-a', 'acc-b', 'acc-revoked'],
        }),
        locationsByAccount: {
          'acc-a': [const DeviceLocation(id: 'loc-a', name: 'Bougival')],
          'acc-b': [const DeviceLocation(id: 'loc-b', name: 'Lyon 7e')],
        },
      );
      final container = _container(api);
      addTearDown(container.dispose);
      await _settle();

      final session = container.read(deviceSessionProvider);
      expect(session.phase, DeviceSessionPhase.ready);
      expect(session.selectedAccountId, 'acc-a');
      expect(session.selectedLocation?.id, 'loc-a');
      expect(session.canSwitchAccount, isTrue);
      expect(api.heartbeats, isNotEmpty);
      expect(api.heartbeats.last.locationId, 'loc-a');
      expect(api.heartbeats.last.printer, PrinterStatus.unknown);

      // Orders synced + cached under acc-a, stream open.
      expect(container.read(ordersProvider).orders.single.id, 'o1');
      expect(api.streamListens, greaterThanOrEqualTo(1));
      final prefs = await SharedPreferences.getInstance();
      final scopeA = OrderWindowCache.scopeFor(
        uid: 'u1',
        accountId: 'acc-a',
        baseUrl: 'https://example.test',
      );
      expect(prefs.getString('directo.orderWindow.$scopeA'), isNotNull);
      final cancelsBefore = api.streamCancels;

      final error = await container
          .read(deviceSessionProvider.notifier)
          .switchAccount('acc-b');
      await _settle();
      expect(error, isNull);
      final switched = container.read(deviceSessionProvider);
      expect(switched.selectedAccountId, 'acc-b');
      expect(switched.selectedLocation?.id, 'loc-b');
      expect(container.read(settingsProvider).accountId, 'acc-b');
      expect(container.read(settingsProvider).activeLocation, 'Lyon 7e');
      // Old stream closed, old cache cleared, heartbeat moved.
      expect(api.streamCancels, greaterThan(cancelsBefore));
      expect(prefs.getString('directo.orderWindow.$scopeA'), isNull);
      expect(api.heartbeats.last.locationId, 'loc-b');
      // Persisted per user.
      expect(prefs.getString('directo.account.u1'), 'acc-b');

      // Revoked candidate: 403 reverts, session untouched.
      final cancelsAfterSwitch = api.streamCancels;
      final refused = await container
          .read(deviceSessionProvider.notifier)
          .switchAccount('acc-revoked');
      await _settle();
      expect(refused, contains('Accès refusé'));
      expect(refused, contains('inchangé'));
      expect(container.read(deviceSessionProvider).selectedAccountId, 'acc-b');
      expect(container.read(settingsProvider).accountId, 'acc-b');
      expect(api.streamCancels, cancelsAfterSwitch);
    });

    test('staff isolation: one locked location, others refused', () async {
      final api = _FakeApi(
        me: MeInfo.parse({
          'uid': 'u1',
          'role': 'staff',
          'memberships': ['acc-a'],
          'locationId': 'loc-a',
        }),
        locationsByAccount: {
          'acc-a': [const DeviceLocation(id: 'loc-a', name: 'Bougival')],
        },
      );
      final container = _container(api);
      addTearDown(container.dispose);
      await _settle();

      final session = container.read(deviceSessionProvider);
      expect(session.phase, DeviceSessionPhase.ready);
      expect(session.locations.length, 1);
      expect(session.locationLocked, isTrue);
      expect(session.canSwitchAccount, isFalse);
      // Client must not offer/accept another location.
      container
          .read(deviceSessionProvider.notifier)
          .selectLocation(const DeviceLocation(id: 'loc-x', name: 'X'));
      expect(
        container.read(deviceSessionProvider).selectedLocation?.id,
        'loc-a',
      );
    });

    test('staff without location is blocked', () async {
      final api = _FakeApi(
        me: MeInfo.parse({
          'uid': 'u1',
          'role': 'staff',
          'memberships': ['acc-a'],
        }),
        locationsByAccount: {'acc-a': const []},
      );
      final container = _container(api);
      addTearDown(container.dispose);
      await _settle();
      final session = container.read(deviceSessionProvider);
      expect(session.phase, DeviceSessionPhase.blocked);
      expect(session.error, contains('Aucun établissement'));
      expect(api.heartbeats, isEmpty);
    });

    test('/me 404 = legacy manual account flow', () async {
      final api = _FakeApi(meError: const ApiException('not found',
          statusCode: 404));
      final container = _container(api);
      addTearDown(container.dispose);
      await _settle();
      final session = container.read(deviceSessionProvider);
      expect(session.phase, DeviceSessionPhase.legacy);
      expect(session.selectedAccountId, 'acc-a'); // manual id kept
      expect(api.heartbeats, isEmpty);
    });
  });

  group('widgets', () {
    testWidgets('locked location + account selector + printer pill',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: DirectoTheme.light,
          home: Scaffold(
            body: Row(children: [
              LocationSelector(
                locations: const [
                  DeviceLocation(id: 'loc-a', name: 'Bougival')
                ],
                selected: const DeviceLocation(id: 'loc-a', name: 'Bougival'),
                locked: true,
                fallbackLabel: 'Bougival',
                onSelected: (_) {},
              ),
              AccountSelector(
                candidates: const [
                  AccountCandidate(accountId: 'acc-a', name: 'Bougival'),
                  AccountCandidate(accountId: 'acc-b', name: 'Lyon 7e'),
                ],
                selectedAccountId: 'acc-a',
                onSelected: (_) {},
              ),
              PrinterStatusPill(
                status: PrinterStatus.offline,
                hasPrinter: true,
              ),
            ]),
          ),
        ),
      );
      expect(find.text('Bougival'), findsWidgets);
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);
      expect(find.text('Imprimante hors ligne'), findsOneWidget);
      // Locked: tapping opens no menu with other locations.
      await tester.tap(find.text('Bougival').first);
      await tester.pumpAndSettle();
      expect(find.text('Lyon 7e'), findsNothing);
    });
  });
}

Future<void> _settle() async {
  for (var i = 0; i < 6; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

ProviderContainer _container(_FakeApi api) {
  SharedPreferences.setMockInitialValues({
    'directo.demoMode': false,
    'directo.accountId': 'acc-a',
    'directo.baseUrl': 'https://example.test',
  });
  final container = ProviderContainer(overrides: [
    authServiceProvider.overrideWithValue(_FakeAuth()),
    apiClientProvider.overrideWithValue(api),
  ]);
  // Register listeners before the async settings load flips
  // demo -> live.
  container.read(settingsProvider);
  container.read(ordersProvider);
  container.read(deviceSessionProvider);
  return container;
}

class _FakeUser implements User {
  @override
  String get uid => 'u1';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuth extends AuthService {
  @override
  User? get currentUser => _FakeUser();

  @override
  Stream<User?> authStateChanges() => Stream<User?>.value(_FakeUser());

  @override
  Future<String?> idToken({bool forceRefresh = false}) async => 'tok';
}

class _Heartbeat {
  _Heartbeat(this.locationId, this.printer, this.installationId);
  final String locationId;
  final PrinterStatus printer;
  final String installationId;
}

class _FakeApi extends DirectoApiClient {
  _FakeApi({this.me, this.meError, this.locationsByAccount = const {}})
      : super(baseUrl: 'https://example.test');

  final MeInfo? me;
  final ApiException? meError;
  final Map<String, List<DeviceLocation>> locationsByAccount;
  final List<_Heartbeat> heartbeats = [];
  int streamListens = 0;
  int streamCancels = 0;
  final StreamController<SseEvent> _stream =
      StreamController<SseEvent>.broadcast();

  @override
  Future<MeInfo> fetchMe({String? accountOverride, bool omitAccount = false}) async {
    if (meError != null) throw meError!;
    return me!;
  }

  @override
  Future<List<DeviceLocation>> fetchLocations(
      {String? accountOverride}) async {
    final locations = locationsByAccount[accountOverride];
    if (locations == null) {
      throw const ApiException('forbidden', statusCode: 403);
    }
    return locations;
  }

  @override
  Future<void> sendHeartbeat({
    required String installationId,
    required String locationId,
    required PrinterStatus printer,
    String version = directoAppVersion,
    String? accountOverride,
  }) async {
    heartbeats.add(_Heartbeat(locationId, printer, installationId));
  }

  @override
  Stream<SseEvent> openOrderStream() {
    late StreamController<SseEvent> controller;
    controller = StreamController<SseEvent>(
      onListen: () {
        streamListens++;
        _stream.stream.listen(controller.add);
      },
      onCancel: () {
        streamCancels++;
      },
    );
    return controller.stream;
  }

  @override
  Future<OrderChanges> fetchOrderChanges({String? since}) async {
    return OrderChanges(
      cursor: 'c1',
      reset: true,
      ids: const ['o1'],
      rawOrders: [
        {
          'id': 'o1',
          'provider': 'uber',
          'canonicalStatus': 'received',
          'displayId': 'O1',
          'customerName': 'Client',
          'totalCents': 1200,
          'createdAt': '2026-12-30T10:00:00Z',
          'items': [
            {'name': 'Burger', 'qty': 1, 'unitPriceCents': 1200}
          ],
        }
      ],
    );
  }

  @override
  Future<List<Brand>> fetchBrands({String? accountId}) async => const [];

  @override
  Future<List<MenuItem>> fetchMenu(String accountId, String brandId) async =>
      const [];

  @override
  Future<List<Refund>> fetchRefunds() async => const [];
}
