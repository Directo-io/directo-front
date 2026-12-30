/// Riverpod wiring for the Directo tablet: settings (persisted),
/// the order board (demo arrivals or real-time backend sync),
/// and the menu.
///
/// Live sync (TABLET_STREAM.md): SSE GET /orders/stream signals,
/// GET /orders/changes?since=cursor incremental window cached
/// per user+account, 15s fallback polling only while the stream
/// is disconnected, legacy GET /orders/list on 404 (old deploy).
/// Decisions are never auto-replayed and are disabled while the
/// board is stale/offline.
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
import 'device_session.dart';
import 'order_sync.dart';
import 'printer_service.dart';

export 'device_session.dart'
    show
        AccountCandidate,
        DeviceLocation,
        MeInfo,
        PrinterStatus,
        PrinterStatusX,
        directoAppVersion;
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
    this.activeLocationId = '',
  });

  /// DirectoBack base URL. Default = Render sandbox (no /api),
  /// editable in Réglages for production. Free Render instance
  /// sleeps after 15 min idle — first poll may cold-start.
  final String baseUrl;

  /// Selected DirectoBack account: chosen from GET /me
  /// memberships and sent as X-Directo-Account on every request.
  /// On older deployments without /me this is the legacy manual
  /// accountId from Réglages (internal section).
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
  /// Display name of the device location (header). The id is
  /// authoritative; the name is mirrored for legacy/demo use.
  final String activeLocation;
  final String activeLocationId;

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
    String? activeLocationId,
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
      activeLocationId: activeLocationId ?? this.activeLocationId,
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
        activeLocationId:
            prefs.getString('${_prefix}activeLocationId') ?? '',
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
        prefs.setString('${_prefix}activeLocationId', s.activeLocationId),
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
  void setActiveLocation(String v, {String id = ''}) =>
      _update(state.copyWith(activeLocation: v, activeLocationId: id));

  /// Account selection from /me memberships (or legacy manual
  /// edit). Persisted; apiClientProvider rebuilds with the new
  /// X-Directo-Account header and orders/brands/menu reset via
  /// their settings listeners.
  void setAccountId(String v) => _update(state.copyWith(accountId: v.trim()));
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
  final accountId = ref.watch(settingsProvider.select((s) => s.accountId));
  final auth = ref.watch(authServiceProvider);
  return DirectoApiClient(
    baseUrl: baseUrl,
    selectedAccountId: accountId.isEmpty ? null : accountId,
    tokenProvider: () => auth.idToken(),
    tokenRefresher: () => auth.idToken(forceRefresh: true),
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
    this.transport = 'demo',
  });

  final List<KitchenOrder> orders;

  /// Backend reachable (live mode) / not simulating an outage (demo).
  final bool online;

  /// Last successful sync (fresh snapshot), live mode only.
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

  /// Legacy field, always 0: decisions are never auto-replayed.
  final int queuedCount;

  /// demo|connecting|stream|fallback|legacy|offline.
  /// 'stream' = SSE connected + fresh snapshot confirmed;
  /// 'fallback' = stream down, 15s changes polling;
  /// 'legacy' = old deployment without stream routes (404).
  final String transport;

  /// Board may be stale: decisions disabled in live mode.
  bool get stale => !demoMode && !online;
  bool get decisionsEnabled => demoMode || online;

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
    String? transport,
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
      transport: transport ?? this.transport,
    );
  }
}

class OrdersNotifier extends StateNotifier<OrdersState> {
  OrdersNotifier(this._ref) : super(OrdersState()) {
    final settings = _ref.read(settingsProvider);
    _demoMode = settings.demoMode;
    if (_demoMode) {
      _startDemo();
    } else {
      state = state.copyWith(
          demoMode: false, online: false, transport: 'connecting');
      _startLive();
    }

    _watchdog = Timer.periodic(
      Duration(seconds: 30),
      (_) => _watchdogTick(),
    );

    // Account switch / logout: stop the stream, clear the cached
    // window of the previous scope, never show its orders.
    String? lastUid = _ref.read(authServiceProvider).currentUser?.uid;
    _ref.listen(authStateProvider, (previous, next) {
      final uid = next.valueOrNull?.uid;
      if (!mounted || uid == lastUid) return;
      lastUid = uid;
      unawaited(_cache?.clear() ?? Future.value());
      _cache = null;
      _knownIds = null;
      _announcedIds.clear();
      _cursor = null;
      _rawWindow = [];
      if (_demoMode) {
        _startDemo();
      } else {
        state = OrdersState(
            demoMode: false, online: false, transport: 'connecting');
        if (uid != null) {
          _startLive();
        } else {
          _stopLive();
        }
      }
    });

    _ref.listen<AppSettings>(settingsProvider, (previous, next) {
      if (!mounted || previous == null) return;
      if (next.demoMode != _demoMode) {
        _switchMode(next.demoMode);
      } else if (!_demoMode &&
          (next.baseUrl != previous.baseUrl ||
              next.accountId != previous.accountId)) {
        // Server/account scope changed: new cache scope, new stream.
        // Announced ids belong to the old scope: never carry them
        // across accounts (a same-id order must ring in the new one).
        state = OrdersState(
            demoMode: false, online: false, transport: 'connecting');
        _knownIds = null;
        _announcedIds.clear();
        _cursor = null;
        _rawWindow = [];
        _startLive();
      } else if (_demoMode && next.rushMode != previous.rushMode) {
        _scheduleArrival();
      }
    });
  }

  final Ref _ref;
  final DemoOrderGenerator _demo = DemoOrderGenerator();

  bool _demoMode = true;

  /// Demo arrivals timer (live sync uses its own timers below).
  Timer? _timer;
  final List<Timer> _autoAcceptTimers = [];

  /// 30s tick: sound escalation for unaccepted orders +
  /// courier-late checks for ready orders.
  Timer? _watchdog;
  int _escalationLevel = 0;
  final Set<String> _courierLateAlerted = {};
  final Set<String> _scheduledAlerted = {};

