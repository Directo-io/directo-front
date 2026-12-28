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

import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;
import 'package:riverpod/riverpod.dart' as rp show Provider;
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/order.dart';
import '../domain/refund.dart';
import 'alert_service.dart';
import 'background_service.dart';
import 'api_client.dart';
import 'auth_service.dart';
import 'demo_generator.dart';
import 'printer_service.dart';

export 'printer_service.dart' show PrinterKind, PrinterKindX;

// =====================================================================
// Settings
// =====================================================================

/// Everything configurable on the tablet. Immutable; use [copyWith].
class AppSettings {
  const AppSettings({
    this.baseUrl = 'https://directo-tablet-sandbox.onrender.com',
    this.accountId = '',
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
    this.supplierReminder = false,
    this.supplierName = '',
    this.supplierCutoff = '16:00',
    this.rememberedEmail = '',
    this.themeMode = 'system',
    this.ordersLayout = 'cards',
    this.ordersDensity = 'comfortable',
    this.kitchenMode = false,
    this.activeLocation = '',
  });

  /// DirectoBack base URL. Default = Render sandbox (no /api),
  /// editable in Réglages for production. Free Render instance
  /// sleeps after 15 min idle — first poll may cold-start.
  final String baseUrl;

  /// DirectoBack account id (owner brands/stores routes).
  /// Empty until a /me endpoint exists (pending Astra).
  final String accountId;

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

  /// Supplier order cut-off reminder (e.g. order before 16:00).
  final bool supplierReminder;
  final String supplierName;

  /// "HH:mm" local cut-off time.
  final String supplierCutoff;

  /// Last login e-mail (prefill only; password/session stay in
  /// Firebase Auth persistence, never stored by the app).
  final String rememberedEmail;
  final String themeMode; // system|light|dark
  final String ordersLayout; // cards|list
  final String ordersDensity; // comfortable|compact
  final bool kitchenMode;
  final String activeLocation;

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
    String? accountId,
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
    bool? supplierReminder,
    String? supplierName,
    String? supplierCutoff,
    String? rememberedEmail,
    String? themeMode,
    String? ordersLayout,
    String? ordersDensity,
    bool? kitchenMode,
    String? activeLocation,
  }) {
    return AppSettings(
      baseUrl: baseUrl ?? this.baseUrl,
      accountId: accountId ?? this.accountId,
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
      supplierReminder: supplierReminder ?? this.supplierReminder,
      supplierName: supplierName ?? this.supplierName,
      supplierCutoff: supplierCutoff ?? this.supplierCutoff,
      rememberedEmail: rememberedEmail ?? this.rememberedEmail,
      themeMode: themeMode ?? this.themeMode,
      ordersLayout: ordersLayout ?? this.ordersLayout,
      ordersDensity: ordersDensity ?? this.ordersDensity,
      kitchenMode: kitchenMode ?? this.kitchenMode,
      activeLocation: activeLocation ?? this.activeLocation,
    );
  }
}

