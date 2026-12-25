/// Riverpod wiring for the Directo tablet: settings (persisted),
/// the order board (demo arrivals or backend polling), and the menu.
///
/// Demo mode is the default so the tablet works out of the box.
/// Switching demoMode off starts polling the real backend; switching
/// it back on reseeds demo data. All order actions are optimistic:
/// the board updates instantly, the API call follows, and failures
/// are queued and retried after the next successful poll.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;
import 'package:riverpod/riverpod.dart' as rp show Provider;
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/order.dart';
import 'alert_service.dart';
import 'background_service.dart';
import 'api_client.dart';
import 'demo_generator.dart';
import 'printer_service.dart';

export 'printer_service.dart' show PrinterKind, PrinterKindX;

// =====================================================================
// Settings
// =====================================================================

/// Everything configurable on the tablet. Immutable; use [copyWith].
class AppSettings {
  const AppSettings({
    this.baseUrl = 'http://localhost:4100',
    this.token,
    this.restaurantName = 'Tacos & Co — Lyon 7e',
    this.demoMode = true,
    this.soundOn = true,
    this.autoAccept = false,
    this.prepMinutes = 15,
    this.uberOpen = true,
    this.deliverooOpen = true,
    this.rushMode = false,
    this.printerIp = '',
    this.printerPort = 9100,
    this.printerKind = PrinterKind.none,
    this.printerName = '',
    this.printerAddress = '',
    this.soundEscalation = true,
    this.courierLateSound = false,
    this.brandTones = const {},
    this.storefrontUrl = '',
    this.language = 'fr',
  });

  /// DirectoBack base URL, e.g. http://localhost:4100.
  final String baseUrl;

  /// Firebase ID token for the backend, when configured.
  final String? token;

  final String restaurantName;

  /// True = generated orders, no backend calls. Default on.
  final bool demoMode;

  /// Looping beep on new orders.
  final bool soundOn;

  /// Accept new orders automatically after a short delay.
  final bool autoAccept;

  /// Default preparation time quoted on accept (5–60 min).
  final int prepMinutes;

  /// Provider channels currently accepting orders.
  final bool uberOpen;
  final bool deliverooOpen;

  /// Coup de feu: demo arrivals come faster, UI can emphasise it.
  final bool rushMode;

  /// Kitchen receipt printer. [printerKind] says how it is reached:
  /// Wi-Fi (ESC/POS socket to [printerIp]:[printerPort]) or Bluetooth
  /// SPP ([printerAddress] = MAC). [printerName] is the label shown
  /// in Réglages (scan result name or IP).
  final String printerIp;
  final int printerPort;
  final PrinterKind printerKind;
  final String printerName;
  final String printerAddress;

  /// Repeat new-order alert every 30s, louder/faster, until acted on.
  final bool soundEscalation;

  /// Sound when a ready order waits >10 min for its courier.
  final bool courierLateSound;

  /// Per-brand alert tone (brand name -> 0 Grave / 1 Classique / 2 Aigu).
  final Map<String, int> brandTones;

  /// Direct-ordering storefront URL printed as QR on receipts.
  final String storefrontUrl;

  /// UI language: 'fr' (default) or 'ar' (nav/tabs, RTL).
  final String language;

  int toneForBrand(String brandName) => brandTones[brandName] ?? 1;

  /// True when a printer is selected and reachable in principle.
  bool get hasPrinter => switch (printerKind) {
        PrinterKind.none => false,
        PrinterKind.wifi => printerIp.trim().isNotEmpty,
        PrinterKind.bluetooth => printerAddress.trim().isNotEmpty,
      };

  /// Human label of the selected printer, for Réglages.
  String get printerLabel {
    if (!hasPrinter) return 'Aucune imprimante sélectionnée';
    if (printerName.trim().isNotEmpty) return printerName.trim();
    return printerKind == PrinterKind.bluetooth ? printerAddress : printerIp;
  }

  bool isOpen(Provider provider) => switch (provider) {
        Provider.uberEats => uberOpen,
        Provider.deliveroo => deliverooOpen,
      };

  /// Channels currently open, for demo arrivals.
  List<Provider> get openProviders => [
        if (uberOpen) Provider.uberEats,
        if (deliverooOpen) Provider.deliveroo,
      ];

