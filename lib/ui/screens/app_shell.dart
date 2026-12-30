import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme.dart';
import '../../data/background_service.dart';
import '../../data/providers.dart';
import '../../domain/order.dart';
import '../../domain/refund.dart';
import '../print_flow.dart';
import '../strings.dart';
import 'settings_screen.dart';
import '../widgets/device_session_widgets.dart';
import '../widgets/top_bar.dart';
import 'history_screen.dart';
import 'menu_screen.dart';
import 'orders_screen.dart';

/// RusHour-style shell: minimal top bar, content, bottom nav
/// (Commandes / Produits / Historique). Réglages opens from the
/// top-bar gear as its own page.
class AppShell extends ConsumerStatefulWidget {
  AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with WidgetsBindingObserver {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Keep listening for orders in background / screen off.
    BackgroundService.start();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _maybeOnboarding();
      await _maybeFirstLaunchPrompt();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    BackgroundService.appInForeground = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.resumed) {
      // Re-promote the service if Android stopped it meanwhile,
      // and resync orders (stream reconnect + changes) at once.
      BackgroundService.start();
      ref.read(ordersProvider.notifier).onForeground();
      // Session/heartbeat recovery on return (bounded, no loop).
      ref.read(deviceSessionProvider.notifier).retryIfNeeded();
      ref.read(printerStatusProvider.notifier).probeNow();
    }
  }

  /// First launch: explain why Directo needs notifications +
  /// battery-optimization exemption, then ask for both.
  Future<void> _maybeFirstLaunchPrompt() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('directo.backgroundPromptDone') ?? false) return;
      await prefs.setBool('directo.backgroundPromptDone', true);
    } catch (_) {
      return;
    }
    if (!mounted) return;
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Recevoir les commandes en arrière-plan'),
        content: Text(
          'Directo doit continuer à recevoir les commandes même '
          'quand l\'application est en arrière-plan ou l\'écran éteint. '
          'Pour cela, autorisez les notifications et exemptez Directo '
          'de l\'optimisation de batterie.\n\n'
          'Sans cela, Android peut endormir Directo et retarder '
          'les commandes pendant le service.',
          style: TextStyle(fontSize: 15.5, height: 1.45),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Plus tard'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('Autoriser'),
          ),
        ],
      ),
    );
    if (go != true) return;
    await BackgroundService.requestNotificationPermission();
    await BackgroundService.requestIgnoreBatteryOptimizations();
  }

  /// Supplier cut-off reminder text when within 60 min before
  /// cut-off (or just passed), else null.
  String? _supplierReminderDue(AppSettings settings) {
    if (!settings.supplierReminder) return null;
    final parts = settings.supplierCutoff.split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    final now = DateTime.now();
    final cutoff = DateTime(now.year, now.month, now.day, hour, minute);
    final diff = cutoff.difference(now).inMinutes;
    if (diff < -30 || diff > 60) return null;
    final who = settings.supplierName.trim().isEmpty
        ? 'votre fournisseur'
        : settings.supplierName.trim();
    return diff >= 0
        ? 'Commande fournisseur : plus que $diff min avant la '
            'clôture ($who, ${settings.supplierCutoff}).'
        : 'Commande fournisseur : clôture $who dépassée '
            '(${settings.supplierCutoff}) — vérifiez si la commande '
            'est partie.';
  }

  /// First-launch onboarding wizard: restaurant -> marques ->
  /// imprimante -> test. Skippable, shown once.
  Future<void> _maybeOnboarding() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('directo.onboardingDone') ?? false) return;
      await prefs.setBool('directo.onboardingDone', true);
    } catch (_) {
      return;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _OnboardingWizard(),
    );
  }

  @override
  Widget build(BuildContext context) {
    // New refund (demo timer / live refresh): notify + badge.
    ref.listen(refundsProvider, (previous, next) {
      final before = previous?.unreadCount ?? 0;
      if (next.unreadCount > before && next.refunds.isNotEmpty) {
        final refund = next.refunds.first;
        showSnack(
          context,
          'Nouveau remboursement ${refund.displayNumber} · '
          '${refund.reason} · -${(refund.amountCents / 100).toStringAsFixed(2).replaceAll('.', ',')} € '
          '(${refund.source.label}) — voir Historique.',
        );
      }
    });
    final orders = ref.watch(ordersProvider);
    final refundsUnread = ref.watch(refundsProvider).unreadCount;
    final settings = ref.watch(settingsProvider);
    final session = ref.watch(deviceSessionProvider);
    final printerStatus = ref.watch(printerStatusProvider);
    final brandsNotifier = ref.watch(brandsProvider.notifier);
    final offlineStores = brandsNotifier.offlineStores;
    final supplierDue = _supplierReminderDue(settings);
    // Never show the offline banner in demo mode.
    final showOffline = !settings.demoMode && !orders.online;
    final kitchen = settings.kitchenMode && _index == 0;

    return Scaffold(
      backgroundColor: DirectoColors.bg,
      body: Column(
        children: <Widget>[
          if (!kitchen) TopBar(),
          if (!settings.demoMode &&
              settings.hasPrinter &&
              printerStatus.status == PrinterStatus.offline)
            PrinterWarningBanner(
              printerLabel: settings.printerLabel,
              onProbe: () =>
                  ref.read(printerStatusProvider.notifier).probeNow(),
              onOpenSettings: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SettingsScreen(
                    section: SettingsSection.imprimantes,
                  ),
                ),
              ),
            ),
          if (!settings.demoMode &&
              session.phase == DeviceSessionPhase.error &&
              session.error != null)
            Container(
              width: double.infinity,
              color: DirectoColors.warnBg,
              padding: EdgeInsets.symmetric(horizontal: 22, vertical: 8),
              child: Row(children: [
                Icon(Icons.cloud_off_outlined,
                    color: DirectoColors.warnText, size: 22),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    session.error!,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: DirectoColors.warnText,
                    ),
                  ),
                ),
                SizedBox(width: 12),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: () => ref
                        .read(deviceSessionProvider.notifier)
                        .retryIfNeeded(),
                    style: FilledButton.styleFrom(
                      backgroundColor: DirectoColors.charcoal,
                      foregroundColor: Colors.white,
                      textStyle: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                    child: Text('Réessayer'),
                  ),
                ),
              ]),
            ),
          if (showOffline)
            Container(
              width: double.infinity,
              color: DirectoColors.red,
              padding: EdgeInsets.symmetric(horizontal: 22, vertical: 10),
              child: Row(
                children: <Widget>[
                  Icon(Icons.wifi_off, color: DirectoColors.card, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'HORS LIGNE — commandes possiblement périmées, '
                      'décisions désactivées. Reconnexion automatique…',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: DirectoColors.card,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          for (final (brand, store) in offlineStores)
            Container(
              width: double.infinity,
              color: Color(0xFFB45309),
              padding: EdgeInsets.symmetric(horizontal: 22, vertical: 8),
              child: Row(
                children: <Widget>[
                  Icon(Icons.cloud_off_outlined,
                      color: DirectoColors.card, size: 22),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Magasin hors ligne : ${brand.shortName} sur '
                      '${store.provider.label} — les commandes sont '
                      'bloquées côté plateforme.',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: DirectoColors.card,
                      ),
                    ),
                  ),
                  SizedBox(width: 12),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: () async {
                        final error = await brandsNotifier.reopenStore(
                          brand.id,
                          store.storeId,
                        );
                        if (!mounted) return;
                        showSnack(
                          context,
                          error ??
                              '${brand.shortName} rouvert sur '
                                  '${store.provider.label}.',
                        );
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: DirectoColors.card,
                        foregroundColor: Color(0xFFB45309),
                        textStyle: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      child: Text('Rouvrir'),
                    ),
                  ),
                ],
              ),
            ),
          if (supplierDue != null && !kitchen)
            Container(
              width: double.infinity,
              color: DirectoColors.warnBg,
              padding: EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              child: Row(
                children: <Widget>[
                  Icon(Icons.local_shipping_outlined,
                      color: DirectoColors.warnText, size: 22),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      supplierDue,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: DirectoColors.warnText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            key: ValueKey('shell-stack'),
            child: !settings.demoMode && session.blocked
                ? SessionBlockedView(
                    message: session.error ??
                        'Aucun établissement rattaché à ce compte.',
                    onRetry: () => ref
                        .read(deviceSessionProvider.notifier)
                        .retryIfNeeded(),
                    onLogout: () =>
                        ref.read(authServiceProvider).signOut(),
                  )
                : IndexedStack(
              index: _index,
                  children: <Widget>[
                    OrdersScreen(),
                    MenuScreen(),
                    HistoryScreen(),
                  ],
                ),
          ),
          if (!kitchen) _BottomNav(
            index: _index,
            nouvellesCount: orders.nouvellesCount,
            refundsUnread: refundsUnread,
            strings: AppStrings(settings.language),
            onSelect: (i) => setState(() => _index = i),
          ),
        ],
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  _BottomNav({
    required this.index,
    required this.nouvellesCount,
    required this.refundsUnread,
    required this.strings,
    required this.onSelect,
  });

  final int index;
  final int nouvellesCount;
  final int refundsUnread;
  final AppStrings strings;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: DirectoColors.card,
        border: Border(top: BorderSide(color: DirectoColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: <Widget>[
            _NavItem(
              icon: Icons.receipt_long_outlined,
              label: strings.commandes,
              active: index == 0,
              badge: nouvellesCount,
              onTap: () => onSelect(0),
            ),
            _NavItem(
              icon: Icons.restaurant_menu,
              label: strings.produits,
              active: index == 1,
              onTap: () => onSelect(1),
            ),
            _NavItem(
              icon: Icons.history,
              label: strings.historique,
              active: index == 2,
              badge: refundsUnread,
              onTap: () => onSelect(2),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final color = active ? DirectoColors.terracotta : DirectoColors.secondary;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Icon(icon, size: 25, color: color),
                  if (badge > 0)
                    Positioned(
                      top: -6,
                      right: -14,
                      child: Container(
                        constraints: BoxConstraints(minWidth: 20),
                        height: 20,
                        padding: EdgeInsets.symmetric(horizontal: 5),
                        decoration: BoxDecoration(
                          color: DirectoColors.blue,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$badge',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: DirectoColors.card,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Onboarding wizard (first launch): restaurant, marques,
/// imprimante, test. Demo-safe, every step skippable.
class _OnboardingWizard extends ConsumerStatefulWidget {
  _OnboardingWizard();

  @override
  ConsumerState<_OnboardingWizard> createState() => _OnboardingWizardState();
}

class _OnboardingWizardState extends ConsumerState<_OnboardingWizard> {
  int _step = 0;
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: ref.read(settingsProvider).restaurantName,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brands = ref.watch(brandsProvider);
    final settings = ref.watch(settingsProvider);
    final titles = [
      'Bienvenue sur Directo',
      'Vos marques',
      'Imprimante cuisine',
      'Testez le flux',
    ];
    return AlertDialog(
      title: Text(titles[_step]),
      content: SizedBox(
        width: 520,
        child: switch (_step) {
          0 => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Toutes vos commandes Uber Eats et Deliveroo, '
                  'toutes vos marques, une seule tablette. '
                  'Comment s\'appelle votre restaurant ?',
                  style: TextStyle(fontSize: 15.5, height: 1.45),
                ),
                SizedBox(height: 16),
                TextField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: 'Nom du restaurant',
                  ),
                ),
              ],
            ),
          1 => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Chaque marque a ses magasins Uber/Deliveroo, '
                  'sa pause et son son d\'alerte. '
                  'En démo, voici vos marques :',
                  style: TextStyle(fontSize: 15.5, height: 1.45),
                ),
                SizedBox(height: 12),
                for (final brand in brands)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.storefront_outlined,
                            color: DirectoColors.terracotta),
                        SizedBox(width: 10),
                        Expanded(child: Text(brand.name)),
                        Text(
                          brand.stores.map((s) => s.provider.label).join(' · '),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: DirectoColors.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          2 => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  settings.hasPrinter
                      ? 'Imprimante sélectionnée : '
                          '${settings.printerLabel}.'
                      : 'Aucune imprimante pour l\'instant. '
                          'Directo peut la trouver tout seul '
                          '(Wi-Fi ou Bluetooth) dans Imprimantes. '
                          'Sans imprimante, le ticket s\'affiche '
                          'en aperçu.',
                  style: TextStyle(fontSize: 15.5, height: 1.45),
                ),
                SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SettingsScreen(
                          section: SettingsSection.imprimantes,
                        ),
                      ),
                    );
                  },
                  icon: Icon(Icons.print_outlined),
                  label: Text('Rechercher une imprimante'),
                ),
              ],
            ),
          _ => Text(
              'Une commande de test va arriver avec le son '
              'd\'alerte. Acceptez-la, marquez-la prête, '
              'remettez-la au livreur : c\'est tout le flux.',
              style: TextStyle(fontSize: 15.5, height: 1.45),
            ),
        },
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Passer'),
        ),
        if (_step > 0)
          TextButton(
            onPressed: () => setState(() => _step--),
            child: Text('Retour'),
          ),
        FilledButton(
          onPressed: () async {
            if (_step == 0) {
              final name = _nameController.text.trim();
              if (name.isNotEmpty) {
                await ref
                    .read(settingsProvider.notifier)
                    .save(restaurantName: name);
              }
            }
            if (_step >= 3) {
              if (ref.read(settingsProvider).demoMode) {
                ref.read(ordersProvider.notifier).addDemoOrder();
              }
              if (context.mounted) Navigator.of(context).pop();
            } else {
              setState(() => _step++);
            }
          },
          child: Text(_step >= 3 ? 'Recevoir la commande test' : 'Suivant'),
        ),
      ],
    );
  }
}
