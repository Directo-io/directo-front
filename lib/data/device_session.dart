/// Device session primitives (DirectoBack 140fa9c, verified docs
/// 2026-12-30): GET /me, GET /devices/locations,
/// POST /devices/heartbeat, X-Directo-Account selection.
///
/// Pure/testable logic lives here; Riverpod wiring (bootstrap,
/// account switching, heartbeat lifecycle) is in providers.dart.
/// The backend is the authority for tenancy: staff are scoped to
/// one account + one location server-side, owners are
/// account-wide. The client must never offer a location the
/// backend did not return, and a 403 is final (no token retry,
/// no retry loop) — revoked membership candidates may 403.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// App version reported in heartbeats. Keep in sync with
/// pubspec.yaml (2.3.0+19) and the in-app version labels.
const String directoAppVersion = '2.3.0';

/// Heartbeat cadence while live + signed in (server coalesces
/// writes at 55s; immediate sends on state change are expected).
const Duration heartbeatInterval = Duration(seconds: 90);

/// Printer reachability as reported to the backend and shown in
/// the UI. Honest by construction: [unknown] when no printer is
/// configured or it has never been probed/printed to.
enum PrinterStatus { online, offline, unknown }

extension PrinterStatusX on PrinterStatus {
  /// Wire value for POST /devices/heartbeat.
  String get apiValue => name;

  /// French staff-facing label.
  String get label => switch (this) {
        PrinterStatus.online => 'Imprimante connectée',
        PrinterStatus.offline => 'Imprimante hors ligne',
        PrinterStatus.unknown => 'Imprimante non vérifiée',
      };
}

/// Map observed printer facts to a status. A failed probe or a
/// failed print means offline; a reachable probe or a successful
/// print means online; no printer / never observed means
/// unknown (never fake green).
PrinterStatus resolvePrinterStatus({
  required bool hasPrinter,
  bool? probeReachable,
  bool? lastPrintSucceeded,
}) {
  if (!hasPrinter) return PrinterStatus.unknown;
  if (probeReachable == false || lastPrintSucceeded == false) {
    return PrinterStatus.offline;
  }
  if (probeReachable == true || lastPrintSucceeded == true) {
    return PrinterStatus.online;
  }
  return PrinterStatus.unknown;
}

/// One membership candidate from GET /me. The verified contract
/// returns candidate account ids; a display name is parsed
/// defensively if the backend ever sends one.
class AccountCandidate {
  const AccountCandidate({required this.accountId, this.name});

  final String accountId;
  final String? name;

  /// Selector label: backend name when present, else a short
  /// non-technical suffix of the id (full ids stay out of the
  /// kitchen UI).
  String get label {
    final n = name?.trim() ?? '';
    if (n.isNotEmpty) return n;
    final id = accountId.trim();
    final suffix = id.length <= 4 ? id : id.substring(id.length - 4);
    return 'Compte ••••$suffix';
  }

  @override
  bool operator ==(Object other) =>
      other is AccountCandidate && other.accountId == accountId;

  @override
  int get hashCode => accountId.hashCode;
}

/// GET /me {uid, role, accountId?, memberships?[] candidate ids,
/// locationId?, storeIds?[]}. All fields except uid/role are
/// optional in the verified contract; parsing stays defensive.
class MeInfo {
  const MeInfo({
    required this.uid,
    required this.role,
    this.accountId,
    this.memberships = const [],
    this.locationId,
    this.storeIds = const [],
  });

  final String uid;

  /// Raw backend role, lower-cased (e.g. owner / staff / admin).
  final String role;

  /// Default/current account when the backend picks one.
  final String? accountId;

  /// Candidate accounts this user may select via
  /// X-Directo-Account. May include revoked ids (they 403).
  final List<AccountCandidate> memberships;

  /// Staff lock: when set, the tablet is bound to this location.
  final String? locationId;

  final List<String> storeIds;

  /// Owner/admin = account-wide. Anything else (staff, unknown
  /// role) is treated as location-restricted: fail closed.
  bool get isAccountWide =>
      role == 'owner' || role == 'admin' || role == 'platform_admin';

  bool get isStaff => !isAccountWide;

  /// Unique selectable accounts: memberships first (backend
  /// order), with [accountId] included even if unlisted.
  List<AccountCandidate> get candidates {
    final seen = <String>{};
    final result = <AccountCandidate>[];
    for (final candidate in memberships) {
      if (candidate.accountId.isNotEmpty && seen.add(candidate.accountId)) {
        result.add(candidate);
      }
    }
    final own = accountId?.trim() ?? '';
    if (own.isNotEmpty && seen.add(own)) {
      result.insert(0, AccountCandidate(accountId: own));
    }
    return result;
  }