  AppSettings copyWith({
    String? baseUrl,
    String? token,
    bool clearToken = false,
    String? restaurantName,
    bool? demoMode,
    bool? soundOn,
    bool? autoAccept,
    int? prepMinutes,
    bool? uberOpen,
    bool? deliverooOpen,
    bool? rushMode,
    String? printerIp,
    int? printerPort,
    PrinterKind? printerKind,
    String? printerName,
    String? printerAddress,
    bool? soundEscalation,
    bool? courierLateSound,
    Map<String, int>? brandTones,
    String? storefrontUrl,
    String? language,
  }) {
    return AppSettings(
      baseUrl: baseUrl ?? this.baseUrl,
      token: clearToken ? null : (token ?? this.token),
      restaurantName: restaurantName ?? this.restaurantName,
      demoMode: demoMode ?? this.demoMode,
      soundOn: soundOn ?? this.soundOn,
      autoAccept: autoAccept ?? this.autoAccept,
      prepMinutes: prepMinutes ?? this.prepMinutes,
      uberOpen: uberOpen ?? this.uberOpen,
      deliverooOpen: deliverooOpen ?? this.deliverooOpen,
      rushMode: rushMode ?? this.rushMode,
      printerIp: printerIp ?? this.printerIp,
      printerPort: printerPort ?? this.printerPort,
      printerKind: printerKind ?? this.printerKind,
      printerName: printerName ?? this.printerName,
      printerAddress: printerAddress ?? this.printerAddress,
      soundEscalation: soundEscalation ?? this.soundEscalation,
      courierLateSound: courierLateSound ?? this.courierLateSound,
      brandTones: brandTones ?? this.brandTones,
      storefrontUrl: storefrontUrl ?? this.storefrontUrl,
      language: language ?? this.language,
    );
  }
}

class SettingsNotifier extends StateNotifier<AppSettings> {
  SettingsNotifier(this._ref) : super(const AppSettings()) {
    _load();
  }

  final Ref _ref;

  /// True once the user changed something; a late SharedPreferences
  /// load must not stomp a change made in the first frames.
  bool _dirty = false;

