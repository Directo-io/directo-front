import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme.dart';
import '../../data/background_service.dart';
import '../../data/providers.dart';
import '../strings.dart';
import '../widgets/top_bar.dart';
import 'history_screen.dart';
import 'menu_screen.dart';
import 'orders_screen.dart';

/// RusHour-style shell: minimal top bar, content, bottom nav
/// (Commandes / Produits / Historique). Réglages opens from the
/// top-bar gear as its own page.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeFirstLaunchPrompt();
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
      // Re-promote the service if Android stopped it meanwhile.
      BackgroundService.start();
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
        title: const Text('Recevoir les commandes en arrière-plan'),
        content: const Text(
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
            child: const Text('Plus tard'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Autoriser'),
          ),
        ],
      ),
    );
    if (go != true) return;
    await BackgroundService.requestNotificationPermission();
    await BackgroundService.requestIgnoreBatteryOptimizations();
  }

  @override
  Widget build(BuildContext context) {
    final orders = ref.watch(ordersProvider);
    final settings = ref.watch(settingsProvider);
    // Never show the offline banner in demo mode.
    final showOffline = !settings.demoMode && !orders.online;

    return Scaffold(
      backgroundColor: DirectoColors.bg,
      body: Column(
        children: <Widget>[
          const TopBar(),
          if (showOffline)
            Container(
              width: double.infinity,
              color: DirectoColors.red,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
              child: Row(
                children: <Widget>[
                  Icon(Icons.wifi_off, color: Colors.white, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'HORS LIGNE — vérifiez la connexion.'
                      '${orders.queuedCount > 0 ? ' ${orders.queuedCount} action(s) en attente de synchronisation.' : ' Les commandes peuvent être retardées.'}',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: IndexedStack(
              index: _index,
              children: const <Widget>[
                OrdersScreen(),
                MenuScreen(),
                HistoryScreen(),
              ],
            ),
          ),
          _BottomNav(
            index: _index,
            nouvellesCount: orders.nouvellesCount,
            strings: AppStrings(settings.language),
            onSelect: (i) => setState(() => _index = i),
          ),
        ],
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({
    required this.index,
    required this.nouvellesCount,
    required this.strings,
    required this.onSelect,
  });

  final int index;
  final int nouvellesCount;
  final AppStrings strings;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: DirectoColors.bg,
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
              onTap: () => onSelect(2),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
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
          padding: const EdgeInsets.symmetric(vertical: 10),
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
                        constraints: const BoxConstraints(minWidth: 20),
                        height: 20,
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        decoration: BoxDecoration(
                          color: DirectoColors.terracotta,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$badge',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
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
