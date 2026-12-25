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

/// A failed Directo API call. [message] is safe to show in the UI
/// (French where we generate it ourselves).
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;

  /// HTTP status when the server answered; null on network/timeout.
  final int? statusCode;

  @override
  String toString() => statusCode == null
      ? 'ApiException: $message'
      : 'ApiException($statusCode): $message';
}

class DirectoApiClient {
  DirectoApiClient({
    required String baseUrl,
    String? token,
    http.Client? client,
  })  : _baseUrl = _stripTrailingSlash(baseUrl.trim()),
        _token = (token == null || token.trim().isEmpty) ? null : token.trim(),
        _client = client ?? http.Client();

  final String _baseUrl;
  final String? _token;
  final http.Client _client;

  /// Every request is capped: a hung socket must not stall polling.
  static const Duration _timeout = Duration(seconds: 8);

  static String _stripTrailingSlash(String url) =>
      url.endsWith('/') ? url.substring(0, url.length - 1) : url;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  // ------------------------------------------------------------------
  // Orders
  // ------------------------------------------------------------------

  /// GET /orders/list — body is either a bare list or {orders: [...]}.
  Future<List<KitchenOrder>> fetchOrders() async {
    final decoded = await _send(() => _client.get(
          _uri('/orders/list'),
          headers: _headers,
        ));
    final List<dynamic> rawList;
    if (decoded is List) {
      rawList = decoded;
    } else if (decoded is Map && decoded['orders'] is List) {
      rawList = decoded['orders'] as List<dynamic>;
    } else {
      throw const ApiException(
          'Réponse serveur inattendue (liste des commandes)');
    }
    return rawList
        .whereType<Map<dynamic, dynamic>>()
        .map((raw) => parseOrder(raw.cast<String, dynamic>()))
        .toList();
  }

  /// POST /orders/:id/accept with {prepMinutes}.
  Future<void> acceptOrder(String id, int prepMinutes) async {
    await _send(() => _client.post(
          _uri('/orders/${Uri.encodeComponent(id)}/accept'),
          headers: _headers,
          body: jsonEncode({'prepMinutes': prepMinutes}),
        ));
  }

  /// POST /orders/:id/reject with {reason}.
  Future<void> rejectOrder(String id, String reason) async {
    await _send(() => _client.post(
          _uri('/orders/${Uri.encodeComponent(id)}/reject'),
          headers: _headers,
          body: jsonEncode({'reason': reason}),
        ));
  }

  /// POST /orders/:id/confirm.
  Future<void> confirmOrder(String id) async {
    await _send(() => _client.post(
          _uri('/orders/${Uri.encodeComponent(id)}/confirm'),
          headers: _headers,
          body: jsonEncode(const <String, dynamic>{}),
        ));
  }

  /// POST /orders/:id/ready.
  Future<void> readyOrder(String id) async {
    await _send(() => _client.post(
          _uri('/orders/${Uri.encodeComponent(id)}/ready'),
          headers: _headers,
          body: jsonEncode(const <String, dynamic>{}),
        ));
  }

  /// Cancel an already-accepted order (rupture, erreur…).
  /// POST /orders/:id/cancel with {reason} (DirectoBack).
  Future<void> cancelOrder(String id, String reason) async {
    await _send(() => _client.post(
          _uri('/orders/${Uri.encodeComponent(id)}/cancel'),
          headers: _headers,
          body: jsonEncode({'reason': reason}),
        ));
  }

  /// Deliveroo prep stage update (rider timing).
  /// POST /orders/:id/prep-stage with {stage: PrepStage.apiValue}.
  Future<void> setPrepStage(String id, PrepStage stage) async {
    await _send(() => _client.post(
          _uri('/orders/${Uri.encodeComponent(id)}/prep-stage'),
          headers: _headers,
          body: jsonEncode({'stage': stage.apiValue}),
        ));
  }

  /// Re-sync one order's status from the provider.
  /// POST /orders/:id/sync-status (DirectoBack).
  Future<void> syncOrderStatus(String id) async {
    await _send(() => _client.post(
          _uri('/orders/${Uri.encodeComponent(id)}/sync-status'),
          headers: _headers,
          body: jsonEncode(const <String, dynamic>{}),
        ));
  }

  /// Recover missed Uber orders (tablet was off / webhook lost).
  /// POST /uber/stores/sync-orders; returns recovered count when
  /// the backend reports one (recovered/imported/count/orders).
  Future<int> recoverOrders() async {
    final decoded = await _send(() => _client.post(
          _uri('/uber/stores/sync-orders'),
          headers: _headers,
          body: jsonEncode(const <String, dynamic>{}),
        ));
    if (decoded is Map) {
      for (final key in const ['recovered', 'imported', 'count', 'created']) {
        final value = _int(decoded[key]);
        if (value != null) return value;
      }
      final orders = decoded['orders'];
      if (orders is List) return orders.length;
    }
    if (decoded is List) return decoded.length;
    return 0;
  }