  static const _prefix = 'directo.';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || _dirty) return;
      state = AppSettings(
        baseUrl: prefs.getString('${_prefix}baseUrl') ?? state.baseUrl,
        token: prefs.getString('${_prefix}token'),
        restaurantName:
            prefs.getString('${_prefix}restaurantName') ?? state.restaurantName,
        demoMode: prefs.getBool('${_prefix}demoMode') ?? state.demoMode,
        soundOn: prefs.getBool('${_prefix}soundOn') ?? state.soundOn,
        autoAccept: prefs.getBool('${_prefix}autoAccept') ?? state.autoAccept,
        prepMinutes: prefs.getInt('${_prefix}prepMinutes') ?? state.prepMinutes,
        uberOpen: prefs.getBool('${_prefix}uberOpen') ?? state.uberOpen,
        deliverooOpen:
            prefs.getBool('${_prefix}deliverooOpen') ?? state.deliverooOpen,
        rushMode: prefs.getBool('${_prefix}rushMode') ?? state.rushMode,
        printerIp: prefs.getString('${_prefix}printerIp') ?? state.printerIp,
        printerPort: prefs.getInt('${_prefix}printerPort') ?? state.printerPort,
        printerKind: PrinterKindX.fromStorage(
          prefs.getString('${_prefix}printerKind'),
        ),
        printerName:
            prefs.getString('${_prefix}printerName') ?? state.printerName,
        printerAddress:
            prefs.getString('${_prefix}printerAddress') ?? state.printerAddress,
        soundEscalation:
            prefs.getBool('${_prefix}soundEscalation') ?? state.soundEscalation,
        courierLateSound: prefs.getBool('${_prefix}courierLateSound') ??
            state.courierLateSound,
        brandTones: _decodeTones(prefs.getString('${_prefix}brandTones')),
        storefrontUrl:
            prefs.getString('${_prefix}storefrontUrl') ?? state.storefrontUrl,
        language: prefs.getString('${_prefix}language') ?? state.language,
      );
    } catch (_) {
      // No persistence available: defaults (demo mode) still work.
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final s = state;
      await Future.wait([
        prefs.setString('${_prefix}baseUrl', s.baseUrl),
        if (s.token == null)
          prefs.remove('${_prefix}token')
        else
          prefs.setString('${_prefix}token', s.token!),
        prefs.setString('${_prefix}restaurantName', s.restaurantName),
        prefs.setBool('${_prefix}demoMode', s.demoMode),
        prefs.setBool('${_prefix}soundOn', s.soundOn),
        prefs.setBool('${_prefix}autoAccept', s.autoAccept),
        prefs.setInt('${_prefix}prepMinutes', s.prepMinutes),
        prefs.setBool('${_prefix}uberOpen', s.uberOpen),
        prefs.setBool('${_prefix}deliverooOpen', s.deliverooOpen),
        prefs.setBool('${_prefix}rushMode', s.rushMode),
        prefs.setString('${_prefix}printerIp', s.printerIp),
        prefs.setInt('${_prefix}printerPort', s.printerPort),
        prefs.setString('${_prefix}printerKind', s.printerKind.storageValue),
        prefs.setString('${_prefix}printerName', s.printerName),
        prefs.setString('${_prefix}printerAddress', s.printerAddress),
        prefs.setBool('${_prefix}soundEscalation', s.soundEscalation),
        prefs.setBool('${_prefix}courierLateSound', s.courierLateSound),
        prefs.setString(
          '${_prefix}brandTones',
          s.brandTones.entries.map((e) => '${e.key}=${e.value}').join(';'),
        ),
        prefs.setString('${_prefix}storefrontUrl', s.storefrontUrl),
        prefs.setString('${_prefix}language', s.language),
      ]);
    } catch (_) {
      // Persistence is best-effort; in-memory state already applied.
    }
  }

  void _update(AppSettings next) {
    _dirty = true;
    state = next;
    unawaited(_persist());
  }

  /// Save the settings-screen fields. Only provided values change;
  /// pass [clearToken] to wipe the stored token.
  Future<void> save({
    String? baseUrl,
    String? token,
    bool clearToken = false,
    String? restaurantName,
    bool? demoMode,
    bool? soundOn,
    String? printerIp,
    int? printerPort,
    PrinterKind? printerKind,
    String? printerName,
    String? printerAddress,
  }) async {
    _update(state.copyWith(
      baseUrl: baseUrl,
      token: token,
      clearToken: clearToken,
      restaurantName: restaurantName,
      demoMode: demoMode,
      soundOn: soundOn,
      printerIp: printerIp,
      printerPort: printerPort,
      printerKind: printerKind,
      printerName: printerName,
      printerAddress: printerAddress,
    ));
    await _persist();
  }

  void setAutoAccept(bool value) => _update(state.copyWith(autoAccept: value));

  /// Clamped to 5–60; the UI stepper decides the increment.
  void setPrepMinutes(int minutes) =>
      _update(state.copyWith(prepMinutes: minutes.clamp(5, 60)));

  /// Open/pause a provider channel. In live mode this also fires
  /// the (assumed) backend endpoint, fire-and-forget: the local
  /// toggle is the source of truth on the tablet and a failed call
  /// must not block the kitchen. See DirectoApiClient.setProviderOpen.
  void setProviderOpen(Provider provider, bool open) {
    _update(switch (provider) {
      Provider.uberEats => state.copyWith(uberOpen: open),
      Provider.deliveroo => state.copyWith(deliverooOpen: open),
    });
    if (!state.demoMode) {
      unawaited(
        _ref
            .read(apiClientProvider)
            .setProviderOpen(provider, open)
            .catchError((_) {}),
      );
    }
  }

  void setRushMode(bool value) => _update(state.copyWith(rushMode: value));

  static Map<String, int> _decodeTones(String? raw) {
    if (raw == null || raw.isEmpty) return const {};
    final result = <String, int>{};
    for (final part in raw.split(';')) {
      final eq = part.lastIndexOf('=');
      if (eq <= 0) continue;
      final tone = int.tryParse(part.substring(eq + 1));
      if (tone != null) result[part.substring(0, eq)] = tone.clamp(0, 2);
    }
    return result;
  }

  void setSoundEscalation(bool value) =>
      _update(state.copyWith(soundEscalation: value));

  void setCourierLateSound(bool value) =>
      _update(state.copyWith(courierLateSound: value));

  void setBrandTone(String brandName, int tone) {
    _update(state.copyWith(
      brandTones: {...state.brandTones, brandName: tone.clamp(0, 2)},
    ));
  }

  void setStorefrontUrl(String url) =>
      _update(state.copyWith(storefrontUrl: url.trim()));

  void setLanguage(String language) =>
      _update(state.copyWith(language: language));

  /// Select the kitchen printer (scan result or manual entry).
  /// Applies and persists immediately — no separate save tap.
  void setPrinter({
    required PrinterKind kind,
    String name = '',
    String ip = '',
    int port = 9100,
    String address = '',
  }) {
    _update(state.copyWith(
      printerKind: kind,
      printerName: name,
      printerIp: ip,
      printerPort: port,
      printerAddress: address,
    ));
  }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, AppSettings>(
  (ref) => SettingsNotifier(ref),
);