  // --- Real-time sync engine (TABLET_STREAM.md) ---
  /// Session generation: results from superseded sessions
  /// (mode/account/server switch) are ignored.
  int _session = 0;
  bool _streamConnected = false;
  bool _legacyMode = false;
  bool _stopped403 = false;
  StreamSubscription<SseEvent>? _streamSub;
  Timer? _fallbackTimer;
  Timer? _reconnectTimer;
  Timer? _silenceTimer;
  int _reconnectAttempt = 0;
  DateTime? _retryAfterUntil;
  bool _syncInFlight = false;
  bool _syncPending = false;
  String? _cursor;
  List<Map<String, dynamic>> _rawWindow = [];
  OrderWindowCache? _cache;

  /// Ids already announced (rang) — persisted in the cache so a
  /// reconnect/reset never rings twice for the same order.
  final Set<String> _announcedIds = {};

  /// Ids in the current window. Null until the first fresh
  /// snapshot (which must not ring for pre-existing orders);
  /// seeded from cache on restart.
  Set<String>? _knownIds;

  static const Duration _fallbackInterval = Duration(seconds: 15);
  static const Duration _silenceLimit = Duration(seconds: 60);
  static const Duration _autoAcceptDelay = Duration(milliseconds: 900);

  AppSettings get _settings => _ref.read(settingsProvider);
  AlertService get _alert => _ref.read(alertServiceProvider);

  // ------------------------------------------------------------------
  // Mode switching
  // ------------------------------------------------------------------