  static MeInfo parse(dynamic decoded) {
    if (decoded is! Map) {
      throw const FormatException('me: not an object');
    }
    final json = decoded.cast<String, dynamic>();
    String? str(dynamic v) {
      final s = v is String ? v.trim() : (v is num ? '$v' : '');
      return s.isEmpty ? null : s;
    }

    final memberships = <AccountCandidate>[];
    final rawMemberships = json['memberships'];
    if (rawMemberships is List) {
      for (final entry in rawMemberships) {
        if (entry is String || entry is num) {
          final id = str(entry);
          if (id != null) memberships.add(AccountCandidate(accountId: id));
        } else if (entry is Map) {
          final m = entry.cast<String, dynamic>();
          final id = str(m['accountId'] ?? m['id'] ?? m['_id']);
          if (id != null) {
            memberships.add(AccountCandidate(
              accountId: id,
              name: str(m['name'] ?? m['label'] ?? m['accountName']),
            ));
          }
        }
      }
    }
    return MeInfo(
      uid: str(json['uid'] ?? json['id'] ?? json['_id']) ?? '',
      role: (str(json['role']) ?? '').toLowerCase(),
      accountId: str(json['accountId']),
      memberships: memberships,
      locationId: str(json['locationId']),
      storeIds: [
        for (final id in (json['storeIds'] as List? ?? const []))
          if (str(id) != null) str(id)!,
      ],
    );
  }
}

/// One row of GET /devices/locations [{id, name, storeIds[]}],
/// scoped by the X-Directo-Account header + the caller's role:
/// staff receive only their location, owners the account's.
class DeviceLocation {
  const DeviceLocation({
    required this.id,
    required this.name,
    this.storeIds = const [],
  });

  final String id;
  final String name;
  final List<String> storeIds;

  static List<DeviceLocation> parseList(dynamic decoded) {
    final List<dynamic> raw;
    if (decoded is List) {
      raw = decoded;
    } else if (decoded is Map && decoded['locations'] is List) {
      raw = decoded['locations'] as List<dynamic>;
    } else {
      throw const FormatException('locations: not a list');
    }
    final result = <DeviceLocation>[];
    final seen = <String>{};
    for (final entry in raw.whereType<Map>()) {
      final json = entry.cast<String, dynamic>();
      final id = '${json['id'] ?? json['_id'] ?? ''}'.trim();
      if (id.isEmpty || !seen.add(id)) continue;
      final name = '${json['name'] ?? ''}'.trim();
      result.add(DeviceLocation(
        id: id,
        name: name.isEmpty ? id : name,
        storeIds: [
          for (final s in (json['storeIds'] as List? ?? const []))
            if ('$s'.trim().isNotEmpty) '$s'.trim(),
        ],
      ));
    }
    return result;
  }

  @override
  bool operator ==(Object other) =>
      other is DeviceLocation && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Which account to select at login: the user's persisted choice
/// when it is still a candidate, else the backend default, else
/// the first candidate. Null = no account (blocked).
String? resolveAccountSelection(MeInfo me, {String? persistedAccountId}) {
  final candidates = me.candidates;
  if (candidates.isEmpty) return null;
  final persisted = persistedAccountId?.trim() ?? '';
  if (persisted.isNotEmpty &&
      candidates.any((c) => c.accountId == persisted)) {
    return persisted;
  }
  final own = me.accountId?.trim() ?? '';
  if (own.isNotEmpty) return own;
  return candidates.first.accountId;
}

/// Which location this device sits at. A staff lock
/// ([lockedLocationId] from /me) wins and must be present in the
/// backend-returned list — if it is not, the device is blocked
/// (null) rather than offered another location. Otherwise the
/// persisted per-account choice, else the first returned
/// location. Null also when the backend returns none (staff =
/// blocked, owner = account-wide without a device location).
DeviceLocation? resolveLocationSelection(
  List<DeviceLocation> locations, {
  String? lockedLocationId,
  String? persistedLocationId,
}) {
  final locked = lockedLocationId?.trim() ?? '';
  if (locked.isNotEmpty) {
    for (final location in locations) {
      if (location.id == locked) return location;
    }
    return null;
  }
  final persisted = persistedLocationId?.trim() ?? '';
  if (persisted.isNotEmpty) {
    for (final location in locations) {
      if (location.id == persisted) return location;
    }
  }
  return locations.isEmpty ? null : locations.first;
}

/// True when the session must block the board: staff (or unknown
/// role) with no resolvable location, or any user with no
/// account. Owners without locations stay account-wide.
bool sessionBlocked({required MeInfo me, required DeviceLocation? location}) {
  if (me.candidates.isEmpty) return true;
  if (me.isStaff && location == null) return true;
  return false;
}

/// POST /devices/heartbeat body (verified contract).
Map<String, dynamic> heartbeatPayload({
  required String installationId,
  required String locationId,
  required PrinterStatus printer,
  String version = directoAppVersion,
}) =>
    {
      'installationId': installationId,
      'locationId': locationId,
      'version': version,
      'printer': printer.apiValue,
    };

final RegExp _uuidPattern = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-4[0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
);

bool isValidInstallationId(String? value) =>
    value != null && _uuidPattern.hasMatch(value.trim());

/// RFC 4122 version-4 UUID from a secure RNG (injectable for
/// tests).
String generateInstallationId([Random? random]) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant 10xx
  String hex(int start, int end) => bytes
      .sublist(start, end)
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}