/// API client rebuilt whenever the server URL or token changes.
final apiClientProvider = rp.Provider<DirectoApiClient>((ref) {
  final baseUrl = ref.watch(settingsProvider.select((s) => s.baseUrl));
  final token = ref.watch(settingsProvider.select((s) => s.token));
  return DirectoApiClient(baseUrl: baseUrl, token: token);
});

final alertServiceProvider = rp.Provider<AlertService>((ref) {
  final service = AlertService();
  ref.onDispose(service.dispose);
  return service;
});

// =====================================================================
// Store status (derived view over settings, for the top bar)
// =====================================================================

/// Open/pause + rush state as the top bar consumes it. Settings
/// remain the single source of truth; this just mirrors them.
class StoreStatus {
  const StoreStatus({
    required this.uberOpen,
    required this.deliverooOpen,
    required this.busy,
  });

  final bool uberOpen;
  final bool deliverooOpen;

  /// Rush mode ("coup de feu").
  final bool busy;
}

class StoreStatusNotifier extends StateNotifier<StoreStatus> {
  StoreStatusNotifier(this._ref)
      : super(_fromSettings(_ref.read(settingsProvider))) {
    _ref.listen<AppSettings>(settingsProvider, (_, next) {
      if (mounted) state = _fromSettings(next);
    });
  }

  final Ref _ref;

  static StoreStatus _fromSettings(AppSettings s) => StoreStatus(
        uberOpen: s.uberOpen,
        deliverooOpen: s.deliverooOpen,
        busy: s.rushMode,
      );

  void toggleUber() => _ref
      .read(settingsProvider.notifier)
      .setProviderOpen(Provider.uberEats, !state.uberOpen);

  void toggleDeliveroo() => _ref
      .read(settingsProvider.notifier)
      .setProviderOpen(Provider.deliveroo, !state.deliverooOpen);

  void toggleBusy() =>
      _ref.read(settingsProvider.notifier).setRushMode(!state.busy);
}

final storeStatusProvider =
    StateNotifierProvider<StoreStatusNotifier, StoreStatus>(
  (ref) => StoreStatusNotifier(ref),
);

// =====================================================================
// Orders
// =====================================================================

class OrdersState {
  const OrdersState({
    this.orders = const [],
    this.online = true,
    this.lastSync,
    this.error,
    this.selectedId,
    this.filter = OrderFilter.enCours,
    this.demoOffline = false,
    this.demoMode = true,
    this.queuedCount = 0,
  });

  final List<KitchenOrder> orders;

  /// Backend reachable (live mode) / not simulating an outage (demo).
  final bool online;

  /// Last successful poll, live mode only.
  final DateTime? lastSync;

  /// Last error worth showing, French, or null.
  final String? error;

  final String? selectedId;
  final OrderFilter filter;

  /// Demo-only simulated outage: arrivals pause, banner shows.
  final bool demoOffline;

  /// Mirrors settings.demoMode so widgets watching only orders
  /// can still badge demo data.
  final bool demoMode;

  /// Offline actions waiting to replay (live mode banner).
  final int queuedCount;

  /// Orders under the active filter tab, newest first.
  List<KitchenOrder> get filtered {
    final result = orders.where(filter.matches).toList()
      ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
    return result;
  }

  int countFor(OrderFilter f) => orders.where(f.matches).length;

  int get nouvellesCount =>
      orders.where((o) => o.status == OrderStatus.nouvelle).length;

  /// Lane views, oldest first (kitchen FIFO: longest-waiting on top).
  List<KitchenOrder> _lane(OrderStatus status) =>
      orders.where((o) => o.status == status).toList()
        ..sort((a, b) => a.receivedAt.compareTo(b.receivedAt));