  /// Mark an order handed to the courier.
  ///
  /// ASSUMED ENDPOINT: the backend has no handoff route yet. We call
  /// POST /orders/:id/picked-up; until it exists this will 404 and
  /// the caller queues/ignores the failure (local state already
  /// shows the order as terminée). Rename here once the real route
  /// lands — this is the only place that knows the path.
  Future<void> handoffOrder(String id) async {
    await _send(() => _client.post(
          _uri('/orders/${Uri.encodeComponent(id)}/picked-up'),
          headers: _headers,
          body: jsonEncode(const <String, dynamic>{}),
        ));
  }

  // ------------------------------------------------------------------
  // Menu & store status
  // ------------------------------------------------------------------

  /// GET /brands — tenant's brands with location + provider stores.
  ///
  /// ASSUMED ENDPOINT (backend/Astra): body is either a bare list or
  /// {brands: [...]}, each brand {id, name, open|paused, locationId,
  /// location:{id,name}, stores:[{id|storeId, provider, open|paused,
  /// externalId}]}. Caller falls back to brands derived from orders
  /// when this 404s/fails, so the tablet never blanks.
  Future<List<Brand>> fetchBrands() async {
    final decoded = await _send(() => _client.get(
          _uri('/brands'),
          headers: _headers,
        ));
    final List<dynamic> rawList;
    if (decoded is List) {
      rawList = decoded;
    } else if (decoded is Map && decoded['brands'] is List) {
      rawList = decoded['brands'] as List<dynamic>;
    } else {
      throw const ApiException('Réponse serveur inattendue (marques)');
    }
    return rawList
        .whereType<Map<dynamic, dynamic>>()
        .map((raw) => parseBrand(raw.cast<String, dynamic>()))
        .where((brand) => brand.id.isNotEmpty)
        .toList();
  }

  /// Pause/reopen one brand (all its provider stores).
  ///
  /// ASSUMED ENDPOINT: POST /brands/:id/pause with {paused: bool}.
  /// Tenant-scoped on the backend; tablet is optimistic + rollback.
  Future<void> setBrandPaused(String brandId, bool paused) async {
    await _send(() => _client.post(
          _uri('/brands/${Uri.encodeComponent(brandId)}/pause'),
          headers: _headers,
          body: jsonEncode({'paused': paused}),
        ));
  }

  /// Open/pause ONE provider store (brand x provider), scoped by
  /// backend store id — never the whole platform.
  ///
  /// ASSUMED ENDPOINT: POST /stores/:storeId/status with {open}.
  Future<void> setStoreOpen(String storeId, bool open) async {
    await _send(() => _client.post(
          _uri('/stores/${Uri.encodeComponent(storeId)}/status'),
          headers: _headers,
          body: jsonEncode({'open': open}),
        ));
  }

  /// Toggle one dish's availability ("86" it / bring it back),
  /// with brand/store context so the backend scopes it correctly.
  ///
  /// ASSUMED ENDPOINT: PATCH /menu/items/:id/availability with
  /// {available, brandId?, storeId?}.
  Future<void> setMenuAvailability(
    String itemId,
    bool available, {
    String? brandId,
    String? storeId,
  }) async {
    await _send(() => _client.patch(
          _uri('/menu/items/${Uri.encodeComponent(itemId)}/availability'),
          headers: _headers,
          body: jsonEncode({
            'available': available,
            if (brandId != null) 'brandId': brandId,
            if (storeId != null) 'storeId': storeId,
          }),
        ));
  }

  /// Open/pause a whole provider channel for this tenant.
  /// Legacy fallback only, used when no store ids are known yet.
  ///
  /// ASSUMED ENDPOINT: POST /stores/:provider/status with {open},
  /// where :provider is [ProviderX.apiValue] ("uber"/"deliveroo").
  /// Prefer [setStoreOpen] / [setBrandPaused] (scoped).
  Future<void> setProviderOpen(Provider provider, bool open) async {
    await _send(() => _client.post(
          _uri('/stores/${provider.apiValue}/status'),
          headers: _headers,
          body: jsonEncode({'open': open}),
        ));
  }