/// Persistent per-installation id: generated once, stored in
/// SharedPreferences, regenerated only if missing/corrupt.
/// Survives logout and account switches (it identifies the
/// tablet, not the user).
class InstallationIdStore {
  static const String _key = 'directo.installationId';

  Future<String> loadOrCreate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(_key);
      if (isValidInstallationId(stored)) return stored!.trim();
      final created = generateInstallationId();
      await prefs.setString(_key, created);
      return created;
    } catch (_) {
      // Persistence unavailable: a session-scoped id still lets
      // heartbeats flow; the next launch will mint another.
      return generateInstallationId();
    }
  }
}

/// Periodic + on-change heartbeat sender. One request at a time:
/// a change during a send queues exactly one follow-up. Send
/// failures are swallowed (next tick retries; a dead network
/// must not crash the kitchen board) — the caller decides
/// whether sending is currently allowed via [send] returning
/// false to skip (demo / logged out / no location).
class HeartbeatService {
  HeartbeatService({
    required Future<bool> Function() send,
    this.interval = heartbeatInterval,
  }) : _send = send;

  final Future<bool> Function() _send;
  final Duration interval;

  Timer? _timer;
  bool _sending = false;
  bool _pending = false;

  bool get running => _timer != null;

  /// Start the 90s cadence and send immediately.
  void start() {
    if (_timer != null) return;
    _timer = Timer.periodic(interval, (_) => notifyChanged());
    notifyChanged();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _pending = false;
  }

  /// Immediate heartbeat (printer/location/account change, or a
  /// periodic tick). Coalesced while a send is in flight.
  void notifyChanged() {
    if (_timer == null) return;
    if (_sending) {
      _pending = true;
      return;
    }
    unawaited(_drain());
  }

  Future<void> _drain() async {
    _sending = true;
    try {
      do {
        _pending = false;
        try {
          await _send();
        } catch (_) {
          // Best-effort presence signal; next tick/change retries.
        }
      } while (_pending && _timer != null);
    } finally {
      _sending = false;
    }
  }
}

/// Duplicate-print prevention: order ids already printed on this
/// tablet, persisted per account scope with timestamps. A second
/// tap warns "Déjà imprimé à HH:mm — Réimprimer?" instead of
/// silently producing a duplicate kitchen ticket.
class PrintedOrdersStore {
  PrintedOrdersStore(this.scope);

  /// Account id, or 'demo' / 'legacy' when no account is known.
  final String scope;

  String get _key => 'directo.printed.$scope';

  /// Entries older than this are pruned on load/save.
  static const Duration retention = Duration(days: 7);
  static const int maxEntries = 500;

  static Map<String, DateTime> decode(String? raw, {DateTime? now}) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      final cutoff = (now ?? DateTime.now()).subtract(retention);
      final result = <String, DateTime>{};
      for (final entry in decoded.entries) {
        final at = DateTime.tryParse('${entry.value}');
        if (at != null && at.isAfter(cutoff) && '${entry.key}'.isNotEmpty) {
          result['${entry.key}'] = at;
        }
      }
      return result;
    } catch (_) {
      return {}; // corrupt record = no history, never a crash
    }
  }

  static String encode(Map<String, DateTime> printed, {DateTime? now}) {
    final cutoff = (now ?? DateTime.now()).subtract(retention);
    final entries = printed.entries.where((e) => e.value.isAfter(cutoff)).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return jsonEncode({
      for (final e in entries.take(maxEntries)) e.key: e.value.toIso8601String(),
    });
  }

  Future<Map<String, DateTime>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return decode(prefs.getString(_key));
    } catch (_) {
      return {};
    }
  }

  Future<void> save(Map<String, DateTime> printed) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, encode(printed));
    } catch (_) {
      // Best-effort: the in-memory record still guards this run.
    }
  }
}

/// In-flight print guard: a double-tap (or two staff tapping at
/// once) must not send the same ticket twice.
class PrintGuard {
  final Set<String> _inFlight = {};

  /// True when the caller may proceed; false when this order is
  /// already printing.
  bool tryAcquire(String orderId) => _inFlight.add(orderId);

  void release(String orderId) => _inFlight.remove(orderId);

  bool isPrinting(String orderId) => _inFlight.contains(orderId);
}

/// "Déjà imprimé à 14:32 — Réimprimer?" confirmation copy.
String alreadyPrintedMessage(DateTime printedAt) {
  final hh = printedAt.hour.toString().padLeft(2, '0');
  final mm = printedAt.minute.toString().padLeft(2, '0');
  return 'Déjà imprimé à $hh:$mm — Réimprimer ?';
}