  void _switchMode(bool demo) {
    _demoMode = demo;
    _timer?.cancel();
    _knownIds = null;
    unawaited(_alert.stopAlert());
    if (demo) {
      _stopLive();
      _startDemo();
    } else {
      state = OrdersState(
          demoMode: false, online: false, transport: 'connecting');
      _startLive();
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
    _announcedIds.clear();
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
  // Live sync: SSE stream + changes cursor (TABLET_STREAM.md)
  // ------------------------------------------------------------------

  bool _liveSession(int session) =>
      mounted && !_demoMode && session == _session;

  void _startLive() {
    final session = ++_session;
    _streamConnected = false;
    _legacyMode = false;
    _stopped403 = false;
    _reconnectAttempt = 0;
    _retryAfterUntil = null;
    _syncPending = false;
    unawaited(_bootLive(session));
  }

  void _stopLive() {
    _session++;
    _streamConnected = false;
    _fallbackTimer?.cancel();
    _reconnectTimer?.cancel();
    _silenceTimer?.cancel();
    unawaited(_streamSub?.cancel() ?? Future.value());
    _streamSub = null;
  }

  Future<void> _bootLive(int session) async {
    final uid = _ref.read(authServiceProvider).currentUser?.uid;
    if (uid == null) return; // auth listener restarts on sign-in
    final settings = _settings;
    _cache = OrderWindowCache(OrderWindowCache.scopeFor(
      uid: uid,
      accountId: settings.accountId,
      baseUrl: settings.baseUrl,
    ));
    final cached = await _cache!.load();
    if (!_liveSession(session)) return;
    if (cached != null && cached.rawOrders.isNotEmpty) {
      // Show last known window, honestly stale: online only after
      // a fresh snapshot confirms (TABLET_STREAM.md §5).
      _cursor = cached.cursor;
      _rawWindow = cached.rawOrders;
      _announcedIds.addAll(cached.announcedIds);
      final orders = cached.orders;
      _knownIds = orders.map((o) => o.id).toSet();
      state = state.copyWith(
        orders: orders,
        online: false,
        transport: 'connecting',
        lastSync: cached.savedAt,
        error: 'Hors ligne — dernières commandes connues affichées.',
      );
    }
    unawaited(_connectStream(session));
    requestSync();
  }

  /// Manual refresh / foreground return: sync now, and reconnect
  /// the stream if it is down (Retry-After still honored).
  void refresh() {
    if (_demoMode) return;
    if (_stopped403) {
      // Explicit refresh/foreground after access may have been
      // restored: one fresh attempt, not a retry loop. A repeat
      // 403 stops again via _stop403.
      _stopped403 = false;
      state = OrdersState(
          demoMode: false, online: false, transport: 'connecting');
      _startLive();
      return;
    }
    requestSync();
    if (!_streamConnected && !_legacyMode && !_stopped403) {
      _reconnectTimer?.cancel();
      unawaited(_connectStream(_session));
    }
  }

  void onForeground() => refresh();

  /// Coalesced sync: one changes request at a time; a signal
  /// during a request runs exactly one more when it finishes.
  void requestSync() {
    if (_demoMode || _stopped403) return;
    if (_syncInFlight) {
      _syncPending = true;
      return;
    }
    unawaited(_syncLoop(_session));
  }

  Future<void> _syncLoop(int session) async {
    _syncInFlight = true;
    try {
      do {
        _syncPending = false;
        await _syncOnce(session);
      } while (_syncPending && _liveSession(session));
    } finally {
      _syncInFlight = false;
      // A scope switch during the request queued a sync for the
      // NEW session while this loop owned the old one: run it
      // now instead of waiting for the next stream event.
      if (_syncPending && mounted && !_demoMode && !_stopped403) {
        _syncPending = false;
        unawaited(_syncLoop(_session));
      }
    }
  }

  /// Account switch / blocked session: close the stream, clear
  /// the cached window of the previous scope and blank the
  /// board BEFORE the new account is applied, so no order from
  /// the old tenant can render under the new one. The settings
  /// account listener restarts live sync for the new scope.
  void resetForScopeChange({String? error}) {
    _stopLive();
    unawaited(_cache?.clear() ?? Future.value());
    _cache = null;
    _knownIds = null;
    _announcedIds.clear();
    _cursor = null;
    _rawWindow = [];
    _syncPending = false;
    if (!_demoMode) {
      state = OrdersState(
        demoMode: false,
        online: false,
        transport: error == null ? 'connecting' : 'offline',
        error: error,
      );
    }
  }

  bool get _retryAfterActive =>
      _retryAfterUntil != null && DateTime.now().isBefore(_retryAfterUntil!);

  Future<void> _syncOnce(int session) async {
    if (!_liveSession(session) || _retryAfterActive) return;
    final api = _ref.read(apiClientProvider);
    try {
      if (_legacyMode) {
        _applyWindow(session, await api.fetchOrders(), raw: const []);
        return;
      }
      var changes = await api.fetchOrderChanges(since: _cursor);
      if (!_liveSession(session)) return;
      var merged = mergeOrderWindow(
        current: state.orders,
        currentRaw: _rawWindow,
        changes: changes,
      );
      if (merged.needsFullRefetch) {
        // Unknown id after merge: repeat without since (full window).
        changes = await api.fetchOrderChanges();
        if (!_liveSession(session)) return;
        merged = mergeOrderWindow(
          current: const [],
          currentRaw: const [],
          changes: changes,
        );
      }
      _cursor = changes.cursor;
      _applyWindow(session, merged.orders, raw: merged.rawWindow);
    } catch (e) {
      if (!_liveSession(session)) return;
      _handleSyncError(session, e);
    }
  }

  void _applyWindow(
    int session,
    List<KitchenOrder> fetched, {
    required List<Map<String, dynamic>> raw,
  }) {
    if (!_liveSession(session)) return;
    final known = _knownIds;
    final brandNew = known == null
        ? const <KitchenOrder>[]
        : fetched
            .where((o) =>
                !known.contains(o.id) &&
                !_announcedIds.contains(o.id) &&
                o.status == OrderStatus.nouvelle)
            .toList();
    _knownIds = fetched.map((o) => o.id).toSet();
    _rawWindow = raw;
    final selectedStillThere = fetched.any((o) => o.id == state.selectedId);
    state = state.copyWith(
      orders: fetched,
      online: true,
      transport: _legacyMode
          ? 'legacy'
          : _streamConnected
              ? 'stream'
              : 'fallback',
      lastSync: DateTime.now(),
      clearError: true,
      clearSelected: !selectedStillThere,
    );
    _ref.read(brandsProvider.notifier).syncFromOrders(fetched);
    // Persist window+cursor before ringing: a crash/reconnect
    // after this point cannot ring twice for these orders.
    unawaited(_persistWindow().then((_) {
      for (final order in brandNew) {
        _announceNewOrder(order);
      }
    }));
  }

  Future<void> _persistWindow() async {
    final cache = _cache;
    if (cache == null || _legacyMode) return;
    await cache.save(
      cursor: _cursor,
      rawOrders: _rawWindow,
      announcedIds: _announcedIds,
    );
  }

  void _handleSyncError(int session, Object e) {
    final status = e is ApiException ? e.statusCode : null;
    if (status == 404 && !_legacyMode) {
      // Older deployment without stream routes: legacy list
      // until upgrade, at fallback cadence (not 5s polling).
      _legacyMode = true;
      _streamConnected = false;
      unawaited(_streamSub?.cancel() ?? Future.value());
      state = state.copyWith(transport: 'legacy');
      _ensureFallback(session);
      requestSync();
      return;
    }
    if (status == 403) {
      _stop403(session);
      return;
    }
    if ((status == 429 || status == 503) && e is ApiException) {
      // Keep the session/login; honor Retry-After across both
      // stream and changes; board is stale, decisions disabled.
      final wait = e.retryAfter ?? reconnectBackoff(_reconnectAttempt);
      _retryAfterUntil = DateTime.now().add(wait);
      state = state.copyWith(
        online: false,
        transport: 'offline',
        error: 'Service temporairement indisponible — '
            'reconnexion automatique, décisions désactivées.',
      );
      _scheduleReconnect(session, wait);
      return;
    }
    state = state.copyWith(
      online: false,
      transport: _legacyMode ? 'legacy' : 'offline',
      error: e is ApiException ? e.message : 'Connexion au serveur perdue',
    );
    _ensureFallback(session);
  }

  void _stop403(int session) {
    _stopped403 = true;
    _streamConnected = false;
    _fallbackTimer?.cancel();
    _reconnectTimer?.cancel();
    unawaited(_streamSub?.cancel() ?? Future.value());
    unawaited(_cache?.clear() ?? Future.value());
    _cursor = null;
    _rawWindow = [];
    _knownIds = null;
    state = OrdersState(
      demoMode: false,
      online: false,
      transport: 'offline',
      error: 'Accès refusé pour ce compte. Contactez Directo.',
    );
  }

  /// 15s fallback polling, only while the stream is disconnected
  /// (or in legacy mode). Retry-After suppresses requests.
  void _ensureFallback(int session) {
    if (_fallbackTimer?.isActive ?? false) return;
    _fallbackTimer = Timer.periodic(_fallbackInterval, (_) {
      if (!_liveSession(session) || _stopped403) {
        _fallbackTimer?.cancel();
        return;
      }
      if (_streamConnected && !_legacyMode) {
        _fallbackTimer?.cancel();
        return;
      }
      requestSync();
    });
  }

  void _scheduleReconnect(int session, Duration delay) {
    _reconnectTimer?.cancel();
    if (_legacyMode || _stopped403) return;
    _reconnectTimer = Timer(delay, () {
      if (_liveSession(session)) unawaited(_connectStream(session));
    });
  }

  Future<void> _connectStream(int session) async {
    if (!_liveSession(session) ||
        _streamConnected ||
        _legacyMode ||
        _stopped403) {
      return;
    }
    if (_retryAfterActive) {
      _scheduleReconnect(
          session, _retryAfterUntil!.difference(DateTime.now()));
      _ensureFallback(session);
      return;
    }
    final done = Completer<void>();
    Object? streamError;
    void armSilence() {
      _silenceTimer?.cancel();
      _silenceTimer = Timer(_silenceLimit, () {
        // 60s without event/heartbeat: dead connection, reconnect.
        unawaited(_streamSub?.cancel() ?? Future.value());
        if (!done.isCompleted) done.complete();
      });
    }

    try {
      _streamSub = _ref.read(apiClientProvider).openOrderStream().listen(
        (event) {
          if (!_liveSession(session)) return;
          if (!_streamConnected) {
            _streamConnected = true;
            _reconnectAttempt = 0;
            _fallbackTimer?.cancel();
            if (state.online) {
              state = state.copyWith(transport: 'stream');
            }
          }
          armSilence();
          if (event.isSync) requestSync();
        },
        onError: (Object e) {
          streamError = e;
          if (!done.isCompleted) done.complete();
        },
        onDone: () {
          if (!done.isCompleted) done.complete();
        },
        cancelOnError: true,
      );
      armSilence();
      await done.future;
    } catch (e) {
      streamError = e;
    }
    _silenceTimer?.cancel();
    final wasConnected = _streamConnected;
    _streamConnected = false;
    _streamSub = null;
    if (!_liveSession(session) || _legacyMode || _stopped403) return;

    final error = streamError;
    if (error is ApiException && error.statusCode == 404) {
      _handleSyncError(session, error); // -> legacy mode
      return;
    }
    if (error is ApiException && error.statusCode == 403) {
      _stop403(session);
      return;
    }
    if (error is ApiException &&
        (error.statusCode == 429 || error.statusCode == 503)) {
      _handleSyncError(session, error); // Retry-After + offline
      _ensureFallback(session);
      return;
    }
    // EOF (normal ~5min rotation) or transport error: sync
    // immediately, 15s fallback while down, jittered reconnect
    // 1s -> 30s. Board stays online only if that sync succeeds;
    // until then mark stale so decisions pause on old data.
    if (state.online) {
      state = state.copyWith(online: false, transport: 'fallback');
    }
    requestSync();
    _ensureFallback(session);
    final delay = reconnectBackoff(wasConnected ? 0 : _reconnectAttempt);
    if (!wasConnected) _reconnectAttempt++;
    _scheduleReconnect(session, delay);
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
    if (!_demoMode && _announcedIds.contains(order.id)) return;
    _announcedIds.add(order.id);
    if (!_demoMode) unawaited(_persistWindow());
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

  bool get _decisionsBlocked => !_demoMode && !state.online;

  Future<void>? _guardDecision() {
    if (!_decisionsBlocked) return null;
    state = state.copyWith(
      error: 'Hors ligne — décisions désactivées jusqu\'à la '
          'reconnexion (données possiblement périmées).',
    );
    return Future.value();
  }

  Future<void> accept(String id, int prepMinutes) {
    final blocked = _guardDecision();
    if (blocked != null) return blocked;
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
    final blocked = _guardDecision();
    if (blocked != null) return blocked;
    _updateOrder(id, (o) => o.copyWith(status: OrderStatus.refusee));
    _stopAlertIfQueueClear();
    return _runRemote(
      'refus de la commande',
      () => _ref.read(apiClientProvider).rejectOrder(id, reason),
    );
  }

  /// Cancel an accepted (preparing) order with a reason.
  Future<void> cancelAccepted(String id, String reason) {
    final blocked = _guardDecision();
    if (blocked != null) return blocked;
    _updateOrder(id, (o) => o.copyWith(status: OrderStatus.refusee));
    _stopAlertIfQueueClear();
    return _runRemote(
      'annulation de la commande',
      () => _ref.read(apiClientProvider).cancelOrder(id, reason),
    );
  }

  /// Deliveroo prep stage (En préparation → Emballage).
  Future<void> setPrepStage(String id, PrepStage stage) {
    final blocked = _guardDecision();
    if (blocked != null) return blocked;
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
    refresh();
    // Wait for the coalesced sync to settle (bounded).
    for (var i = 0; i < 40 && _syncInFlight; i++) {
      await Future<void>.delayed(Duration(milliseconds: 100));
    }
    return state.orders.length;
  }

  Future<void> markReady(String id) {
    final blocked = _guardDecision();
    if (blocked != null) return blocked;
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
    final blocked = _guardDecision();
    if (blocked != null) return blocked;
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

  /// In demo mode actions are local only. In live mode a failed
  /// decision is NEVER queued/auto-replayed (TABLET_STREAM.md):
  /// surface the error and resync to server truth.
  Future<void> _runRemote(
    String description,
    Future<void> Function() call,
  ) async {
    if (_demoMode) return;
    try {
      await call();
      requestSync();
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          online: false,
          transport: 'offline',
          error: e is ApiException
              ? e.message
              : 'Échec : $description. Vérifiez la connexion.',
        );
      }
      requestSync();
    }
  }

  @override
  void dispose() {
    _stopLive();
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
        } else if (!next.demoMode &&
            (next.accountId != previous.accountId ||
                next.baseUrl != previous.baseUrl)) {
          // Account switch: old tenant brands must not render
          // under the new account while refetching.
          _fromBackend = false;
          state = const [];
          unawaited(refreshFromBackend());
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
  bool _refreshingBrands = false;

  Future<void> refreshFromBackend() async {
    final ref = _ref;
    if (ref == null || _demo || _refreshingBrands) return;
    _refreshingBrands = true;
    try {
      final brands = await ref
          .read(apiClientProvider)
          .fetchBrands(accountId: ref.read(settingsProvider).accountId);
      if (!mounted || _demo || brands.isEmpty) return;
      _fromBackend = true;
      state = brands;
    } catch (_) {
      // Assumed endpoint not live yet: orders-derived fallback.
    } finally {
      _refreshingBrands = false;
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
    _ref.listen<AppSettings>(settingsProvider, (previous, next) {
      if (!mounted || previous == null) return;
      if (next.demoMode != previous.demoMode ||
          next.accountId != previous.accountId ||
          next.baseUrl != previous.baseUrl) {
        // Never carry one tenant's refunds into another account.
        state = RefundsState(
          refunds: next.demoMode
              ? DemoOrderGenerator().seedRefunds(DateTime.now())
              : const [],
        );
        if (!next.demoMode) refresh();
      }
    });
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

// =====================================================================
// Printer status (probe + print outcome -> pill/banner/heartbeat)
// =====================================================================

class PrinterStatusState {
  const PrinterStatusState({
    this.status = PrinterStatus.unknown,
    this.lastProbeAt,
    this.lastPrintAt,
    this.probing = false,
  });

  final PrinterStatus status;
  final DateTime? lastProbeAt;
  final DateTime? lastPrintAt;
  final bool probing;

  PrinterStatusState copyWith({
    PrinterStatus? status,
    DateTime? lastProbeAt,
    DateTime? lastPrintAt,
    bool? probing,
  }) =>
      PrinterStatusState(
        status: status ?? this.status,
        lastProbeAt: lastProbeAt ?? this.lastProbeAt,
        lastPrintAt: lastPrintAt ?? this.lastPrintAt,
        probing: probing ?? this.probing,
      );
}

/// Honest printer reachability: light TCP probe for Wi-Fi
/// printers (every 60s + on config change + on demand), print
/// outcomes for both kinds. Unknown until observed — never a
/// fake green. Bluetooth cannot be probed without connecting,
/// so its status comes from the last print only.
class PrinterStatusNotifier extends StateNotifier<PrinterStatusState> {
  PrinterStatusNotifier(this._ref) : super(PrinterStatusState()) {
    _configKey = _keyOf(_ref.read(settingsProvider));
    _ref.listen<AppSettings>(settingsProvider, (previous, next) {
      if (!mounted) return;
      final key = _keyOf(next);
      if (key == _configKey) return;
      _configKey = key;
      // New printer = no observations yet.
      _probeReachable = null;
      _lastPrintSucceeded = null;
      state = PrinterStatusState();
      _manageTimer();
      unawaited(probeNow());
    });
    _manageTimer();
    unawaited(probeNow());
  }

  final Ref _ref;
  Timer? _probeTimer;
  String _configKey = '';
  bool? _probeReachable;
  bool? _lastPrintSucceeded;

  static const Duration probeInterval = Duration(seconds: 60);

  static String _keyOf(AppSettings s) =>
      '${s.printerKind.name}|${s.printerIp}|${s.printerPort}|${s.printerAddress}';

  AppSettings get _settings => _ref.read(settingsProvider);

  void _manageTimer() {
    final s = _settings;
    final shouldProbe =
        s.hasPrinter && s.printerKind == PrinterKind.wifi;
    if (shouldProbe && _probeTimer == null) {
      _probeTimer = Timer.periodic(probeInterval, (_) => probeNow());
    } else if (!shouldProbe) {
      _probeTimer?.cancel();
      _probeTimer = null;
    }
  }

  void _recompute({bool probing = false}) {
    if (!mounted) return;
    state = state.copyWith(
      status: resolvePrinterStatus(
        hasPrinter: _settings.hasPrinter,
        probeReachable: _probeReachable,
        lastPrintSucceeded: _lastPrintSucceeded,
      ),
      probing: probing,
    );
  }

  /// Probe now (never prints). No-op without a Wi-Fi printer.
  Future<void> probeNow() async {
    final s = _settings;
    if (!s.hasPrinter || s.printerKind != PrinterKind.wifi) {
      _recompute();
      return;
    }
    if (state.probing) return;
    _recompute(probing: true);
    final reachable = await const PrinterService().probeConfigured(
      kind: s.printerKind,
      host: s.printerIp,
      port: s.printerPort,
    );
    if (!mounted) return;
    // Config changed mid-probe: the result is about the old
    // printer; the config listener already reset + reprobed.
    if (_keyOf(_settings) != _configKey) return;
    _probeReachable = reachable;
    state = state.copyWith(lastProbeAt: DateTime.now());
    _recompute();
  }

  /// Record an explicit print / test-print outcome. A failure
  /// marks the printer offline immediately (banner + heartbeat);
  /// a success marks it online.
  void recordPrintResult(bool succeeded) {
    _lastPrintSucceeded = succeeded;
    if (succeeded) _probeReachable = true;
    state = state.copyWith(lastPrintAt: DateTime.now());
    _recompute();
  }

  @override
  void dispose() {
    _probeTimer?.cancel();
    super.dispose();
  }
}

final printerStatusProvider =
    StateNotifierProvider<PrinterStatusNotifier, PrinterStatusState>(
  (ref) => PrinterStatusNotifier(ref),
);

// =====================================================================
// Printed orders (duplicate-print prevention, per account)
// =====================================================================

class PrintedOrdersNotifier
    extends StateNotifier<Map<String, DateTime>> {
  PrintedOrdersNotifier(this._ref) : super(const {}) {
    _scope = _scopeOf(_ref.read(settingsProvider));
    unawaited(_load());
    _ref.listen<AppSettings>(settingsProvider, (previous, next) {
      if (!mounted) return;
      final scope = _scopeOf(next);
      if (scope == _scope) return;
      _scope = scope;
      state = const {};
      unawaited(_load());
    });
  }

  final Ref _ref;
  String _scope = 'demo';
  int _loadGeneration = 0;

  static String _scopeOf(AppSettings s) => s.demoMode
      ? 'demo'
      : (s.accountId.trim().isEmpty ? 'legacy' : s.accountId.trim());

  Future<void> _load() async {
    final generation = ++_loadGeneration;
    final loaded = await PrintedOrdersStore(_scope).load();
    if (!mounted || generation != _loadGeneration) return;
    state = loaded;
  }

  DateTime? printedAt(String orderId) => state[orderId];

  /// Persist a successful explicit print (id + timestamp).
  Future<void> record(String orderId) async {
    state = {...state, orderId: DateTime.now()};
    await PrintedOrdersStore(_scope).save(state);
  }
}

final printedOrdersProvider =
    StateNotifierProvider<PrintedOrdersNotifier, Map<String, DateTime>>(
  (ref) => PrintedOrdersNotifier(ref),
);

// =====================================================================
// Device session (/me + locations + heartbeat, 140fa9c)
// =====================================================================

enum DeviceSessionPhase { demo, loading, ready, legacy, blocked, error }

class DeviceSessionState {
  const DeviceSessionState({
    this.phase = DeviceSessionPhase.demo,
    this.me,
    this.locations = const [],
    this.selectedAccountId = '',
    this.selectedLocation,
    this.error,
    this.switching = false,
  });

  final DeviceSessionPhase phase;
  final MeInfo? me;

  /// Backend-returned locations for the selected account only.
  /// Staff see exactly one; the client offers nothing else.
  final List<DeviceLocation> locations;
  final String selectedAccountId;
  final DeviceLocation? selectedLocation;

  /// French, staff-safe error (switch refusal, blocked, …).
  final String? error;
  final bool switching;

  List<AccountCandidate> get candidates => me?.candidates ?? const [];
  bool get canSwitchAccount => candidates.length > 1;

  /// Staff bound to /me locationId: selector is locked.
  bool get locationLocked => (me?.locationId?.trim().isNotEmpty ?? false);
  bool get isStaff => me?.isStaff ?? false;
  bool get blocked => phase == DeviceSessionPhase.blocked;

  DeviceSessionState copyWith({
    DeviceSessionPhase? phase,
    MeInfo? me,
    List<DeviceLocation>? locations,
    String? selectedAccountId,
    DeviceLocation? selectedLocation,
    bool clearLocation = false,
    String? error,
    bool clearError = false,
    bool? switching,
  }) =>
      DeviceSessionState(
        phase: phase ?? this.phase,
        me: me ?? this.me,
        locations: locations ?? this.locations,
        selectedAccountId: selectedAccountId ?? this.selectedAccountId,
        selectedLocation:
            clearLocation ? null : (selectedLocation ?? this.selectedLocation),
        error: clearError ? null : (error ?? this.error),
        switching: switching ?? this.switching,
      );
}

/// Live session bootstrap + account/location selection +
/// heartbeat lifecycle.
///
/// - On live login: GET /me, pick the persisted candidate (per
///   user) or the backend default, GET /devices/locations with
///   X-Directo-Account, resolve the device location (staff lock
///   wins), start the 90s heartbeat.
/// - /me 404 = older deployment: legacy manual accountId flow,
///   no heartbeat, board behaves exactly as 2.2.0.
/// - Switch: candidate validated first (locations fetch with the
///   candidate header); 403 reverts with a French error and the
///   running session is untouched — no token retry, no loop.
///   On success the stream closes and the cached window clears
///   BEFORE the new account applies; brands/menu/orders/refunds
///   refetch under the new header.
/// - Logout / demo: heartbeat stops immediately.
class DeviceSessionNotifier extends StateNotifier<DeviceSessionState> {
  DeviceSessionNotifier(this._ref) : super(DeviceSessionState()) {
    _heartbeat = HeartbeatService(send: _sendHeartbeat);
    _ref.listen<AppSettings>(settingsProvider, (previous, next) {
      if (!mounted || previous == null) return;
      if (next.demoMode != previous.demoMode) {
        if (next.demoMode) {
          _enterDemo();
        } else {
          unawaited(bootstrap());
        }
      } else if (!next.demoMode && next.baseUrl != previous.baseUrl) {
        unawaited(bootstrap());
      } else if (!next.demoMode &&
          !_applyingAccount &&
          next.accountId != previous.accountId &&
          state.phase == DeviceSessionPhase.ready &&
          next.accountId != state.selectedAccountId) {
        // External (legacy manual) edit while a /me session is
        // live: only candidate accounts may be selected.
        if (state.candidates.any((c) => c.accountId == next.accountId)) {
          unawaited(switchAccount(next.accountId));
        } else {
          // Revert the manual edit; the header must stay on a
          // membership the backend granted.
          _applyingAccount = true;
          _ref
              .read(settingsProvider.notifier)
              .setAccountId(state.selectedAccountId);
          _applyingAccount = false;
          state = state.copyWith(
            error: 'Compte non rattaché à cet utilisateur — '
                'établissement inchangé.',
          );
        }
      }
    });
    String? lastUid = _ref.read(authServiceProvider).currentUser?.uid;
    _ref.listen(authStateProvider, (previous, next) {
      final uid = next.valueOrNull?.uid;
      if (!mounted || uid == lastUid) return;
      lastUid = uid;
      if (_ref.read(settingsProvider).demoMode) return;
      if (uid == null) {
        _generation++;
        _heartbeat.stop();
        state = DeviceSessionState(phase: DeviceSessionPhase.loading);
      } else {
        unawaited(bootstrap());
      }
    });
    // Printer state change -> immediate heartbeat.
    _ref.listen<PrinterStatusState>(printerStatusProvider, (previous, next) {
      if (previous?.status != next.status ||
          previous?.lastPrintAt != next.lastPrintAt) {
        _heartbeat.notifyChanged();
      }
    });
    if (!_ref.read(settingsProvider).demoMode &&
        _ref.read(authServiceProvider).currentUser != null) {
      unawaited(bootstrap());
    }
  }

  final Ref _ref;
  late final HeartbeatService _heartbeat;
  int _generation = 0;
  bool _applyingAccount = false;
  String? _installationId;

  AppSettings get _settings => _ref.read(settingsProvider);

  void _enterDemo() {
    _generation++;
    _heartbeat.stop();
    state = DeviceSessionState(phase: DeviceSessionPhase.demo);
  }

  /// Manual retry (blocked/error banner, foreground return).
  /// Bounded: one bootstrap per call, never a loop.
  void retryIfNeeded() {
    if (_settings.demoMode) return;
    if (state.phase == DeviceSessionPhase.ready ||
        state.phase == DeviceSessionPhase.legacy) {
      _heartbeat.notifyChanged();
      return;
    }
    unawaited(bootstrap());
  }

  void heartbeatNow() => _heartbeat.notifyChanged();

  Future<bool> _sendHeartbeat() async {
    final location = state.selectedLocation;
    if (_settings.demoMode ||
        state.phase != DeviceSessionPhase.ready ||
        location == null ||
        _ref.read(authServiceProvider).currentUser == null) {
      return false;
    }
    _installationId ??= await InstallationIdStore().loadOrCreate();
    await _ref.read(apiClientProvider).sendHeartbeat(
          installationId: _installationId!,
          locationId: location.id,
          printer: _ref.read(printerStatusProvider).status,
        );
    return true;
  }

  Future<String?> _prefsGet(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(key);
    } catch (_) {
      return null;
    }
  }

  Future<void> _prefsSet(String key, String value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    } catch (_) {}
  }

  void _mirrorLocation(DeviceLocation? location) {
    _ref.read(settingsProvider.notifier).setActiveLocation(
          location?.name ?? '',
          id: location?.id ?? '',
        );
  }

  void _applyAccount(String accountId) {
    if (_settings.accountId == accountId) return;
    // Close stream + clear cached window of the OLD scope
    // before the new header applies (140fa9c).
    _ref.read(ordersProvider.notifier).resetForScopeChange();
    _applyingAccount = true;
    _ref.read(settingsProvider.notifier).setAccountId(accountId);
    _applyingAccount = false;
  }

  void _refetchTenantData() {
    unawaited(_ref.read(brandsProvider.notifier).refreshFromBackend());
    unawaited(_ref.read(menuProvider.notifier).refreshFromBackend());
    unawaited(_ref.read(refundsProvider.notifier).refresh());
  }

  /// Fetch /me + locations and apply the session. Safe to call
  /// repeatedly; superseded runs are ignored by generation.
  Future<void> bootstrap() async {
    if (_settings.demoMode) {
      _enterDemo();
      return;
    }
    final uid = _ref.read(authServiceProvider).currentUser?.uid;
    if (uid == null) {
      _heartbeat.stop();
      state = DeviceSessionState(phase: DeviceSessionPhase.loading);
      return;
    }
    final generation = ++_generation;
    bool current() => mounted && generation == _generation;
    state = state.copyWith(
      phase: DeviceSessionPhase.loading,
      clearError: true,
    );
    final api = _ref.read(apiClientProvider);

    MeInfo me;
    try {
      me = await api.fetchMe();
    } on ApiException catch (e) {
      if (!current()) return;
      if (e.statusCode == 404) {
        // Older deployment without /me: legacy manual accountId.
        _heartbeat.stop();
        state = DeviceSessionState(
          phase: DeviceSessionPhase.legacy,
          selectedAccountId: _settings.accountId,
        );
        return;
      }
      if (e.statusCode == 403 && _settings.accountId.trim().isNotEmpty) {
        // Persisted selection may be revoked: one bounded
        // re-read without the header to learn the candidates.
        try {
          me = await api.fetchMe(omitAccount: true);
        } on ApiException catch (retryError) {
          if (!current()) return;
          if (retryError.statusCode == 404) {
            _heartbeat.stop();
            state = DeviceSessionState(
              phase: DeviceSessionPhase.legacy,
              selectedAccountId: _settings.accountId,
            );
            return;
          }
          _sessionError(retryError);
          return;
        } catch (_) {
          if (current()) _sessionError(null);
          return;
        }
      } else {
        _sessionError(e);
        return;
      }
    } catch (_) {
      if (current()) _sessionError(null);
      return;
    }
    if (!current()) return;

    final persistedAccount = await _prefsGet('directo.account.$uid');
    if (!current()) return;
    var selected = resolveAccountSelection(
      me,
      persistedAccountId: persistedAccount ?? _settings.accountId,
    );
    if (selected == null) {
      _heartbeat.stop();
      const message = 'Aucun restaurant rattaché à ce compte. '
          'Contactez Directo pour activer cette tablette.';
      _ref.read(ordersProvider.notifier).resetForScopeChange(error: message);
      state = DeviceSessionState(
        phase: DeviceSessionPhase.blocked,
        me: me,
        error: message,
      );
      return;
    }

    // Locations for the selected account; a revoked candidate
    // 403s — walk the remaining candidates once, in order.
    List<DeviceLocation>? locations;
    ApiException? lastError;
    final tried = <String>{};
    var selectedAccount = selected;
    var candidate = selectedAccount;
    while (locations == null) {
      tried.add(candidate);
      try {
        locations = await api.fetchLocations(accountOverride: candidate);
        selectedAccount = candidate;
      } on ApiException catch (e) {
        if (!current()) return;
        lastError = e;
        if (e.statusCode != 403) break;
        final next = me.candidates
            .map((c) => c.accountId)
            .where((id) => !tried.contains(id))
            .firstOrNull;
        if (next == null) break;
        candidate = next;
      } catch (_) {
        if (current()) _sessionError(null);
        return;
      }
    }
    if (!current()) return;
    if (locations == null) {
      if (lastError?.statusCode == 403) {
        _heartbeat.stop();
        const message = 'Accès refusé pour ce compte. '
            'Contactez Directo si le problème persiste.';
        _ref
            .read(ordersProvider.notifier)
            .resetForScopeChange(error: message);
        state = DeviceSessionState(
          phase: DeviceSessionPhase.blocked,
          me: me,
          selectedAccountId: selectedAccount,
          error: message,
        );
      } else {
        // Transient (503/network): apply the account so orders
        // sync can proceed; locations/heartbeat retry on
        // foreground or manual retry. Board stays honest via
        // the orders offline banner.
        _applyAccount(selectedAccount);
        state = DeviceSessionState(
          phase: DeviceSessionPhase.error,
          me: me,
          selectedAccountId: selectedAccount,
          error: 'Établissements non chargés — '
              'reconnexion automatique en cours.',
        );
        _refetchTenantData();
      }
      return;
    }

    final persistedLocation =
        await _prefsGet('directo.location.$uid.$selectedAccount');
    if (!current()) return;
    final location = resolveLocationSelection(
      locations,
      lockedLocationId: me.locationId,
      persistedLocationId: persistedLocation,
    );
    _applyAccount(selectedAccount);
    unawaited(_prefsSet('directo.account.$uid', selectedAccount));
    final blocked = sessionBlocked(me: me, location: location);
    if (blocked) {
      _heartbeat.stop();
      const message = 'Aucun établissement rattaché à ce compte. '
          'Contactez Directo pour activer cette tablette.';
      _ref.read(ordersProvider.notifier).resetForScopeChange(error: message);
      _mirrorLocation(null);
      state = DeviceSessionState(
        phase: DeviceSessionPhase.blocked,
        me: me,
        locations: locations,
        selectedAccountId: selectedAccount,
        error: message,
      );
      return;
    }
    _mirrorLocation(location);
    state = DeviceSessionState(
      phase: DeviceSessionPhase.ready,
      me: me,
      locations: locations,
      selectedAccountId: selectedAccount,
      selectedLocation: location,
    );
    if (location != null) {
      if (_heartbeat.running) {
        _heartbeat.notifyChanged();
      } else {
        _heartbeat.start();
      }
    } else {
      // Owner without locations: account-wide, no device
      // location to report yet.
      _heartbeat.stop();
    }
    _refetchTenantData();
  }

  void _sessionError(ApiException? e) {
    _heartbeat.stop();
    state = state.copyWith(
      phase: DeviceSessionPhase.error,
      error: e?.statusCode == 403
          ? 'Accès refusé pour ce compte. Contactez Directo.'
          : 'Session non vérifiée — vérifiez la connexion, '
              'puis touchez Réessayer.',
    );
  }

  /// Switch the selected account. Validates the candidate
  /// first; on 403 the running session is untouched (revert)
  /// and a French error is returned. No retry loop.
  Future<String?> switchAccount(String accountId) async {
    final candidate = accountId.trim();
    if (state.switching ||
        candidate.isEmpty ||
        candidate == state.selectedAccountId ||
        state.phase == DeviceSessionPhase.demo ||
        state.phase == DeviceSessionPhase.legacy) {
      return null;
    }
    if (!state.candidates.any((c) => c.accountId == candidate)) {
      return 'Compte non rattaché à cet utilisateur.';
    }
    final generation = ++_generation;
    state = state.copyWith(switching: true, clearError: true);
    List<DeviceLocation> locations;
    try {
      locations = await _ref
          .read(apiClientProvider)
          .fetchLocations(accountOverride: candidate);
    } on ApiException catch (e) {
      if (!mounted || generation != _generation) return null;
      final message = e.statusCode == 403
          ? 'Accès refusé pour ce compte — établissement inchangé.'
          : 'Changement impossible pour le moment — '
              'établissement inchangé.';
      state = state.copyWith(switching: false, error: message);
      return message;
    } catch (_) {
      if (!mounted || generation != _generation) return null;
      const message =
          'Changement impossible pour le moment — établissement inchangé.';
      state = state.copyWith(switching: false, error: message);
      return message;
    }
    if (!mounted || generation != _generation) return null;
    final uid = _ref.read(authServiceProvider).currentUser?.uid ?? '';
    final persistedLocation =
        await _prefsGet('directo.location.$uid.$candidate');
    if (!mounted || generation != _generation) return null;
    final me = state.me;
    final location = resolveLocationSelection(
      locations,
      lockedLocationId: me?.locationId,
      persistedLocationId: persistedLocation,
    );
    // Stream closes + cache clears inside _applyAccount,
    // before the new X-Directo-Account header applies.
    _applyAccount(candidate);
    if (uid.isNotEmpty) {
      unawaited(_prefsSet('directo.account.$uid', candidate));
    }
    final blocked =
        me != null && sessionBlocked(me: me, location: location);
    _mirrorLocation(blocked ? null : location);
    state = DeviceSessionState(
      phase:
          blocked ? DeviceSessionPhase.blocked : DeviceSessionPhase.ready,
      me: me,
      locations: locations,
      selectedAccountId: candidate,
      selectedLocation: blocked ? null : location,
      error: blocked
          ? 'Aucun établissement rattaché à ce compte. '
              'Contactez Directo pour activer cette tablette.'
          : null,
    );
    if (blocked || location == null) {
      _heartbeat.stop();
      if (blocked) {
        _ref
            .read(ordersProvider.notifier)
            .resetForScopeChange(error: state.error);
      }
    } else if (_heartbeat.running) {
      _heartbeat.notifyChanged();
    } else {
      _heartbeat.start();
    }
    _refetchTenantData();
    return null;
  }

  /// Select the device location. Only backend-returned
  /// locations are accepted, and never against a staff lock.
  void selectLocation(DeviceLocation location) {
    if (state.locationLocked) return;
    if (!state.locations.any((l) => l.id == location.id)) return;
    if (state.selectedLocation?.id == location.id) return;
    state = state.copyWith(selectedLocation: location, clearError: true);
    _mirrorLocation(location);
    final uid = _ref.read(authServiceProvider).currentUser?.uid ?? '';
    if (uid.isNotEmpty && state.selectedAccountId.isNotEmpty) {
      unawaited(_prefsSet(
        'directo.location.$uid.${state.selectedAccountId}',
        location.id,
      ));
    }
    if (_heartbeat.running) {
      _heartbeat.notifyChanged();
    } else if (state.phase == DeviceSessionPhase.ready) {
      _heartbeat.start();
    }
    _ref.read(ordersProvider.notifier).refresh();
  }

  @override
  void dispose() {
    _heartbeat.stop();
    super.dispose();
  }
}

final deviceSessionProvider =
    StateNotifierProvider<DeviceSessionNotifier, DeviceSessionState>(
  (ref) => DeviceSessionNotifier(ref),
);
