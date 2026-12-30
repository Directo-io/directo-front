/// HTTP client for the Directo backend (DirectoBack).
///
/// Auth is a Firebase ID token sent as `Authorization: Bearer …`.
/// Parsing is deliberately flexible: the backend payloads evolved
/// across provider integrations, so field aliases (id/_id,
/// totalCents/total in euros, customer{name}/customerName, …) are
/// all accepted. Unknown shapes degrade to safe defaults instead of
/// throwing, because a kitchen tablet must never blank out over one
/// malformed order.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/order.dart';
import '../domain/refund.dart';
import 'device_session.dart';
import 'order_sync.dart';

/// A failed Directo API call. [message] is safe to show in the UI
/// (French where we generate it ourselves).
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.retryAfter});

  final String message;

  /// HTTP status when the server answered; null on network/timeout.
  final int? statusCode;

  /// Retry-After on 429/503: caller must not retry before this.
  /// Session/login is preserved on 503 (TABLET_STREAM.md).
  final Duration? retryAfter;

  @override
  String toString() => statusCode == null
      ? 'ApiException: $message'
      : 'ApiException($statusCode): $message';
}

class DirectoApiClient {
  DirectoApiClient({
    required String baseUrl,
    Future<String?> Function()? tokenProvider,
    Future<String?> Function()? tokenRefresher,
    Future<void> Function()? onUnauthorized,
    String? selectedAccountId,
    http.Client? client,
  })  : _baseUrl = _stripTrailingSlash(baseUrl.trim()),
        _tokenProvider = tokenProvider,
        _tokenRefresher = tokenRefresher,
        _onUnauthorized = onUnauthorized,
        _selectedAccountId = selectedAccountId?.trim(),
        _client = client ?? http.Client();

  final String _baseUrl;

  /// Supplies a fresh Firebase ID token per request (auto-refresh
  /// via FirebaseAuth getIdToken). Null = unauthenticated.
  final Future<String?> Function()? _tokenProvider;

  /// Force-refresh the Firebase ID token after a 401 (once).
  final Future<String?> Function()? _tokenRefresher;

  /// Called when a 401 survives one forced token refresh
  /// (revoked token / missing membership): sign out to login.
  final Future<void> Function()? _onUnauthorized;

  /// Account selected from GET /me memberships (or the legacy
  /// manual accountId). Sent as X-Directo-Account on EVERY
  /// request — orders, stream, changes, menu, actions, devices —
  /// when non-empty (DirectoBack 140fa9c). A per-request override
  /// validates a switch candidate before it is committed.
  final String? _selectedAccountId;
  final http.Client _client;

  /// Every request is capped: a hung socket must not stall sync.
  static const Duration _timeout = Duration(seconds: 8);

  static String _stripTrailingSlash(String url) =>
      url.endsWith('/') ? url.substring(0, url.length - 1) : url;

  /// Sandbox backend is exposed through an ngrok tunnel; without
  /// this header ngrok serves an HTML browser-warning page instead
  /// of JSON. Only sent to ngrok hosts, never to production.
  bool get _isNgrokTunnel {
    final host = Uri.tryParse(_baseUrl)?.host ?? '';
    return host.endsWith('.ngrok-free.dev') ||
        host.endsWith('.ngrok-free.app') ||
        host.endsWith('.ngrok.io') ||
        host.endsWith('.ngrok.app');
  }

  String? _accountHeader({String? accountOverride, bool omitAccount = false}) {
    if (omitAccount) return null;
    final account = (accountOverride ?? _selectedAccountId)?.trim() ?? '';
    return account.isEmpty ? null : account;
  }