  List<KitchenOrder> get nouvelles => _lane(OrderStatus.nouvelle);
  List<KitchenOrder> get preparation => _lane(OrderStatus.preparation);
  List<KitchenOrder> get pretes => _lane(OrderStatus.prete);

  /// Orders received today (local date), any status.
  int get todayCount {
    final now = DateTime.now();
    return orders.where((o) {
      final r = o.receivedAt;
      return r.year == now.year && r.month == now.month && r.day == now.day;
    }).length;
  }

  /// The order shown in the detail pane: the explicit selection if
  /// it still exists, else the first order under the active filter.
  KitchenOrder? get selected {
    if (selectedId != null) {
      for (final order in orders) {
        if (order.id == selectedId) return order;
      }
    }
    final visible = filtered;
    return visible.isEmpty ? null : visible.first;
  }

  OrdersState copyWith({
    List<KitchenOrder>? orders,
    bool? online,
    DateTime? lastSync,
    String? error,
    bool clearError = false,
    String? selectedId,
    bool clearSelected = false,
    OrderFilter? filter,
    bool? demoOffline,
    bool? demoMode,
    int? queuedCount,
  }) {
    return OrdersState(
      orders: orders ?? this.orders,
      online: online ?? this.online,
      lastSync: lastSync ?? this.lastSync,
      error: clearError ? null : (error ?? this.error),
      selectedId: clearSelected ? null : (selectedId ?? this.selectedId),
      filter: filter ?? this.filter,
      demoOffline: demoOffline ?? this.demoOffline,
      demoMode: demoMode ?? this.demoMode,
      queuedCount: queuedCount ?? this.queuedCount,
    );
  }
}

/// One API action that failed (offline) and awaits retry.
class _PendingAction {
  _PendingAction(this.description, this.run);

  final String description;
  final Future<void> Function() run;

  /// Flush failures so far. Re-queued once, then dropped.
  int attempts = 0;
}

class OrdersNotifier extends StateNotifier<OrdersState> {
  OrdersNotifier(this._ref) : super(const OrdersState()) {
    final settings = _ref.read(settingsProvider);
    _demoMode = settings.demoMode;
    if (_demoMode) {
      _startDemo();
    } else {
      state = state.copyWith(demoMode: false);
      _startPolling();
    }

    _watchdog = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _watchdogTick(),
    );