  /// Contest a refund/dispute (Historique).
  /// ASSUMED ENDPOINT: POST /orders/:id/dispute {reason}.
  Future<void> disputeOrder(String id, String reason) async {
    await _send(() => _client.post(
          _uri('/orders/${Uri.encodeComponent(id)}/dispute'),
          headers: _headers,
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
    final decoded = await _send(() => _client.get(
          _uri('/refunds'),
          headers: _headers,
        ));
    final List<dynamic> rawList;
    if (decoded is List) {
      rawList = decoded;
    } else if (decoded is Map && decoded['refunds'] is List) {
      rawList = decoded['refunds'] as List<dynamic>;
    } else {
      throw const ApiException('Réponse serveur inattendue (remboursements)');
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
      brandId: _nestedId(json, 'brand', const ['brandId', 'brand_id']),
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
    await _send(() => _client.post(
          _uri('/orders/${Uri.encodeComponent(id)}/review-request'),
          headers: _headers,
          body: jsonEncode({'satisfied': satisfied}),
        ));
  }

  // ------------------------------------------------------------------
  // Transport
  // ------------------------------------------------------------------

  /// Runs one request, translating transport/HTTP failures into
  /// [ApiException] and returning the decoded JSON body (or null
  /// for empty bodies).
  Future<dynamic> _send(Future<http.Response> Function() run) async {
    final http.Response response;
    try {
      response = await run().timeout(_timeout);
    } on TimeoutException {
      throw const ApiException('Le serveur ne répond pas (délai dépassé)');
    } on http.ClientException catch (e) {
      throw ApiException('Connexion impossible : ${e.message}');
    } catch (e) {
      throw ApiException('Erreur réseau : $e');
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
      throw ApiException(
        _errorMessage(decoded) ?? 'Erreur serveur (${response.statusCode})',
        statusCode: response.statusCode,
      );
    }
    return decoded;
  }

  String? _errorMessage(dynamic decoded) {
    if (decoded is Map) {
      for (final key in const ['message', 'error', 'detail']) {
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
        _eurosToCents(json['total']) ??
        items.fold<int>(0, (sum, item) => sum + item.lineTotalCents);
    final receivedAt =
        _date(json['receivedAt'] ?? json['createdAt']) ?? DateTime.now();

    return KitchenOrder(
      id: id,
      displayNumber: _displayNumber(
        json['displayNumber'] ?? json['orderNumber'] ?? json['number'],
        fallbackId: id,
      ),
      provider: providerFromApi(
        _string(json['provider'] ?? json['source'] ?? json['channel']) ?? '',
      ),
      status: orderStatusFromApi(_string(json['status']) ?? ''),
      customerName:
          _personName(json['customerName'], json['customer']) ?? 'Client',
      courierName: _personName(json['courierName'], json['courier']),
      courierEtaMinutes: _int(json['courierEtaMinutes'] ?? json['etaMinutes']),
      items: items,
      totalCents: totalCents,
      currency: _string(json['currency']) ?? 'EUR',
      receivedAt: receivedAt,
      promisedAt: _date(
        json['promisedAt'] ?? json['readyAt'] ?? json['expectedReadyAt'],
      ),
      prepMinutes: _int(json['prepMinutes']) ?? 15,
      note: _string(
        json['note'] ?? json['notes'] ?? json['specialInstructions'],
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
      brandId: _nestedId(json, 'brand', const ['brandId', 'brand_id']),
      storeId: _nestedId(json, 'store', const ['storeId', 'store_id']),
      locationId:
          _nestedId(json, 'location', const ['locationId', 'location_id']),
      prepStage: prepStageFromApi(
        _string(json['prepStage'] ?? json['prep_stage'] ?? json['stage']),
      ),
    );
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
    final status = _string(json['status'])?.toLowerCase();
    if (status != null) {
      return !(status.contains('pause') ||
          status.contains('closed') ||
          status.contains('offline') ||
          status.contains('suspend'));
    }
    return true;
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
          _nestedId(json, 'location', const ['locationId', 'location_id']),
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
                  offline: _string(store['status'])
                          ?.toLowerCase()
                          .contains('offline') ??
                      false,
                  externalId: _string(
                    store['externalId'] ?? store['external_id'],
                  ),
                );
              })
              .where((store) => store.storeId.isNotEmpty)
              .toList()
          : const [],
    );
  }

  static List<OrderItem> _parseItems(dynamic raw) {
    if (raw is! List) return const [];
    return raw.whereType<Map<dynamic, dynamic>>().map((entry) {
      final json = entry.cast<String, dynamic>();
      return OrderItem(
        name: _string(json['name'] ?? json['title']) ?? 'Article',
        quantity: _int(json['quantity'] ?? json['qty']) ?? 1,
        unitPriceCents: _int(json['unitPriceCents'] ?? json['priceCents']) ??
            _eurosToCents(json['price'] ?? json['unitPrice']) ??
            0,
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
    if (raw is! List) return const [];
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
          priceCents:
              _int(json['priceCents']) ?? _eurosToCents(json['price']) ?? 0,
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