  Future<Map<String, String>> _headers({
    String? tokenOverride,
    String? accountOverride,
    bool omitAccount = false,
  }) async {
    final token = tokenOverride ?? await _tokenProvider?.call();
    final account =
        _accountHeader(accountOverride: accountOverride, omitAccount: omitAccount);
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (_isNgrokTunnel) 'ngrok-skip-browser-warning': '1',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      if (account != null) 'X-Directo-Account': account,
    };
  }

  Future<Map<String, String>> _streamHeaders({
    String? tokenOverride,
    String? accountOverride,
    bool omitAccount = false,
  }) async {
    final token = tokenOverride ?? await _tokenProvider?.call();
    final account =
        _accountHeader(accountOverride: accountOverride, omitAccount: omitAccount);
    return {
      'Accept': 'text/event-stream',
      'Cache-Control': 'no-cache',
      if (_isNgrokTunnel) 'ngrok-skip-browser-warning': '1',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      if (account != null) 'X-Directo-Account': account,
    };
  }

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  // ------------------------------------------------------------------
  // Device session (/me, locations, heartbeat — 140fa9c)
  // ------------------------------------------------------------------

  /// GET /me — {uid, role, accountId?, memberships?[] candidate
  /// ids, locationId?, storeIds?[]}. 404 = older deployment:
  /// caller falls back to the legacy manual accountId flow.
  /// [omitAccount] re-reads /me without a possibly-revoked
  /// persisted selection (one bounded recovery, never a loop).
  Future<MeInfo> fetchMe({String? accountOverride, bool omitAccount = false}) async {
    final decoded = await _send(
      (headers) => _client.get(_uri('/me'), headers: headers),
      accountOverride: accountOverride,
      omitAccount: omitAccount,
    );
    try {
      return MeInfo.parse(decoded);
    } on FormatException {
      throw ApiException('Réponse serveur inattendue (session)');
    }
  }

  /// GET /devices/locations — [{id, name, storeIds[]}] for the
  /// selected account. Staff receive only their location.
  /// [accountOverride] validates a switch candidate: a revoked
  /// candidate answers 403 and the current session is untouched.
  Future<List<DeviceLocation>> fetchLocations({String? accountOverride}) async {
    final decoded = await _send(
      (headers) => _client.get(_uri('/devices/locations'), headers: headers),
      accountOverride: accountOverride,
    );
    try {
      return DeviceLocation.parseList(decoded);
    } on FormatException {
      throw ApiException('Réponse serveur inattendue (établissements)');
    }
  }

  /// POST /devices/heartbeat {installationId, locationId,
  /// version, printer: online|offline|unknown}. Sent every 90s
  /// while live + on printer/location/account change; the
  /// server coalesces writes at 55s.
  Future<void> sendHeartbeat({
    required String installationId,
    required String locationId,
    required PrinterStatus printer,
    String version = directoAppVersion,
    String? accountOverride,
  }) async {
    await _send(
      (headers) => _client.post(
        _uri('/devices/heartbeat'),
        headers: headers,
        body: jsonEncode(heartbeatPayload(
          installationId: installationId,
          locationId: locationId,
          printer: printer,
          version: version,
        )),
      ),
      accountOverride: accountOverride,
    );
  }

  // ------------------------------------------------------------------
  // Orders
  // ------------------------------------------------------------------

  /// GET /orders/list?limit= — OpenAPI (DirectoBack de40d6c):
  /// bare array, newest first, limit 1..200 (default 100).
  /// accountId query is admin-only; owner/staff are tenant-scoped
  /// by token, so the tablet never sends it.
  Future<List<KitchenOrder>> fetchOrders({int limit = 100}) async {
    final decoded = await _send((headers) => _client.get(
          _uri('/orders/list?limit=${limit.clamp(1, 200)}'),
          headers: headers,
        ));
    final List<dynamic> rawList;
    if (decoded is List) {
      rawList = decoded;
    } else if (decoded is Map && decoded['orders'] is List) {
      rawList = decoded['orders'] as List<dynamic>;
    } else {
      throw ApiException(
          'Réponse serveur inattendue (liste des commandes)');
    }
    return rawList
        .whereType<Map<dynamic, dynamic>>()
        .map((raw) => parseOrder(raw.cast<String, dynamic>()))
        .toList();
  }

  /// GET /orders/changes?since=CURSOR — incremental window sync
  /// (TABLET_STREAM.md). 404 = older deployment: caller falls
  /// back to legacy [fetchOrders]. 429/503 carry Retry-After.
  Future<OrderChanges> fetchOrderChanges({String? since}) async {
    final path = since == null || since.isEmpty
        ? '/orders/changes'
        : '/orders/changes?since=${Uri.encodeQueryComponent(since)}';
    final decoded = await _send(
        (headers) => _client.get(_uri(path), headers: headers));
    try {
      return OrderChanges.parse(decoded);
    } on FormatException {
      throw ApiException('Réponse serveur inattendue (synchronisation)');
    }
  }

  /// GET /orders/stream — SSE sync signals (no order records).
  /// Streaming client, no whole-response buffering, no short
  /// request deadline on the body; fresh token per connection.
  /// Throws [ApiException] on non-200 (404 legacy, 429/503 with
  /// Retry-After, 401 after one forced refresh + sign-out).
  /// Cancelling the subscription closes the connection.
  Stream<SseEvent> openOrderStream() async* {
    var response = await _sendStream();
    if (response.statusCode == 401) {
      final fresh = await _tokenRefresher?.call();
      if (fresh != null && fresh.isNotEmpty) {
        response = await _sendStream(tokenOverride: fresh);
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final body = await response.stream
          .transform(utf8.decoder)
          .join()
          .timeout(_timeout, onTimeout: () => '');
      dynamic decoded;
      try {
        decoded = body.trim().isEmpty ? null : jsonDecode(body);
      } on FormatException {
        decoded = null;
      }
      if (response.statusCode == 401) await _onUnauthorized?.call();
      throw ApiException(
        _errorMessage(decoded) ??
            'Flux de commandes indisponible (${response.statusCode})',
        statusCode: response.statusCode,
        retryAfter: parseRetryAfter(response.headers['retry-after']),
      );
    }
    final parser = SseParser();
    await for (final line in response.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())) {
      final event = parser.addLine(line);
      if (event != null) yield event;
    }
  }

  Future<http.StreamedResponse> _sendStream({String? tokenOverride}) async {
    final request = http.Request('GET', _uri('/orders/stream'))
      ..headers.addAll(await _streamHeaders(tokenOverride: tokenOverride));
    try {
      // Deadline covers connect + headers only, never the body.
      return await _client.send(request).timeout(_timeout);
    } on TimeoutException {
      throw ApiException('Le serveur ne répond pas (délai dépassé)');
    } on http.ClientException catch (e) {
      throw ApiException('Connexion impossible : ${e.message}');
    }
  }

  /// POST /orders/:id/accept — verified body {prepTimeSeconds}
  /// (DirectoBack schema; prepMinutes was silently ignored).
  Future<void> acceptOrder(String id, int prepMinutes) async {
    await _send((headers) => _client.post(
          _uri('/orders/${Uri.encodeComponent(id)}/accept'),
          headers: headers,
          body: jsonEncode({'prepTimeSeconds': prepMinutes * 60}),
        ));
  }

  /// GET /orders/:id — verified tenant-scoped order detail.
  Future<KitchenOrder> fetchOrder(String id) async {
    final decoded = await _send((headers) => _client.get(
          _uri('/orders/${Uri.encodeComponent(id)}'),
          headers: headers,
        ));
    if (decoded is Map) {
      return parseOrder(decoded.cast<String, dynamic>());
    }
    throw ApiException('Réponse serveur inattendue (commande)');
  }

  /// POST /orders/:id/reject with {reason}.
  Future<void> rejectOrder(String id, String reason) async {
    await _send((headers) => _client.post(
          _uri('/orders/${Uri.encodeComponent(id)}/reject'),
          headers: headers,
          body: jsonEncode({'reason': reason}),
        ));
  }

  /// POST /orders/:id/confirm.
  Future<void> confirmOrder(String id) async {
    await _send((headers) => _client.post(
          _uri('/orders/${Uri.encodeComponent(id)}/confirm'),
          headers: headers,
          body: jsonEncode(const <String, dynamic>{}),
        ));
  }

  /// POST /orders/:id/ready.
  Future<void> readyOrder(String id) async {
    await _send((headers) => _client.post(
          _uri('/orders/${Uri.encodeComponent(id)}/ready'),
          headers: headers,
          body: jsonEncode(const <String, dynamic>{}),
        ));
  }

  /// Cancel an already-accepted order (rupture, erreur…).
  /// POST /orders/:id/cancel with {reason} (DirectoBack).
  Future<void> cancelOrder(String id, String reason) async {
    await _send((headers) => _client.post(
          _uri('/orders/${Uri.encodeComponent(id)}/cancel'),
          headers: headers,
          body: jsonEncode({'reason': reason}),
        ));
  }

  /// Deliveroo prep stage update (rider timing).
  /// POST /orders/:id/prep-stage with {stage: PrepStage.apiValue}.
  Future<void> setPrepStage(String id, PrepStage stage, {int? delay}) async {
    await _send((headers) => _client.post(
          _uri('/orders/${Uri.encodeComponent(id)}/prep-stage'),
          headers: headers,
          body: jsonEncode(
              {'stage': stage.apiValue, if (delay != null) 'delay': delay}),
        ));
  }

  /// Deliveroo sync acknowledgement — NOT a status refresh.
  /// Verified: POST /orders/:id/sync-status
  /// {status: succeeded|failed, reason?, notes?} tells Deliveroo
  /// the POS synced the order. Refresh uses [fetchOrder].
  Future<void> sendSyncStatus(String id,
      {bool succeeded = true,
      String? reason,
      String? notes,
      bool emptyBody = false}) async {
    await _send((headers) => _client.post(
          _uri('/orders/${Uri.encodeComponent(id)}/sync-status'),
          headers: headers,
          // Always a JSON body ({} minimum), never empty.
          body: jsonEncode(emptyBody
              ? const <String, dynamic>{}
              : {
                  'status': succeeded ? 'succeeded' : 'failed',
                  if (reason != null) 'reason': reason,
                  if (notes != null) 'notes': notes,
                }),
        ));
  }

  // NOTE: POST /uber/stores/sync-orders is platform-admin only
  // (Astra, agent-chat) — deliberately NOT called from the
  // restaurant tablet. Commandes Actualiser refetches the list.

  /// Mark an order handed to the courier.
  /// Deliveroo: verified prep-stage {stage: collected} maps the
  /// canonical order to picked_up. Uber: no handoff route yet —
  /// ASSUMED POST /orders/:id/picked-up (404 tolerated by caller).
  Future<void> handoffOrder(String id, {Provider? provider}) async {
    if (provider == Provider.deliveroo) {
      await _send((headers) => _client.post(
            _uri('/orders/${Uri.encodeComponent(id)}/prep-stage'),
            headers: headers,
            body: jsonEncode({'stage': 'collected'}),
          ));
      return;
    }
    await _send((headers) => _client.post(
          _uri('/orders/${Uri.encodeComponent(id)}/picked-up'),
          headers: headers,
          body: jsonEncode(const <String, dynamic>{}),
        ));
  }

  // ------------------------------------------------------------------
  // Menu & store status
  // ------------------------------------------------------------------

  /// Brands + stores for the tablet.
  ///
  /// Verified DirectoBack (owner/admin): GET
  /// /owner/accounts/:accountId/brands and .../stores (OpenAPI
  /// Store: id/brandId/displayName/locationLabel/provider/
  /// status/integrationEnabled/connected; external provider ids
  /// are NOT exposed — flagged to Astra, owner pause needs them
  /// or an owner-scoped pause route). [accountId] is the account
  /// selected from GET /me memberships (legacy manual id on old
  /// deployments); X-Directo-Account rides along either way.
  /// Without accountId, falls back to ASSUMED GET /brands.
  Future<List<Brand>> fetchBrands({String? accountId}) async {
    final account = accountId?.trim() ?? '';
    if (account.isEmpty) return _fetchBrandsAssumed();
    final brandsRaw = await _send((headers) => _client.get(
          _uri('/owner/accounts/${Uri.encodeComponent(account)}/brands'),
          headers: headers,
        ));
    final storesRaw = await _send((headers) => _client.get(
          _uri('/owner/accounts/${Uri.encodeComponent(account)}/stores'),
          headers: headers,
        ));
    List<dynamic> listOf(dynamic v, String key) => v is List
        ? v
        : (v is Map && v[key] is List ? v[key] as List : []);
    final storesByBrand = <String, List<BrandStore>>{};
    for (final raw in listOf(storesRaw, 'stores').whereType<Map>()) {
      final s = raw.cast<String, dynamic>();
      final brandId = _string(s['brandId'])?.trim() ?? '';
      final storeId = _string(s['id'] ?? s['storeId'])?.trim() ?? '';
      if (brandId.isEmpty || storeId.isEmpty) continue;
      storesByBrand.putIfAbsent(brandId, () => []).add(BrandStore(
            storeId: storeId,
            provider: providerFromApi(_string(s['provider']) ?? ''),
            open: _openOf(s),
            offline: _offlineOf(s),
            externalId: _string(s['externalStoreId'] ?? s['externalId']),
          ));
    }
    return listOf(brandsRaw, 'brands')
        .whereType<Map>()
        .map((raw) {
          final b = raw.cast<String, dynamic>();
          final brand = parseBrand(b);
          return brand.copyWith(
            open: b['active'] is bool ? b['active'] as bool : brand.open,
            stores: storesByBrand[brand.id] ?? brand.stores,
          );
        })
        .where((brand) => brand.id.isNotEmpty)
        .toList();
  }

  /// ASSUMED GET /brands fallback (no accountId configured).
  Future<List<Brand>> _fetchBrandsAssumed() async {
    final decoded = await _send((headers) => _client.get(
          _uri('/brands'),
          headers: headers,
        ));
    final List<dynamic> rawList;
    if (decoded is List) {
      rawList = decoded;
    } else if (decoded is Map && decoded['brands'] is List) {
      rawList = decoded['brands'] as List<dynamic>;
    } else {
      throw ApiException('Réponse serveur inattendue (marques)');
    }
    return rawList
        .whereType<Map<dynamic, dynamic>>()
        .map((raw) => parseBrand(raw.cast<String, dynamic>()))
        .where((brand) => brand.id.isNotEmpty)
        .toList();
  }

  /// GET /owner/accounts/:accountId/orders — OpenAPI listOwnerOrders:
  /// returns a page object {orders, nextCursor} (unlike the bare
  /// array from GET /orders/list). Owner/admin only; optional
  /// brandId/storeId filters, limit default 50.
  Future<({List<KitchenOrder> orders, String? nextCursor})> fetchOwnerOrders(
    String accountId, {
    String? brandId,
    String? storeId,
    int limit = 50,
  }) async {
    final query = <String, String>{
      'limit': '$limit',
      if (brandId != null && brandId.isNotEmpty) 'brandId': brandId,
      if (storeId != null && storeId.isNotEmpty) 'storeId': storeId,
    };
    final qs = query.entries
        .map((e) =>
            '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
    final decoded = await _send((headers) => _client.get(
          _uri('/owner/accounts/${Uri.encodeComponent(accountId)}/orders?$qs'),
          headers: headers,
        ));
    if (decoded is Map && decoded['orders'] is List) {
      return (
        orders: (decoded['orders'] as List)
            .whereType<Map<dynamic, dynamic>>()
            .map((raw) => parseOrder(raw.cast<String, dynamic>()))
            .toList(),
        nextCursor: _string(decoded['nextCursor']),
      );
    }
    throw ApiException('Réponse serveur inattendue (historique)');
  }

  /// GET /owner/brands/:brandId/notifications — OpenAPI
  /// getNotifications: owner/admin, returns defaults if missing.
  /// Shape: {accountId, brandId, channels{email,inApp,push,sms,
  /// whatsapp}, events{...: bool}}.
  Future<Map<String, dynamic>> fetchNotificationSettings(String brandId) async {
    final decoded = await _send((headers) => _client.get(
          _uri('/owner/brands/${Uri.encodeComponent(brandId)}/notifications'),
          headers: headers,
        ));
    if (decoded is Map) return decoded.cast<String, dynamic>();
    throw ApiException('Réponse serveur inattendue (notifications)');
  }

  /// PUT /owner/brands/:brandId/notifications — OpenAPI
  /// updateNotifications: send all five channels on first write;
  /// supplied events replace the events map. Returns {updated}.
  Future<void> updateNotificationSettings(
    String brandId, {
    required Map<String, dynamic> channels,
    required Map<String, bool> events,
  }) async {
    await _send((headers) => _client.put(
          _uri('/owner/brands/${Uri.encodeComponent(brandId)}/notifications'),
          headers: headers,
          body: jsonEncode({'channels': channels, 'events': events}),
        ));
  }

  /// Pause/reopen one brand = fan-out to its stores.
  /// Uber stores with a known external id use the verified
  /// POST /uber/delivery/store/:id/update-store-status
  /// {status: ONLINE|PAUSED} — note DirectoBack currently gates
  /// /uber/* to platform admins, so owner tokens get 403 until
  /// Astra adds an owner-scoped pause route (pending).
  /// Deliveroo has no pause route yet. Stores without a verified
  /// route fall back to ASSUMED POST /brands/:id/pause {paused}.
  Future<void> setBrandPaused(String brandId, bool paused,
      {List<BrandStore> stores = const []}) async {
    var usedVerified = false;
    for (final store in stores) {
      if (store.provider == Provider.uberEats &&
          (store.externalId?.isNotEmpty ?? false)) {
        await setUberStoreStatus(store.externalId!, open: !paused);
        usedVerified = true;
      }
    }
    if (!usedVerified) {
      await _send((headers) => _client.post(
            _uri('/brands/${Uri.encodeComponent(brandId)}/pause'),
            headers: headers,
            body: jsonEncode({'paused': paused}),
          ));
    }
  }

  /// Verified Uber store pause (admin-gated today, see above).
  Future<void> setUberStoreStatus(String externalStoreId,
      {required bool open}) async {
    await _send((headers) => _client.post(
          _uri('/uber/delivery/store/'
              '${Uri.encodeComponent(externalStoreId)}/update-store-status'),
          headers: headers,
          body: jsonEncode({'status': open ? 'ONLINE' : 'PAUSED'}),
        ));
  }

  /// Open/pause ONE provider store. Uber + external id -> verified
  /// update-store-status; otherwise ASSUMED
  /// POST /stores/:storeId/status {open} (pending Astra).
  Future<void> setStoreOpen(String storeId, bool open,
      {BrandStore? store}) async {
    if (store != null &&
        store.provider == Provider.uberEats &&
        (store.externalId?.isNotEmpty ?? false)) {
      await setUberStoreStatus(store.externalId!, open: open);
      return;
    }
    await _send((headers) => _client.post(
          _uri('/stores/${Uri.encodeComponent(storeId)}/status'),
          headers: headers,
          body: jsonEncode({'open': open}),
        ));
  }

  /// GET /owner/accounts/{accountId}/menu?brandId= — Astra
  /// TABLET_MENU.md: bare array, opaque id, Options category,
  /// providerPrices/providerAvailability keyed uber|deliveroo;
  /// missing key = no listing. Foreign brand/account -> 403.
  Future<List<MenuItem>> fetchMenu(String accountId, String brandId) async {
    final decoded = await _send((headers) => _client.get(
          _uri('/owner/accounts/${Uri.encodeComponent(accountId)}/menu'
              '?brandId=${Uri.encodeQueryComponent(brandId)}'),
          headers: headers,
        ));
    if (decoded is! List) {
      throw ApiException('Réponse serveur inattendue (menu)');
    }
    return decoded
        .whereType<Map<dynamic, dynamic>>()
        .map((raw) => parseMenuItem(raw.cast<String, dynamic>()))
        .where((item) => item.id.isNotEmpty)
        .toList();
  }

  static MenuItem parseMenuItem(Map<String, dynamic> json) {
    Map<Provider, T> providerMap<T>(dynamic raw, T? Function(dynamic) parse) {
      final result = <Provider, T>{};
      if (raw is Map) {
        for (final entry in raw.entries) {
          final value = parse(entry.value);
          if (value != null) {
            result[providerFromApi(entry.key.toString())] = value;
          }
        }
      }
      return result;
    }

    return MenuItem(
      id: _string(json['id'])?.trim() ?? '',
      name: _string(json['name'])?.trim() ?? 'Produit',
      priceCents: _int(json['priceCents']) ?? 0,
      available: json['available'] == true,
      category: _string(json['category'])?.trim() ?? '',
      brandId: _string(json['brandId']),
      imageUrl: _string(json['imageUrl']),
      providerPrices: providerMap(json['providerPrices'], _int),
      providerAvailability:
          providerMap(json['providerAvailability'], _string),
    );
  }

  /// PATCH /menu/items/{opaqueId}/availability
  /// {available, scope: all|uber|deliveroo}. HTTP 200 can still
  /// carry success:false (unverified/hidden listing) — that is a
  /// failure, never shown as 86'd. Caller re-reads menu after
  /// success and on 409.
  Future<void> setMenuAvailability(
    String itemId,
    bool available, {
    String scope = 'all',
  }) async {
    final decoded = await _send((headers) => _client.patch(
          _uri('/menu/items/${Uri.encodeComponent(itemId)}/availability'),
          headers: headers,
          body: jsonEncode({'available': available, 'scope': scope}),
        ));
    if (decoded is Map && decoded['success'] == false) {
      throw ApiException(
        _errorMessage(decoded) ??
            'Disponibilité non confirmée par la plateforme.',
      );
    }
  }

  /// Legacy provider-wide pause. ASSUMED, pending Astra —
  /// prefer per-store pause.
  Future<void> setProviderOpen(Provider provider, bool open) async {
    await _send((headers) => _client.post(
          _uri('/stores/${provider.apiValue}/status'),
          headers: headers,
          body: jsonEncode({'open': open}),
        ));
  }

  /// Contest a refund/dispute (Historique).
  /// ASSUMED ENDPOINT: POST /orders/:id/dispute {reason}.
  Future<void> disputeOrder(String id, String reason) async {
    await _send((headers) => _client.post(
          _uri('/orders/${Uri.encodeComponent(id)}/dispute'),
          headers: headers,
          body: jsonEncode({'reason': reason}),
        ));
  }

  /// GET /refunds — platform refunds/adjustments for Historique.
  ///
  /// ASSUMED ENDPOINT (backend/Astra): bare list or {refunds:[...]},
  /// each {id, orderId, displayNumber, provider, brandName, brandId,
  /// reason, amountCents|amount, createdAt, source, status}.
  /// Caller degrades to an empty list when unavailable.
  Future<List<Refund>> fetchRefunds() async {
    final decoded = await _send((headers) => _client.get(
          _uri('/refunds'),
          headers: headers,
        ));
    final List<dynamic> rawList;
    if (decoded is List) {
      rawList = decoded;
    } else if (decoded is Map && decoded['refunds'] is List) {
      rawList = decoded['refunds'] as List<dynamic>;
    } else {
      throw ApiException('Réponse serveur inattendue (remboursements)');
    }
    return rawList
        .whereType<Map<dynamic, dynamic>>()
        .map((raw) => parseRefund(raw.cast<String, dynamic>()))
        .where((refund) => refund.id.isNotEmpty)
        .toList();
  }

  /// Parse one refund (flexible aliases). Public for tests.
  static Refund parseRefund(Map<String, dynamic> json) {
    final provider = providerFromApi(
      _string(json['provider'] ?? json['source_platform'] ?? json['channel']) ??
          '',
    );
    final orderId = _string(json['orderId'] ?? json['order_id'])?.trim() ?? '';
    return Refund(
      id: _string(json['id'] ?? json['_id'])?.trim() ?? '',
      orderId: orderId,
      displayNumber: _displayNumber(
        json['displayNumber'] ?? json['orderNumber'],
        fallbackId: orderId,
      ),
      provider: provider,
      brandName: _brandNameOf(json),
      brandId: _nestedId(json, 'brand', ['brandId', 'brand_id']),
      reason: _string(json['reason'] ?? json['motif'])?.trim() ??
          'Remboursement plateforme',
      amountCents: (_int(json['amountCents'] ?? json['refundCents']) ??
              _eurosToCents(json['amount']) ??
              0)
          .abs(),
      createdAt:
          _date(json['createdAt'] ?? json['date'] ?? json['refundedAt']) ??
              DateTime.now(),
      source: RefundSourceX.fromApi(_string(json['source']), provider),
      status: RefundStatusX.fromApi(_string(json['status'])),
      unread: json['unread'] == true,
    );
  }

  /// Review flywheel: happy customer -> Google review request,
  /// unhappy -> owner alert. ASSUMED ENDPOINT:
  /// POST /orders/:id/review-request {satisfied: bool}.
  Future<void> requestReview(String id, bool satisfied) async {
    await _send((headers) => _client.post(
          _uri('/orders/${Uri.encodeComponent(id)}/review-request'),
          headers: headers,
          body: jsonEncode({'satisfied': satisfied}),
        ));
  }

  // ------------------------------------------------------------------
  // Transport
  // ------------------------------------------------------------------

  /// Runs one request, translating transport/HTTP failures into
  /// [ApiException] and returning the decoded JSON body (or null
  /// for empty bodies).
  Future<dynamic> _send(
    Future<http.Response> Function(Map<String, String> headers) run, {
    String? accountOverride,
    bool omitAccount = false,
  }) async {
    var response = await _runOnce(run,
        accountOverride: accountOverride, omitAccount: omitAccount);
    if (response.statusCode == 401 && _tokenRefresher != null) {
      // TABLET_STREAM.md: refresh token once, then require login
      // if still unauthorized. Never a refresh loop. 403 is NOT
      // retried: revoked access stays revoked (140fa9c).
      final fresh = await _tokenRefresher.call();
      if (fresh != null && fresh.isNotEmpty) {
        response = await _runOnce(run,
            tokenOverride: fresh,
            accountOverride: accountOverride,
            omitAccount: omitAccount);
      }
    }

    dynamic decoded;
    if (response.body.trim().isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        decoded = null;
      }
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      if (response.statusCode == 401) {
        await _onUnauthorized?.call();
        throw ApiException(
          _errorMessage(decoded) ??
              'Session refusée : compte non rattaché à un '
                  'restaurant actif. Reconnectez-vous.',
          statusCode: 401,
        );
      }
      // 429/503: keep the session, honor Retry-After. 403 is
      // surfaced as-is; the sync engine stops + clears on it.
      throw ApiException(
        _errorMessage(decoded) ?? 'Erreur serveur (${response.statusCode})',
        statusCode: response.statusCode,
        retryAfter: parseRetryAfter(response.headers['retry-after']),
      );
    }
    return decoded;
  }

  Future<http.Response> _runOnce(
    Future<http.Response> Function(Map<String, String> headers) run, {
    String? tokenOverride,
    String? accountOverride,
    bool omitAccount = false,
  }) async {
    try {
      return await run(await _headers(
        tokenOverride: tokenOverride,
        accountOverride: accountOverride,
        omitAccount: omitAccount,
      )).timeout(_timeout);
    } on TimeoutException {
      throw ApiException('Le serveur ne répond pas (délai dépassé)');
    } on http.ClientException catch (e) {
      throw ApiException('Connexion impossible : ${e.message}');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Erreur réseau : $e');
    }
  }

  String? _errorMessage(dynamic decoded) {
    if (decoded is Map) {
      for (final key in ['message', 'error', 'detail']) {
        final value = decoded[key];
        if (value is String && value.trim().isNotEmpty) return value;
      }
    }
    return null;
  }

  // ------------------------------------------------------------------
  // Flexible parsing
  // ------------------------------------------------------------------

  static KitchenOrder parseOrder(Map<String, dynamic> json) {
    final id = _string(json['id'] ?? json['_id']) ?? '';
    final items = _parseItems(json['items']);
    final totalCents = _int(json['totalCents']) ??
        _eurosToCents(json['total'] ?? json['totalAmount']) ??
        items.fold<int>(0, (sum, item) => sum + item.lineTotalCents);
    final receivedAt =
        _date(json['receivedAt'] ?? json['createdAt']) ?? DateTime.now();

    return KitchenOrder(
      id: id,
      displayNumber: _displayNumber(
        json['displayNumber'] ??
            json['displayId'] ??
            json['orderNumber'] ??
            json['number'],
        fallbackId: id,
      ),
      provider: providerFromApi(
        _string(json['provider'] ?? json['source'] ?? json['channel']) ?? '',
      ),
      status: orderStatusFromApi(
          _string(json['canonicalStatus'] ?? json['status']) ?? ''),
      customerName:
          _personName(json['customerName'], json['customer']) ?? 'Client',
      courierName: _personName(json['courierName'], json['courier']) ??
          (json['courierInfo'] is Map
              ? _personName(null, json['courierInfo'])
              : null),
      courierEtaMinutes:
          _int(json['courierEtaMinutes'] ?? json['etaMinutes']) ??
              (json['courierInfo'] is Map
                  ? _int((json['courierInfo'] as Map)['etaMinutes'])
                  : null),
      uberCourierStatus: _string(json['uberCourierStatus']),
      items: items,
      totalCents: totalCents,
      currency: _string(json['currency']) ?? 'EUR',
      receivedAt: receivedAt,
      promisedAt: _date(
        json['promisedAt'] ??
            json['prepareFor'] ??
            json['readyAt'] ??
            json['expectedReadyAt'],
      ),
      prepMinutes: _int(json['prepMinutes'] ?? json['prepTimeMinutes']) ?? 15,
      note: _string(
        json['note'] ??
            json['orderNotes'] ??
            json['notes'] ??
            json['specialInstructions'],
      ),
      customerPhone: _string(
        json['customerPhone'] ?? json['phone'] ?? json['customer_phone'],
      ),
      deliveryPin: _string(
        json['deliveryPin'] ?? json['pin'] ?? json['handoverPin'],
      ),
      customerOrderCount: _int(
        json['customerOrderCount'] ?? json['customerOrders'],
      ),
      brandName: _brandNameOf(json),
      brandId: _nestedId(json, 'brand', ['brandId', 'brand_id']),
      storeId: _nestedId(json, 'store', ['storeId', 'store_id']),
      locationId:
          _nestedId(json, 'location', ['locationId', 'location_id']),
      prepStage: prepStageFromApi(_string(json['prepStage'] ??
          json['prep_stage'] ??
          json['stage'] ??
          json['providerStatus'])),
      scheduledFor: _scheduledFor(json),
      discountCents: (_int(json['discountCents'] ?? json['discount_cents']) ??
              _eurosToCents(json['discount'] ?? json['discountAmount']) ??
              0)
          .abs(),
      cutleryCount: _int(json['cutleryCount'] ??
          json['cutlery'] ??
          json['couverts'] ??
          json['utensilsCount']),
    );
  }

  /// Scheduled fire time, defensive aliases (backend field name
  /// unconfirmed): scheduledFor/At, pickupAt, scheduledPickupAt,
  /// nested schedule{...}; isScheduled/orderType flags fall back
  /// to promised/pickup fields. Null = ASAP.
  static DateTime? _scheduledFor(Map<String, dynamic> json) {
    for (final key in [
      'scheduledFor',
      'scheduledAt',
      'scheduledPickupAt',
      'pickupAt',
      'scheduled_for',
      'scheduled_at',
      'pickup_at',
      'fireAt',
      'prepareAt',
    ]) {
      final d = _date(json[key]);
      if (d != null) return d;
    }
    final nested = json['schedule'] ?? json['scheduling'];
    if (nested is Map) {
      final d = _scheduledFor(nested.cast<String, dynamic>());
      if (d != null) return d;
    }
    final flagged = json['isScheduled'] == true ||
        json['scheduled'] == true ||
        (_string(json['orderType'])?.toLowerCase().contains('schedul') ??
            false);
    if (flagged) {
      return _date(json['promisedAt'] ??
          json['expectedReadyAt'] ??
          json['readyAt'] ??
          json['prepareFor']);
    }
    return null;
  }

  /// Brand name from flat brandName, nested brand{name}, a plain
  /// string brand, or legacy restaurantName. Nested objects must
  /// never be dropped (audit: they rendered as "Sans marque").
  static String _brandNameOf(Map<String, dynamic> json) {
    final flat = _string(json['brandName'] ?? json['restaurantName']);
    if (flat != null && flat.trim().isNotEmpty) return flat.trim();
    final brand = json['brand'];
    if (brand is Map) {
      final name = _string(brand['name']);
      if (name != null && name.trim().isNotEmpty) return name.trim();
    }
    if (brand is String && brand.trim().isNotEmpty) return brand.trim();
    return '';
  }

  /// Id from flat keys (brandId/brand_id) or nested object
  /// (brand:{id|_id}). Null when absent/empty.
  static String? _nestedId(
    Map<String, dynamic> json,
    String nestedKey,
    List<String> flatKeys,
  ) {
    for (final key in flatKeys) {
      final value = _string(json[key])?.trim();
      if (value != null && value.isNotEmpty) return value;
    }
    final nested = json[nestedKey];
    if (nested is Map) {
      final value = _string(nested['id'] ?? nested['_id'])?.trim();
      if (value != null && value.isNotEmpty) return value;
    }
    return null;
  }

  static bool _openOf(Map<String, dynamic> json) {
    if (json['open'] is bool) return json['open'] as bool;
    if (json['paused'] is bool) return !(json['paused'] as bool);
    if (json['active'] is bool) return json['active'] as bool;
    if (json['integrationEnabled'] == false) return false;
    final status = _string(json['status'])?.toLowerCase();
    if (status != null) {
      // OpenAPI Store.status: active|inactive|disabled|revoked.
      // "inactive" must not read as open (it contains no pause/
      // closed/offline substring).
      return !(status == 'inactive' ||
          status == 'disabled' ||
          status == 'revoked' ||
          status.contains('pause') ||
          status.contains('closed') ||
          status.contains('offline') ||
          status.contains('suspend'));
    }
    return true;
  }

  /// Store cannot receive orders for a non-pause reason: OpenAPI
  /// status inactive/disabled/revoked, integration disabled, or
  /// no credential reference (connected == false).
  static bool _offlineOf(Map<String, dynamic> json) {
    final status = _string(json['status'])?.toLowerCase();
    return status == 'inactive' ||
        status == 'disabled' ||
        status == 'revoked' ||
        (status?.contains('offline') ?? false) ||
        json['integrationEnabled'] == false ||
        json['connected'] == false;
  }

  /// Parse one brand from GET /brands (flexible aliases, see
  /// [fetchBrands]). Public for tests.
  static Brand parseBrand(Map<String, dynamic> json) {
    final location = json['location'];
    final storesRaw = json['stores'];
    return Brand(
      id: _string(json['id'] ?? json['_id'])?.trim() ?? '',
      name: _string(json['name'])?.trim() ?? '',
      open: _openOf(json),
      tone: (_int(json['tone']) ?? 1).clamp(0, 2),
      locationId:
          _nestedId(json, 'location', ['locationId', 'location_id']),
      locationName: location is Map ? _string(location['name']) : null,
      stores: storesRaw is List
          ? storesRaw
              .whereType<Map<dynamic, dynamic>>()
              .map((raw) {
                final store = raw.cast<String, dynamic>();
                return BrandStore(
                  storeId:
                      _string(store['storeId'] ?? store['id'] ?? store['_id'])
                              ?.trim() ??
                          '',
                  provider: providerFromApi(
                    _string(store['provider'] ?? store['channel']) ?? '',
                  ),
                  open: _openOf(store),
                  offline: _offlineOf(store),
                  externalId: _string(store['externalId'] ??
                      store['external_id'] ??
                      store['externalStoreId']),
                );
              })
              .where((store) => store.storeId.isNotEmpty)
              .toList()
          : [],
    );
  }

  static List<OrderItem> _parseItems(dynamic raw) {
    if (raw is! List) return [];
    return raw.whereType<Map<dynamic, dynamic>>().map((entry) {
      final json = entry.cast<String, dynamic>();
      final quantity = _int(json['quantity'] ?? json['qty']) ?? 1;
      return OrderItem(
        name: _string(json['name'] ?? json['title']) ?? 'Article',
        quantity: quantity,
        // OpenAPI Item: unitPriceCents, price (€), totalPriceCents.
        unitPriceCents: _int(json['unitPriceCents'] ?? json['priceCents']) ??
            _eurosToCents(json['price'] ?? json['unitPrice']) ??
            ((_int(json['totalPriceCents']) ?? 0) /
                    (quantity == 0 ? 1 : quantity))
                .round(),
        modifiers: _parseModifiers(json['modifiers']),
        instructions: _string(
          json['instructions'] ?? json['specialInstructions'] ?? json['note'],
        ),
      );
    }).toList();
  }

  /// Modifiers arrive either as plain strings ("Sans oignon") or as
  /// objects {name, priceCents|price, quantity|qty}.
  static List<OrderModifier> _parseModifiers(dynamic raw) {
    if (raw is! List) return [];
    final modifiers = <OrderModifier>[];
    for (final entry in raw) {
      if (entry is String) {
        if (entry.trim().isNotEmpty) {
          modifiers.add(OrderModifier(name: entry.trim()));
        }
      } else if (entry is Map) {
        final json = entry.cast<String, dynamic>();
        final name = _string(json['name'] ?? json['title']);
        if (name == null || name.trim().isEmpty) continue;
        modifiers.add(OrderModifier(
          name: name.trim(),
          // OpenAPI modifier: unitPriceCents or price (€).
          priceCents: _int(json['unitPriceCents'] ?? json['priceCents']) ??
              _eurosToCents(json['price']) ??
              0,
          quantity: _int(json['quantity'] ?? json['qty']) ?? 1,
        ));
      }
    }
    return modifiers;
  }

  /// "#1043" from 1043, "1043", or an already-prefixed "#1043".
  /// Non-numeric references (e.g. "A3F9") are shown as-is.
  static String _displayNumber(dynamic raw, {required String fallbackId}) {
    if (raw is num) return '#${raw.toInt()}';
    final text = _string(raw)?.trim();
    if (text == null || text.isEmpty) {
      return fallbackId.isEmpty ? '#—' : '#$fallbackId';
    }
    if (text.startsWith('#')) return text;
    final isNumeric = int.tryParse(text) != null;
    return isNumeric ? '#$text' : text;
  }

  /// A person may be a flat name field or a nested {name: …} object.
  static String? _personName(dynamic flat, dynamic nested) {
    final flatName = _string(flat);
    if (flatName != null && flatName.trim().isNotEmpty) return flatName;
    if (nested is Map) {
      final name = _string(nested['name']);
      if (name != null && name.trim().isNotEmpty) return name;
    }
    if (nested is String && nested.trim().isNotEmpty) return nested;
    return null;
  }

  static String? _string(dynamic value) {
    if (value is String) return value;
    if (value is num) return value.toString();
    return null;
  }

  static int? _int(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  /// Euros as a double (12.5) or string ("12.50") → cents (1250).
  static int? _eurosToCents(dynamic value) {
    if (value is num) return (value * 100).round();
    if (value is String) {
      final parsed = double.tryParse(value.trim().replaceAll(',', '.'));
      if (parsed != null) return (parsed * 100).round();
    }
    return null;
  }

  static DateTime? _date(dynamic value) {
    // OpenAPI Order.createdAt may be a Firestore timestamp object
    // {_seconds, _nanoseconds} or {seconds, nanoseconds}.
    if (value is Map) {
      final seconds = _int(value['_seconds'] ?? value['seconds']);
      if (seconds == null) return null;
      final nanos = _int(value['_nanoseconds'] ?? value['nanoseconds']) ?? 0;
      return DateTime.fromMillisecondsSinceEpoch(
          seconds * 1000 + nanos ~/ 1000000);
    }
    if (value is String) return DateTime.tryParse(value)?.toLocal();
    if (value is num) {
      // Epoch seconds or milliseconds.
      final millis =
          value > 100000000000 ? value.toInt() : (value * 1000).toInt();
      return DateTime.fromMillisecondsSinceEpoch(millis);
    }
    return null;
  }
}