    _ref.listen<AppSettings>(settingsProvider, (previous, next) {
      if (!mounted || previous == null) return;
      if (next.demoMode != _demoMode) {
        _switchMode(next.demoMode);
      } else if (_demoMode && next.rushMode != previous.rushMode) {
        _scheduleArrival(); // new cadence applies from now
      }
    });
  }

  final Ref _ref;
  final DemoOrderGenerator _demo = DemoOrderGenerator();

  bool _demoMode = true;

  /// One timer drives either demo arrivals or live polling,
  /// rescheduled after every tick so cadence/backoff can change.
  Timer? _timer;
  final List<Timer> _autoAcceptTimers = [];

  /// 30s tick: sound escalation for unaccepted orders +
  /// courier-late checks for ready orders.
  Timer? _watchdog;
  int _escalationLevel = 0;
  final Set<String> _courierLateAlerted = {};

  bool _pollInFlight = false;

  /// Poll delay after failures: 5s, doubling to a 30s ceiling.
  int _backoffSeconds = 5;

  /// Ids seen on previous polls, to spot brand-new orders.
  /// Null until the first successful poll (which must not ring
  /// for orders that were already waiting before app start).
  Set<String>? _knownIds;

  final List<_PendingAction> _queue = [];

  static const Duration _pollInterval = Duration(seconds: 5);
  static const Duration _autoAcceptDelay = Duration(milliseconds: 900);

  AppSettings get _settings => _ref.read(settingsProvider);
  AlertService get _alert => _ref.read(alertServiceProvider);

  // ------------------------------------------------------------------
  // Mode switching
  // ------------------------------------------------------------------

  void _switchMode(bool demo) {
    _demoMode = demo;
    _timer?.cancel();
    _queue.clear();
    _knownIds = null;
    _backoffSeconds = 5;
    unawaited(_alert.stopAlert());
    if (demo) {
      _startDemo();
    } else {
      state = const OrdersState(demoMode: false);
      _startPolling();
    }
  }

  /// Settings-screen convenience: flip demo mode through settings
  /// (the settings listener above performs the actual switch).
  void setDemoMode(bool demo) {
    if (demo == _settings.demoMode) return;
    unawaited(_ref.read(settingsProvider.notifier).save(demoMode: demo));
  }

  // ------------------------------------------------------------------
  // Demo mode
  // ------------------------------------------------------------------

  void _startDemo() {
    final orders = _demo.seedOrders(DateTime.now());
    KitchenOrder? firstNouvelle;
    for (final order in orders) {
      if (order.status == OrderStatus.nouvelle) {
        firstNouvelle = order;
        break;
      }
    }
    state = OrdersState(
      orders: orders,
      online: true,
      selectedId: firstNouvelle?.id,
      demoMode: true,
    );
    _scheduleArrival();
  }

  void _scheduleArrival() {
    _timer?.cancel();
    if (!_demoMode) return;
    final seconds = _settings.rushMode ? 8 : 20;
    _timer = Timer(Duration(seconds: seconds), () {
      _arrive();
      _scheduleArrival();
    });
  }

  /// One demo arrival. Skips silently when simulating an outage or
  /// when both provider channels are paused.
  void _arrive() {
    if (!mounted || !_demoMode || state.demoOffline) return;
    final open = _settings.openProviders;
    if (open.isEmpty) return;
    if (!_ref.read(brandsProvider.notifier).anyOpen) return;
    _insertNewOrder(_demo.nextOrder(
      openProviders: open,
      now: DateTime.now(),
      prepMinutes: _settings.prepMinutes,
    ));
  }

  /// Immediate demo arrival (demo button). If both channels are
  /// paused it still produces an order — the button exists to show
  /// the flow, not to test pause logic.
  void addDemoOrder() {
    if (!_demoMode) return;
    final open = _settings.openProviders;
    _insertNewOrder(_demo.nextOrder(
      openProviders: open.isEmpty ? Provider.values : open,
      now: DateTime.now(),
      prepMinutes: _settings.prepMinutes,
    ));
  }

  /// Simulate/restore a connection outage in demo mode.
  void toggleDemoOffline() {
    if (!_demoMode) return;
    final offline = !state.demoOffline;
    state = state.copyWith(demoOffline: offline, online: !offline);
  }

  // ------------------------------------------------------------------
  // Live polling
  // ------------------------------------------------------------------

  void _startPolling() {
    _timer?.cancel();
    unawaited(_poll());
  }

  void _schedulePoll(Duration delay) {
    _timer?.cancel();
    if (_demoMode) return;
    _timer = Timer(delay, () => unawaited(_poll()));
  }

  /// Manual refresh: poll now instead of waiting for the timer.
  /// No-op in demo mode.
  void refresh() {
    if (_demoMode) return;
    _timer?.cancel();
    unawaited(_poll());
  }

  Future<void> _poll() async {
    if (_demoMode || _pollInFlight) return;
    _pollInFlight = true;
    try {
      final fetched = await _ref.read(apiClientProvider).fetchOrders();
      if (!mounted || _demoMode) return;

      final known = _knownIds;
      final brandNew = known == null
          ? const <KitchenOrder>[]
          : fetched
              .where((o) =>
                  !known.contains(o.id) && o.status == OrderStatus.nouvelle)
              .toList();
      _knownIds = fetched.map((o) => o.id).toSet();

      // Replace with server truth, keeping the selection if the
      // selected order still exists. Note: optimistic updates for
      // still-queued offline actions are overwritten here; the
      // queue flush below replays them server-side and the next
      // poll reflects them again. Brief flicker, no lost action.
      final selectedStillThere = fetched.any((o) => o.id == state.selectedId);
      state = state.copyWith(
        orders: fetched,
        online: true,
        lastSync: DateTime.now(),
        clearError: true,
        clearSelected: !selectedStillThere,
      );
      _backoffSeconds = 5;

      for (final order in brandNew) {
        _announceNewOrder(order);
      }
      await _flushQueue();
      _schedulePoll(_pollInterval);
    } catch (e) {
      if (!mounted || _demoMode) return;
      state = state.copyWith(
        online: false,
        error: e is ApiException ? e.message : 'Connexion au serveur perdue',
      );
      _schedulePoll(Duration(seconds: _backoffSeconds));
      _backoffSeconds = (_backoffSeconds * 2).clamp(5, 30);
    } finally {
      _pollInFlight = false;
    }
  }

  /// Replay queued offline actions after a successful poll.
  /// Each action is re-queued once on failure, then dropped with
  /// an error surfaced — silently retrying forever would replay
  /// stale kitchen actions (e.g. accepting a long-dead order).
  Future<void> _flushQueue() async {
    if (_queue.isEmpty) return;
    final pending = List<_PendingAction>.of(_queue);
    _queue.clear();
    for (final action in pending) {
      try {
        await action.run();
      } catch (_) {
        action.attempts++;
        if (action.attempts >= 2) {
          if (mounted) {
            state = state.copyWith(
              error: 'Action abandonnée : ${action.description}',
            );
          }
        } else {
          _queue.add(action);
        }
      }
    }
    if (mounted) state = state.copyWith(queuedCount: _queue.length);
  }

  // ------------------------------------------------------------------
  // New-order announcement (alert + auto-accept), shared by modes
  // ------------------------------------------------------------------

  void _insertNewOrder(KitchenOrder order) {
    final current = state.selected;
    final stealSelection = current == null || current.status.isDone;
    state = state.copyWith(
      orders: [order, ...state.orders],
      selectedId: stealSelection ? order.id : state.selectedId,
    );
    _announceNewOrder(order);
  }

  void _announceNewOrder(KitchenOrder order) {
    if (_settings.soundOn) {
      unawaited(_alert.newOrderAlert(
        tone: _settings.toneForBrand(order.brandName),
      ));
    }
    // Heads-up + sound when backgrounded / screen off.
    unawaited(BackgroundService.notifyNewOrder(order));
    if (_settings.autoAccept) {
      _autoAcceptTimers.add(Timer(_autoAcceptDelay, () {
        if (!mounted) return;
        KitchenOrder? still;
        for (final candidate in state.orders) {
          if (candidate.id == order.id) {
            still = candidate;
            break;
          }
        }
        if (still != null && still.status == OrderStatus.nouvelle) {
          unawaited(accept(order.id, _settings.prepMinutes));
        }
      }));
    }
  }

  void _stopAlertIfQueueClear() {
    if (state.nouvellesCount == 0) {
      _escalationLevel = 0;
      unawaited(_alert.stopAlert());
    }
  }

  /// Every 30s: re-alert unaccepted orders with rising urgency
  /// (volume + pitch), and warn once per courier-late order.
  void _watchdogTick() {
    if (!mounted) return;
    final settings = _settings;
    final nouvelles =
        state.orders.where((o) => o.status == OrderStatus.nouvelle).toList();
    if (nouvelles.isNotEmpty && settings.soundOn && settings.soundEscalation) {
      _escalationLevel++;
      final tone = settings.toneForBrand(nouvelles.first.brandName);
      unawaited(_alert.newOrderAlert(
        tone: (tone + (_escalationLevel >= 2 ? 1 : 0)).clamp(0, 2),
        volume: (0.7 + _escalationLevel * 0.15).clamp(0.0, 1.0),
        force: true,
      ));
      unawaited(BackgroundService.notifyNewOrder(nouvelles.first));
    }
    if (settings.courierLateSound && settings.soundOn) {
      for (final order in state.orders) {
        if (order.courierLate && !_courierLateAlerted.contains(order.id)) {
          _courierLateAlerted.add(order.id);
          unawaited(_alert.playBurst(tone: 0));
          unawaited(BackgroundService.notifyNewOrder(order));
        }
      }
    }
  }

  // ------------------------------------------------------------------
  // Selection & filter
  // ------------------------------------------------------------------

  void select(String id) => state = state.copyWith(selectedId: id);

  void setFilter(OrderFilter filter) => state = state.copyWith(filter: filter);

  // ------------------------------------------------------------------
  // Actions (optimistic; API follows in live mode)
  // ------------------------------------------------------------------

  Future<void> accept(String id, int prepMinutes) {
    _updateOrder(
      id,
      (o) => o.copyWith(
        status: OrderStatus.preparation,
        prepMinutes: prepMinutes,
        promisedAt: DateTime.now().add(Duration(minutes: prepMinutes)),
      ),
    );
    _stopAlertIfQueueClear();
    return _runRemote(
      'acceptation de la commande',
      () => _ref.read(apiClientProvider).acceptOrder(id, prepMinutes),
    );
  }

  Future<void> reject(String id, String reason) {
    _updateOrder(id, (o) => o.copyWith(status: OrderStatus.refusee));
    _stopAlertIfQueueClear();
    return _runRemote(
      'refus de la commande',
      () => _ref.read(apiClientProvider).rejectOrder(id, reason),
    );
  }

  Future<void> markReady(String id) {
    _updateOrder(
      id,
      (o) => o.copyWith(status: OrderStatus.prete, readyAt: DateTime.now()),
    );
    return _runRemote(
      'commande prête',
      () => _ref.read(apiClientProvider).readyOrder(id),
    );
  }

  Future<void> markHandoff(String id) {
    _updateOrder(id, (o) => o.copyWith(status: OrderStatus.terminee));
    return _runRemote(
      'remise au livreur',
      () => _ref.read(apiClientProvider).handoffOrder(id),
    );
  }

  void _updateOrder(String id, KitchenOrder Function(KitchenOrder) update) {
    state = state.copyWith(
      orders: [
        for (final order in state.orders)
          if (order.id == id) update(order) else order,
      ],
    );
  }

  /// In demo mode actions are local only (the UI shows its toast).
  /// In live mode a failed call queues the action for the next
  /// successful poll and flips the board offline.
  Future<void> _runRemote(
    String description,
    Future<void> Function() call,
  ) async {
    if (_demoMode) return;
    try {
      await call();
    } catch (e) {
      _queue.add(_PendingAction(description, call));
      if (mounted) state = state.copyWith(queuedCount: _queue.length);
      if (mounted) {
        state = state.copyWith(
          online: false,
          error: e is ApiException
              ? e.message
              : 'Action mise en attente : $description',
        );
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _watchdog?.cancel();
    for (final timer in _autoAcceptTimers) {
      timer.cancel();
    }
    super.dispose();
  }
}

final ordersProvider = StateNotifierProvider<OrdersNotifier, OrdersState>(
  (ref) => OrdersNotifier(ref),
);

// =====================================================================
// Menu
// =====================================================================

class MenuNotifier extends StateNotifier<List<MenuItem>> {
  MenuNotifier(this._ref) : super(DemoOrderGenerator().seedMenu());

  final Ref _ref;

  /// Flip one dish disponible/épuisé. Optimistic; in live mode the
  /// assumed availability endpoint is called fire-and-forget and
  /// errors are swallowed (local state stands until the backend
  /// route exists — see DirectoApiClient.setMenuAvailability).
  void toggle(String id) {
    MenuItem? changed;
    state = [
      for (final item in state)
        if (item.id == id)
          changed = item.copyWith(available: !item.available)
        else
          item,
    ];
    final item = changed;
    if (item != null && !_ref.read(settingsProvider).demoMode) {
      unawaited(
        _ref
            .read(apiClientProvider)
            .setMenuAvailability(item.id, item.available)
            .catchError((_) {}),
      );
    }
  }
}

final menuProvider = StateNotifierProvider<MenuNotifier, List<MenuItem>>(
  (ref) => MenuNotifier(ref),
);

// =====================================================================
// Brands (multi-brand kitchen: pause per storefront)
// =====================================================================

class BrandsNotifier extends StateNotifier<List<Brand>> {
  BrandsNotifier() : super(demoBrands) {
    _load();
  }

  static const _prefix = 'directo.brandOpen.';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      state = [
        for (final brand in state)
          brand.copyWith(
            open: prefs.getBool('$_prefix${brand.id}') ?? brand.open,
          ),
      ];
    } catch (_) {
      // Defaults (all open) still work without persistence.
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        for (final brand in state)
          prefs.setBool('$_prefix${brand.id}', brand.open),
      ]);
    } catch (_) {
      // Best-effort.
    }
  }

  void setOpen(String id, bool open) {
    state = [
      for (final brand in state)
        if (brand.id == id) brand.copyWith(open: open) else brand,
    ];
    unawaited(_persist());
  }

  /// "Suspendre toutes les marques" / reopen everything.
  void setAllOpen(bool open) {
    state = [for (final brand in state) brand.copyWith(open: open)];
    unawaited(_persist());
  }

  bool get anyOpen => state.any((b) => b.open);
  bool get allOpen => state.every((b) => b.open);
}

final brandsProvider = StateNotifierProvider<BrandsNotifier, List<Brand>>(
  (ref) => BrandsNotifier(),
);