class SettingsNotifier extends StateNotifier<AppSettings> {
  SettingsNotifier(this._ref) : super(AppSettings()) {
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
      // Migration: installs that persisted the old sandbox ngrok
      // default move to the stable Render URL. A user-edited URL
      // (anything else) is kept as-is.
      final storedBaseUrl = prefs.getString('${_prefix}baseUrl');
      state = AppSettings(
        baseUrl:
            storedBaseUrl == 'https://rosy-cardiac-idealness.ngrok-free.dev'
                ? state.baseUrl
                : (storedBaseUrl ?? state.baseUrl),
        accountId: prefs.getString('${_prefix}accountId') ?? '',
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
        supplierReminder: prefs.getBool('${_prefix}supplierReminder') ??
            state.supplierReminder,
        supplierName:
            prefs.getString('${_prefix}supplierName') ?? state.supplierName,
        supplierCutoff:
            prefs.getString('${_prefix}supplierCutoff') ?? state.supplierCutoff,
        rememberedEmail: prefs.getString('${_prefix}rememberedEmail') ?? '',
        themeMode: prefs.getString('${_prefix}themeMode') ?? 'system',
        ordersLayout: prefs.getString('${_prefix}ordersLayout') ?? 'cards',
        ordersDensity: prefs.getString('${_prefix}ordersDensity') ?? 'comfortable',
        kitchenMode: prefs.getBool('${_prefix}kitchenMode.${(prefs.getString('${_prefix}accountId') ?? '').isEmpty ? 'demo' : prefs.getString('${_prefix}accountId')}') ?? false,
        activeLocation: prefs.getString('${_prefix}activeLocation') ?? '',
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
        prefs.setString('${_prefix}accountId', s.accountId),
        // Legacy manual token: wiped, Firebase Auth only.
        prefs.remove('${_prefix}token'),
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
        prefs.setBool('${_prefix}supplierReminder', s.supplierReminder),
        prefs.setString('${_prefix}supplierName', s.supplierName),
        prefs.setString('${_prefix}supplierCutoff', s.supplierCutoff),
        prefs.setString('${_prefix}rememberedEmail', s.rememberedEmail),
        prefs.setString('${_prefix}themeMode', s.themeMode),
        prefs.setString('${_prefix}ordersLayout', s.ordersLayout),
        prefs.setString('${_prefix}ordersDensity', s.ordersDensity),
        prefs.setBool('${_prefix}kitchenMode.${s.accountId.isEmpty ? 'demo' : s.accountId}', s.kitchenMode),
        prefs.setString('${_prefix}activeLocation', s.activeLocation),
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

  /// Save the settings-screen fields. Only provided values change.
  Future<void> save({
    String? baseUrl,
    String? accountId,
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
      accountId: accountId,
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

  /// Instant autosave (no Enregistrer hunt): demo toggle and
  /// sound apply + persist the moment they flip.
  void setDemoMode(bool value) => _update(state.copyWith(demoMode: value));

  void setSoundOn(bool value) => _update(state.copyWith(soundOn: value));

  void setRememberedEmail(String email) =>
      _update(state.copyWith(rememberedEmail: email.trim()));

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

  void setThemeMode(String v)=>_update(state.copyWith(themeMode:v));
  void setOrdersLayout(String v)=>_update(state.copyWith(ordersLayout:v));
  void setOrdersDensity(String v)=>_update(state.copyWith(ordersDensity:v));
  void setKitchenMode(bool v)=>_update(state.copyWith(kitchenMode:v));
  void setActiveLocation(String v)=>_update(state.copyWith(activeLocation:v));
  void setRushMode(bool value) => _update(state.copyWith(rushMode: value));

  static Map<String, int> _decodeTones(String? raw) {
    if (raw == null || raw.isEmpty) return {};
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

  void setSupplierReminder(bool value) =>
      _update(state.copyWith(supplierReminder: value));

  void setSupplier({String? name, String? cutoff}) => _update(
        state.copyWith(supplierName: name?.trim(), supplierCutoff: cutoff),
      );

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

/// Firebase Auth (only live auth path; demo bypasses it).
final authServiceProvider = rp.Provider<AuthService>((ref) => AuthService());

/// True once Firebase initialised (dart-define config or
/// google-services.json). False = login disabled, demo only.
final firebaseReadyProvider = FutureProvider<bool>(
  (ref) => ref.watch(authServiceProvider).init(),
);

/// Signed-in Firebase user, or null. Drives the auth gate.
final authStateProvider = StreamProvider<User?>((ref) async* {
  final auth = ref.watch(authServiceProvider);
  await auth.init();
  yield* auth.authStateChanges();
});

/// API client rebuilt when the server URL changes. Bearer token
/// comes fresh from Firebase Auth on every request (getIdToken
/// auto-refreshes); no manual token anywhere.
final apiClientProvider = rp.Provider<DirectoApiClient>((ref) {
  final baseUrl = ref.watch(settingsProvider.select((s) => s.baseUrl));
  final auth = ref.watch(authServiceProvider);
  return DirectoApiClient(
    baseUrl: baseUrl,
    tokenProvider: () => auth.idToken(),
    onUnauthorized: auth.signOut,
  );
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

  /// Orders under the active tab, newest first. Commandes has no
  /// brand filter: every marque stays visible, with the brand name
  /// printed on each order row (RusHour pattern). Historique keeps
  /// its own brand filter.
  List<KitchenOrder> filteredFor() {
    final result = orders
        .where((o) => filter.matches(o))
        // Stale open orders (>6h) leave En cours entirely.
        .where((o) => filter != OrderFilter.enCours || !o.isStale)
        .toList()
      ..sort((a, b) {
        if (filter == OrderFilter.enCours) {
          // Immediate first (newest first), then scheduled-quiet
          // by fire time. Due scheduled counts as immediate.
          final aq = a.scheduledQuiet, bq = b.scheduledQuiet;
          if (aq != bq) return aq ? 1 : -1;
          if (aq && bq) return a.scheduledFor!.compareTo(b.scheduledFor!);
        }
        return b.receivedAt.compareTo(a.receivedAt);
      });
    return result;
  }

  int get staleCount => orders.where((o) => o.isStale).length;

  List<KitchenOrder> get filtered => filteredFor();

  int countFor(OrderFilter f) => orders
      .where(f.matches)
      .where((o) => f != OrderFilter.enCours || !o.isStale)
      .length;

  int get nouvellesCount => orders
      .where((o) => o.status == OrderStatus.nouvelle && o.alertDue)
      .length;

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
  OrdersNotifier(this._ref) : super(OrdersState()) {
    final settings = _ref.read(settingsProvider);
    _demoMode = settings.demoMode;
    if (_demoMode) {
      _startDemo();
    } else {
      state = state.copyWith(demoMode: false);
      _startPolling();
    }

    _watchdog = Timer.periodic(
      Duration(seconds: 30),
      (_) => _watchdogTick(),
    );

    // Account switch: never show the previous restaurant's orders.
    String? lastUid = _ref.read(authServiceProvider).currentUser?.uid;
    _ref.listen(authStateProvider, (previous, next) {
      final uid = next.valueOrNull?.uid;
      if (!mounted || uid == lastUid) return;
      lastUid = uid;
      _queue.clear();
      _knownIds = null;
      if (_demoMode) {
        _startDemo();
      } else {
        state = OrdersState(demoMode: false);
        if (uid != null) _startPolling();
      }
    });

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
  final Set<String> _scheduledAlerted = {};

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
      state = OrdersState(demoMode: false);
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
    final brands = _ref.read(brandsProvider);
    if (!brands.any((b) => b.open)) return;
    _insertNewOrder(_demo.nextOrder(
      openProviders: open,
      now: DateTime.now(),
      prepMinutes: _settings.prepMinutes,
      openBrands: brands,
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
      openBrands: _ref.read(brandsProvider),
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
      _ref.read(brandsProvider.notifier).syncFromOrders(fetched);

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

  int _toneForOrder(KitchenOrder order) {
    for (final brand in _ref.read(brandsProvider)) {
      if (order.matchesBrand(brand.id, name: brand.name)) return brand.tone;
    }
    return _settings.toneForBrand(order.brandName);
  }

  void _announceNewOrder(KitchenOrder order) {
    // Scheduled: stay quiet until 15 min before fire time;
    // watchdog announces then. Stale never rings.
    if (!order.alertDue) return;
    _scheduledAlerted.add(order.id);
    if (_settings.soundOn) {
      unawaited(_alert.newOrderAlert(tone: _toneForOrder(order)));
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
    // Scheduled orders entering their 15-min window ring now.
    for (final order in state.orders) {
      if (order.status == OrderStatus.nouvelle &&
          order.isScheduled &&
          order.alertDue &&
          !_scheduledAlerted.contains(order.id)) {
        _announceNewOrder(order);
      }
    }
    final nouvelles = state.orders
        .where((o) => o.status == OrderStatus.nouvelle && o.alertDue)
        .toList();
    if (nouvelles.isNotEmpty && settings.soundOn && settings.soundEscalation) {
      _escalationLevel++;
      final tone = _toneForOrder(nouvelles.first);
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

  /// Cancel an accepted (preparing) order with a reason.
  Future<void> cancelAccepted(String id, String reason) {
    _updateOrder(id, (o) => o.copyWith(status: OrderStatus.refusee));
    _stopAlertIfQueueClear();
    return _runRemote(
      'annulation de la commande',
      () => _ref.read(apiClientProvider).cancelOrder(id, reason),
    );
  }

  /// Deliveroo prep stage (En préparation → Emballage).
  Future<void> setPrepStage(String id, PrepStage stage) {
    _updateOrder(id, (o) => o.copyWith(prepStage: stage));
    return _runRemote(
      'étape de préparation',
      () => _ref.read(apiClientProvider).setPrepStage(id, stage),
    );
  }

  /// Actualiser one order: Deliveroo orders first send the
  /// sync-status ack (JSON {} body), then GET /orders/:id
  /// replaces the local copy with backend truth.
  Future<void> syncOrder(String id) async {
    if (_demoMode) return;
    Provider? provider;
    for (final o in state.orders) {
      if (o.id == id) provider = o.provider;
    }
    final api = _ref.read(apiClientProvider);
    if (provider == Provider.deliveroo) {
      await api.sendSyncStatus(id, emptyBody: true);
    }
    final fresh = await api.fetchOrder(id);
    if (mounted) _updateOrder(id, (_) => fresh);
    refresh();
  }

  /// Commandes Actualiser: refetch the orders list only.
  /// sync-orders is platform-admin only — never from the tablet.
  /// Demo simulates one new order arriving.
  Future<int> refreshOrders() async {
    if (_demoMode) {
      addDemoOrder();
      return 1;
    }
    final before = state.orders.length;
    refresh();
    return before;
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
    Provider? provider;
    for (final o in state.orders) {
      if (o.id == id) provider = o.provider;
    }
    _updateOrder(id, (o) => o.copyWith(status: OrderStatus.terminee));
    return _runRemote(
      'remise au livreur',
      () => _ref.read(apiClientProvider).handoffOrder(id, provider: provider),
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

class MenuNotifier extends StateNotifier<Map<String, List<MenuItem>>> {
  MenuNotifier(this._ref, {Future<void> Function(MenuItem)? remoteToggle})
      : _remoteToggle = remoteToggle,
        super(DemoOrderGenerator().seedMenusByBrand()) {
    final ref = _ref;
    if (ref != null) {
      ref.listen<AppSettings>(settingsProvider, (previous, next) {
        if (!mounted || previous == null) return;
        if (next.demoMode != previous.demoMode ||
            next.accountId != previous.accountId ||
            next.baseUrl != previous.baseUrl) {
          if (next.demoMode) {
            state = DemoOrderGenerator().seedMenusByBrand();
          } else {
            state = const {};
            unawaited(refreshFromBackend());
          }
        }
      });
      ref.listen<List<Brand>>(brandsProvider, (previous, next) {
        if (!mounted || ref.read(settingsProvider).demoMode) return;
        final before = (previous ?? []).map((b) => b.id).join(',');
        final after = next.map((b) => b.id).join(',');
        if (before != after) unawaited(refreshFromBackend());
      });
      if (!ref.read(settingsProvider).demoMode) {
        unawaited(refreshFromBackend());
      }
    }
  }

  final Ref? _ref;
  final Future<void> Function(MenuItem)? _remoteToggle;
  bool _refreshing = false;

  List<MenuItem> itemsFor(String brandId) => state[brandId] ?? [];

  /// Live: GET menu per brand (TABLET_MENU.md). Demo seed is
  /// cleared first so live never shows fake catalogs.
  Future<String?> refreshFromBackend() async {
    final ref = _ref;
    if (ref == null || ref.read(settingsProvider).demoMode) return null;
    final accountId = ref.read(settingsProvider).accountId.trim();
    if (accountId.isEmpty) return 'Compte non configuré dans Réglages.';
    if (_refreshing) return null;
    if (!ref.read(brandsProvider.notifier).fromBackend) return null;
    _refreshing = true;
    try {
      final api = ref.read(apiClientProvider);
      final next = <String, List<MenuItem>>{};
      for (final brand in ref.read(brandsProvider)) {
        next[brand.id] = await api.fetchMenu(accountId, brand.id);
      }
      if (mounted && !ref.read(settingsProvider).demoMode) state = next;
      return null;
    } catch (e) {
      return e is ApiException
          ? 'Menu non chargé : ${e.message}'
          : 'Menu non chargé. Réessayez.';
    } finally {
      _refreshing = false;
    }
  }

  /// Flip disponible/épuisé, scope all. Optimistic, then PATCH
  /// (success checked even on 200) and re-read menu; 409 also
  /// re-reads instead of trusting local state. Rollback on fail.
  Future<String?> toggle(String brandId, String itemId, {String scope = 'all'}) async {
    MenuItem? changed;
    final next = [
      for (final item in itemsFor(brandId))
        if (item.id == itemId)
          changed = item.copyWith(available: !item.available)
        else
          item,
    ];
    if (changed == null) return null;
    state = {...state, brandId: next};
    final item = changed;
    final ref = _ref;
    if (ref != null && ref.read(settingsProvider).demoMode) return null;
    try {
      if (_remoteToggle != null) {
        await _remoteToggle(item);
      } else if (ref != null) {
        await ref
            .read(apiClientProvider)
            .setMenuAvailability(item.id, item.available, scope: scope);
        await refreshFromBackend();
      }
      return null;
    } catch (e) {
      if (e is ApiException && e.statusCode == 409) {
        await refreshFromBackend();
      } else {
        state = {
          ...state,
          brandId: [
            for (final current in itemsFor(brandId))
              if (current.id == itemId)
                current.copyWith(available: !item.available)
              else
                current,
          ],
        };
      }
      return e is ApiException
          ? 'Échec de la mise à jour du produit : ${e.message}'
          : 'Échec de la mise à jour du produit. Réessayez.';
    }
  }
  Future<String?> bulkSetAvailable(String brandId, List<String> ids, bool available) async {
    String? firstError;
    for (final id in ids) {
      MenuItem? item;
      for (final i in itemsFor(brandId)) if (i.id == id) item = i;
      if (item == null || item.available == available) continue;
      firstError ??= await toggle(brandId, id);
    }
    return firstError;
  }
}

final menuProvider =
    StateNotifierProvider<MenuNotifier, Map<String, List<MenuItem>>>(
  (ref) => MenuNotifier(ref),
);

// =====================================================================
// Brands (multi-brand kitchen: pause per storefront)
// =====================================================================

class BrandsNotifier extends StateNotifier<List<Brand>> {
  BrandsNotifier(
    this._ref, {
    Future<void> Function(String brandId, bool paused)? pauseRemote,
    Future<void> Function(String storeId, bool open)? storeRemote,
    bool Function()? isDemo,
  })  : _pauseRemote = pauseRemote,
        _storeRemote = storeRemote,
        _isDemo = isDemo,
        super(demoBrands) {
    _load();
    final ref = _ref;
    if (ref != null) {
      if (!ref.read(settingsProvider).demoMode) {
        unawaited(refreshFromBackend());
      }
      ref.listen<AppSettings>(settingsProvider, (previous, next) {
        if (!mounted || previous == null) return;
        if (next.demoMode != previous.demoMode) {
          if (next.demoMode) {
            _fromBackend = false;
            state = demoBrands;
            unawaited(_load());
          } else {
            unawaited(refreshFromBackend());
          }
        }
      });
    }
  }

  final Ref? _ref;
  final Future<void> Function(String brandId, bool paused)? _pauseRemote;
  final Future<void> Function(String storeId, bool open)? _storeRemote;
  final bool Function()? _isDemo;

  /// True once GET /brands succeeded; orders-derived fallback and
  /// demo persistence must not stomp backend truth after that.
  bool _fromBackend = false;
  bool get fromBackend => _fromBackend;

  bool get _demo =>
      _isDemo?.call() ?? (_ref?.read(settingsProvider).demoMode ?? true);

  static const _prefix = 'directo.brandOpen.';
  static const _namePrefix = 'directo.brandName.';
  static const _tonePrefix = 'directo.brandTone.';
  static const _storePrefix = 'directo.storeOpen.';

  Future<void> _load() async {
    if (!_demo) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || _fromBackend) return;
      state = [
        for (final brand in demoBrands)
          brand.copyWith(
            name: prefs.getString('$_namePrefix${brand.id}') ?? brand.name,
            open: prefs.getBool('$_prefix${brand.id}') ?? brand.open,
            tone: prefs.getInt('$_tonePrefix${brand.id}') ?? brand.tone,
            stores: [
              for (final store in brand.stores)
                store.copyWith(
                  open: prefs.getBool('$_storePrefix${store.storeId}') ??
                      store.open,
                ),
            ],
          ),
      ];
    } catch (_) {
      // Defaults (all open) still work without persistence.
    }
  }

  Future<void> _persist() async {
    if (!_demo) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        for (final brand in state) ...[
          prefs.setBool('$_prefix${brand.id}', brand.open),
          prefs.setString('$_namePrefix${brand.id}', brand.name),
          prefs.setInt('$_tonePrefix${brand.id}', brand.tone),
          for (final store in brand.stores)
            prefs.setBool('$_storePrefix${store.storeId}', store.open),
        ],
      ]);
    } catch (_) {
      // Best-effort.
    }
  }

  /// Live mode: GET /brands (assumed endpoint). Failure is silent:
  /// [syncFromOrders] fallback keeps real brand/store ids usable.
  Future<void> refreshFromBackend() async {
    final ref = _ref;
    if (ref == null || _demo) return;
    try {
      final brands = await ref
          .read(apiClientProvider)
          .fetchBrands(accountId: ref.read(settingsProvider).accountId);
      if (!mounted || _demo || brands.isEmpty) return;
      _fromBackend = true;
      state = brands;
    } catch (_) {
      // Assumed endpoint not live yet: orders-derived fallback.
    }
  }

  /// Fallback when GET /brands is unavailable: derive brands from
  /// live orders so tags/filters/pause target real ids.
  void syncFromOrders(List<KitchenOrder> orders) {
    if (_demo || _fromBackend) return;
    final derived = deriveBrandsFromOrders(orders);
    if (derived.isEmpty) return;
    // Keep local pause/tone choices for brands already known.
    state = [
      for (final brand in derived)
        () {
          for (final known in state) {
            if (known.id == brand.id) {
              return brand.copyWith(open: known.open, tone: known.tone);
            }
          }
          return brand;
        }(),
    ];
  }

  List<KitchenLocation> get locations {
    final byId = <String, KitchenLocation>{};
    for (final brand in state) {
      final id = brand.locationId;
      if (id == null) continue;
      byId[id] = KitchenLocation(
        id: id,
        name: brand.locationName ?? id,
      );
    }
    if (byId.isEmpty && _demo) return demoLocations;
    return byId.values.toList();
  }

  void _replace(Brand next) {
    state = [
      for (final brand in state)
        if (brand.id == next.id) next else brand,
    ];
  }

  Brand? byId(String id) {
    for (final brand in state) {
      if (brand.id == id) return brand;
    }
    return null;
  }

  /// Pause/reopen one brand. Optimistic; live mode calls
  /// POST /brands/:id/pause and rolls back on failure.
  /// Returns a French error message, or null on success/demo.
  Future<String?> setOpen(String id, bool open) async {
    final brand = byId(id);
    if (brand == null || brand.open == open) return null;
    _replace(brand.copyWith(open: open));
    if (_demo) {
      unawaited(_persist());
      return null;
    }
    try {
      if (_pauseRemote != null) {
        await _pauseRemote(id, !open);
      } else {
        await _ref!
            .read(apiClientProvider)
            .setBrandPaused(id, !open, stores: brand.stores);
      }
      return null;
    } catch (e) {
      final current = byId(id);
      if (current != null) _replace(current.copyWith(open: !open));
      return e is ApiException
          ? 'Échec ${open ? 'de la réouverture' : 'de la pause'} de '
              '${brand.shortName} : ${e.message}'
          : 'Échec ${open ? 'de la réouverture' : 'de la pause'} de '
              '${brand.shortName}. Réessayez.';
    }
  }

  /// "Suspendre toutes les marques" / reopen everything.
  /// Returns the first French error, or null.
  Future<String?> setAllOpen(bool open) async {
    String? firstError;
    for (final brand in List<Brand>.of(state)) {
      final error = await setOpen(brand.id, open);
      firstError ??= error;
    }
    return firstError;
  }

  /// Open/pause ONE provider store of a brand (scoped).
  /// Optimistic + rollback in live mode; French error or null.
  Future<String?> setStoreOpen(
    String brandId,
    String storeId,
    bool open,
  ) async {
    final brand = byId(brandId);
    if (brand == null) return null;
    BrandStore? target;
    for (final store in brand.stores) {
      if (store.storeId == storeId) target = store;
    }
    if (target == null || target.open == open) return null;
    void apply(bool value) {
      final current = byId(brandId);
      if (current == null) return;
      _replace(current.copyWith(stores: [
        for (final store in current.stores)
          if (store.storeId == storeId)
            store.copyWith(open: value, offline: value ? false : store.offline)
          else
            store,
      ]));
    }

    apply(open);
    if (_demo) {
      unawaited(_persist());
      return null;
    }
    try {
      if (_storeRemote != null) {
        await _storeRemote(storeId, open);
      } else {
        await _ref!
            .read(apiClientProvider)
            .setStoreOpen(storeId, open, store: target);
      }
      return null;
    } catch (e) {
      apply(!open);
      return e is ApiException
          ? 'Échec de la mise à jour du magasin : ${e.message}'
          : 'Échec de la mise à jour du magasin. Réessayez.';
    }
  }

  /// Rename a demo brand (persisted). Live brand names come from
  /// the backend and are not renamed on the tablet.
  void rename(String id, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || !_demo) return;
    final brand = byId(id);
    if (brand == null) return;
    _replace(brand.copyWith(name: trimmed));
    unawaited(_persist());
  }

  void setTone(String id, int tone) {
    final brand = byId(id);
    if (brand == null) return;
    _replace(brand.copyWith(tone: tone.clamp(0, 2)));
    unawaited(_persist());
  }

  /// Stores the platform reports offline (alert banner source).
  List<(Brand, BrandStore)> get offlineStores => [
        for (final brand in state)
          for (final store in brand.stores)
            if (store.offline) (brand, store),
      ];

  /// Demo: simulate a platform-side offline store (first brand,
  /// Uber) so the alert + reopen flow can be shown.
  void simulateStoreOffline() {
    if (!_demo || state.isEmpty) return;
    final brand = state.first;
    if (brand.stores.isEmpty) return;
    final store = brand.stores.first;
    _replace(brand.copyWith(stores: [
      for (final current in brand.stores)
        if (current.storeId == store.storeId)
          current.copyWith(open: false, offline: true)
        else
          current,
    ]));
  }

  /// Reopen an offline/paused store (banner action). Clears the
  /// offline flag optimistically; live failure rolls back via
  /// [setStoreOpen] and re-marks offline.
  Future<String?> reopenStore(String brandId, String storeId) async {
    final brand = byId(brandId);
    if (brand == null) return null;
    _replace(brand.copyWith(stores: [
      for (final store in brand.stores)
        if (store.storeId == storeId) store.copyWith(offline: false) else store,
    ]));
    final error = await setStoreOpen(brandId, storeId, true);
    if (error != null) {
      final current = byId(brandId);
      if (current != null) {
        _replace(current.copyWith(stores: [
          for (final store in current.stores)
            if (store.storeId == storeId)
              store.copyWith(open: false, offline: true)
            else
              store,
        ]));
      }
    }
    return error;
  }

  bool get anyOpen => state.any((b) => b.open);
  bool get allOpen => state.every((b) => b.open);
}

final brandsProvider = StateNotifierProvider<BrandsNotifier, List<Brand>>(
  (ref) => BrandsNotifier(ref),
);

// =====================================================================
// Refunds (Historique > Remboursements)
// =====================================================================

class RefundsState {
  const RefundsState({this.refunds = const []});

  final List<Refund> refunds;

  int get unreadCount => refunds.where((r) => r.unread).length;

  RefundSummary summary(DateTime now) => RefundSummary.of(refunds, now);
}

class RefundsNotifier extends StateNotifier<RefundsState> {
  RefundsNotifier(this._ref) : super(RefundsState()) {
    final demo = _ref.read(settingsProvider).demoMode;
    if (demo) {
      state = RefundsState(
        refunds: DemoOrderGenerator().seedRefunds(DateTime.now()),
      );
      // A fresh refund lands during service: badge on Historique
      // nav + notification (AppShell listens for unread increases).
      _demoTimer = Timer(Duration(seconds: 75), addDemoRefund);
    } else {
      refresh();
    }
  }

  final Ref _ref;
  Timer? _demoTimer;
  int _demoAdded = 0;

  @override
  void dispose() {
    _demoTimer?.cancel();
    super.dispose();
  }

  /// Live: GET /refunds (assumed). Silent failure keeps the tab
  /// empty instead of blanking Historique.
  Future<void> refresh() async {
    if (_ref.read(settingsProvider).demoMode) return;
    try {
      final refunds = await _ref.read(apiClientProvider).fetchRefunds();
      if (!mounted) return;
      refunds.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      state = RefundsState(refunds: refunds);
    } catch (_) {
      // Assumed endpoint not live yet.
    }
  }

  void markAllRead() {
    if (state.unreadCount == 0) return;
    state = RefundsState(
      refunds: [
        for (final refund in state.refunds) refund.copyWith(unread: false),
      ],
    );
  }

  /// Demo: simulate a platform refund arriving now (also wired to
  /// the "Simuler" button in the Remboursements tab).
  void addDemoRefund() {
    if (!_ref.read(settingsProvider).demoMode || _demoAdded >= 3) return;
    _demoAdded++;
    final done = _ref
        .read(ordersProvider)
        .orders
        .where((o) => o.status == OrderStatus.terminee)
        .toList();
    if (done.isEmpty) return;
    final order = done[_demoAdded % done.length];
    const reasons = <String>[
      'Article manquant',
      'Article endommagé',
      'Commande incomplète',
    ];
    final refund = Refund(
      id: 'demo-refund-live-$_demoAdded',
      orderId: order.id,
      displayNumber: order.displayNumber,
      provider: order.provider,
      brandName: order.brandName,
      brandId: order.brandId,
      reason: reasons[_demoAdded % reasons.length],
      amountCents: 450 + _demoAdded * 220,
      createdAt: DateTime.now(),
      source: order.provider == Provider.deliveroo
          ? RefundSource.tempsReel
          : RefundSource.rapport,
      unread: true,
    );
    state = RefundsState(refunds: [refund, ...state.refunds]);
  }

  /// Contest one refund. Optimistic status change; live mode calls
  /// POST /orders/:id/dispute and rolls back on failure.
  /// Returns a French error message, or null on success.
  Future<String?> contest(Refund refund) async {
    final previous = state.refunds;
    state = RefundsState(
      refunds: [
        for (final r in state.refunds)
          if (r.id == refund.id)
            r.copyWith(status: RefundStatus.conteste, unread: false)
          else
            r,
      ],
    );
    if (_ref.read(settingsProvider).demoMode) return null;
    try {
      await _ref.read(apiClientProvider).disputeOrder(
            refund.orderId,
            'Contestation remboursement : ${refund.reason}',
          );
      return null;
    } catch (e) {
      state = RefundsState(refunds: previous);
      return e is ApiException
          ? 'Échec de la contestation : ${e.message}'
          : 'Échec de la contestation, réessayez.';
    }
  }
}

final refundsProvider = StateNotifierProvider<RefundsNotifier, RefundsState>(
  (ref) => RefundsNotifier(ref),
);
