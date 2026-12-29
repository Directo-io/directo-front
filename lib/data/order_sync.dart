/// Real-time order sync primitives (DirectoBack TABLET_STREAM.md,
/// branch codex/render-tablet-sandbox, read 2026-12-29).
///
/// Transport contract:
/// - GET /orders/stream (SSE, Bearer): immediate `sync` event with
///   empty JSON, then `sync` on snapshot updates; colon comments
///   are 20s heartbeats; EOF rotation at ~5 min is normal.
/// - On each sync: GET /orders/changes?since=CURSOR ->
///   {cursor, reset, ids (complete ordered window, newest first,
///   <=200), orders (full changed objects, /orders/list format)}.
/// - Reset replaces the window; otherwise upsert by id, prune ids
///   missing from `ids`, reorder. Unknown id after merge -> repeat
///   without `since`. Evicted id != cancellation.
/// - Cursor + window cached atomically, scoped to user + account;
///   cleared on logout / account change / revoked access (403).
library;

import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/order.dart';
import 'api_client.dart' show DirectoApiClient;

/// One decoded SSE frame. [isHeartbeat] for colon comments.
class SseEvent {
  const SseEvent({this.event, this.data, this.isHeartbeat = false});
  final String? event;
  final String? data;
  final bool isHeartbeat;
  bool get isSync => event == 'sync' || (event == null && data != null);
}

/// Incremental SSE line parser (event:/data:/:comment, blank line
/// dispatches). Multi-line data joined with \n per spec.
class SseParser {
  String? _event;
  final List<String> _data = [];

  /// Feed one line; returns an event when a frame completes or a
  /// heartbeat comment arrives, else null.
  SseEvent? addLine(String line) {
    if (line.isEmpty) {
      if (_event == null && _data.isEmpty) return null;
      final e = SseEvent(
        event: _event,
        data: _data.isEmpty ? null : _data.join('\n'),
      );
      _event = null;
      _data.clear();
      return e;
    }
    if (line.startsWith(':')) return const SseEvent(isHeartbeat: true);
    final colon = line.indexOf(':');
    final field = colon < 0 ? line : line.substring(0, colon);
    var value = colon < 0 ? '' : line.substring(colon + 1);
    if (value.startsWith(' ')) value = value.substring(1);
    switch (field) {
      case 'event':
        _event = value;
      case 'data':
        _data.add(value);
      default:
        break; // id:/retry:/unknown ignored
    }
    return null;
  }
}

/// Parsed GET /orders/changes payload. Raw order maps are kept so
/// the cached window re-parses exactly as the server sent it.
class OrderChanges {
  const OrderChanges({
    required this.cursor,
    required this.reset,
    required this.ids,
    required this.rawOrders,
  });

  final String? cursor;
  final bool reset;
  final List<String> ids;
  final List<Map<String, dynamic>> rawOrders;

  List<KitchenOrder> get orders =>
      rawOrders.map(DirectoApiClient.parseOrder).toList();

  static OrderChanges parse(dynamic decoded) {
    if (decoded is! Map) {
      throw const FormatException('changes: not an object');
    }
    final ids = <String>[
      for (final id in (decoded['ids'] as List? ?? const []))
        if (id != null && '$id'.isNotEmpty) '$id',
    ];
    final raw = <Map<String, dynamic>>[
      for (final o in (decoded['orders'] as List? ?? const []))
        if (o is Map) o.cast<String, dynamic>(),
    ];
    final cursor = decoded['cursor'];
    return OrderChanges(
      cursor: cursor == null || '$cursor'.isEmpty ? null : '$cursor',
      reset: decoded['reset'] == true,
      ids: ids,
      rawOrders: raw,
    );
  }
}

class MergeResult {
  const MergeResult(this.orders, this.rawWindow, this.needsFullRefetch);
  final List<KitchenOrder> orders;

  /// Raw maps in window order, for atomic cache save.
  final List<Map<String, dynamic>> rawWindow;

  /// True when an id in the window is unknown after merge: caller
  /// must repeat the changes request without `since`.
  final bool needsFullRefetch;
}

/// Apply one changes payload to the current window.
MergeResult mergeOrderWindow({
  required List<KitchenOrder> current,
  required List<Map<String, dynamic>> currentRaw,
  required OrderChanges changes,
}) {
  final rawById = <String, Map<String, dynamic>>{};
  if (!changes.reset) {
    for (final raw in currentRaw) {
      final id = '${raw['id'] ?? raw['_id'] ?? ''}';
      if (id.isNotEmpty) rawById[id] = raw;
    }
  }
  for (final raw in changes.rawOrders) {
    final id = '${raw['id'] ?? raw['_id'] ?? ''}';
    if (id.isNotEmpty) rawById[id] = raw;
  }
  // Window order comes from ids; fall back to payload order when a
  // (legacy/buggy) payload omits ids.
  final windowIds = changes.ids.isNotEmpty
      ? changes.ids
      : [for (final raw in changes.rawOrders) '${raw['id'] ?? raw['_id'] ?? ''}']
          .where((id) => id.isNotEmpty)
          .toList();
  final rawWindow = <Map<String, dynamic>>[];
  var unknown = false;
  for (final id in windowIds) {
    final raw = rawById[id];
    if (raw == null) {
      unknown = true;
    } else {
      rawWindow.add(raw);
    }
  }
  return MergeResult(
    rawWindow.map(DirectoApiClient.parseOrder).toList(),
    rawWindow,
    unknown,
  );
}

/// Retry-After: delta-seconds or HTTP-date. Null when absent/bad.
Duration? parseRetryAfter(String? header, {DateTime? now}) {
  if (header == null || header.trim().isEmpty) return null;
  final seconds = int.tryParse(header.trim());
  if (seconds != null) {
    return seconds <= 0 ? Duration.zero : Duration(seconds: seconds);
  }
  final date = DateTime.tryParse(header.trim());
  if (date == null) return null;
  final diff = date.difference(now ?? DateTime.now());
  return diff.isNegative ? Duration.zero : diff;
}

/// Jittered exponential backoff: 1s doubling to a 30s ceiling,
/// +/-25% jitter. [attempt] starts at 0.
Duration reconnectBackoff(int attempt, {Random? random}) {
  final base = min(30, 1 << attempt.clamp(0, 5)).toDouble();
  final jitter = 0.75 + (random ?? Random()).nextDouble() * 0.5;
  return Duration(milliseconds: (base * jitter * 1000).round());
}

/// Atomically cached order window for one user+account+server.
class CachedOrderWindow {
  const CachedOrderWindow({
    required this.cursor,
    required this.rawOrders,
    required this.announcedIds,
    required this.savedAt,
  });
  final String? cursor;
  final List<Map<String, dynamic>> rawOrders;
  final Set<String> announcedIds;
  final DateTime savedAt;
  List<KitchenOrder> get orders =>
      rawOrders.map(DirectoApiClient.parseOrder).toList();
}

class OrderWindowCache {
  OrderWindowCache(this.scope);
  final String scope;

  String get _key => 'directo.orderWindow.$scope';

  /// Scope key: user + account + server, hashed (no ids in prefs
  /// key names). Account may be empty until /me exists; the server
  /// derives the real account from the token either way.
  static String scopeFor({
    required String uid,
    required String accountId,
    required String baseUrl,
  }) =>
      sha256
          .convert(utf8.encode('$uid|$accountId|$baseUrl'))
          .toString()
          .substring(0, 32);

  Future<CachedOrderWindow?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return CachedOrderWindow(
        cursor: decoded['cursor'] as String?,
        rawOrders: [
          for (final o in (decoded['orders'] as List? ?? const []))
            if (o is Map) o.cast<String, dynamic>(),
        ],
        announcedIds: {
          for (final id in (decoded['announcedIds'] as List? ?? const []))
            '$id',
        },
        savedAt: DateTime.tryParse('${decoded['savedAt']}') ??
            DateTime.fromMillisecondsSinceEpoch(0),
      );
    } catch (_) {
      return null; // corrupt cache = cold start, never a crash
    }
  }

  /// Single-key write: cursor + window + announced ids move
  /// together or not at all.
  Future<void> save({
    required String? cursor,
    required List<Map<String, dynamic>> rawOrders,
    required Set<String> announcedIds,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode({
          'cursor': cursor,
          'orders': rawOrders,
          'announcedIds': announcedIds.toList(),
          'savedAt': DateTime.now().toIso8601String(),
        }),
      );
    } catch (_) {
      // Best-effort: in-memory window still drives the board.
    }
  }

  Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (_) {}
  }
}
