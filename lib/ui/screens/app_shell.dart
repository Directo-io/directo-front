import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../data/providers.dart';
import '../format.dart';
import '../widgets/top_bar.dart';
import 'history_screen.dart';
import 'menu_screen.dart';
import 'orders_screen.dart';
import 'settings_screen.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final orders = ref.watch(ordersProvider);
    final settings = ref.watch(settingsProvider);

    return Scaffold(
      backgroundColor: DirectoColors.bg,
      body: Row(
        children: <Widget>[
          _Rail(
            index: _index,
            nouvellesCount: orders.nouvellesCount,
            restaurantName: settings.restaurantName,
            onSelect: (i) => setState(() => _index = i),
          ),
          Expanded(
            child: Column(
              children: <Widget>[
                const TopBar(),
                if (!orders.online)
                  Container(
                    width: double.infinity,
                    color: DirectoColors.red,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 12,
                    ),
                    child: const Row(
                      children: <Widget>[
                        Icon(Icons.wifi_off, color: Colors.white, size: 22),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'HORS LIGNE — vérifiez la connexion. '
                            'Les commandes peuvent être retardées.',
                            style: TextStyle(
                              fontSize: 16,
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
                      SettingsScreen(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({
    required this.index,
    required this.nouvellesCount,
    required this.restaurantName,
    required this.onSelect,
  });

  final int index;
  final int nouvellesCount;
  final String restaurantName;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 84,
      decoration: const BoxDecoration(
        color: DirectoColors.bg,
        border: Border(right: BorderSide(color: DirectoColors.border)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Column(
        children: <Widget>[
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: DirectoColors.terracotta,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x59D94F30),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: const Text(
              'D',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 18),
          _RailButton(
            icon: Icons.receipt_long_outlined,
            label: 'Commandes',
            active: index == 0,
            badge: nouvellesCount,
            onTap: () => onSelect(0),
          ),
          _RailButton(
            icon: Icons.restaurant_menu,
            label: 'Menu',
            active: index == 1,
            onTap: () => onSelect(1),
          ),
          _RailButton(
            icon: Icons.history,
            label: 'Historique',
            active: index == 2,
            onTap: () => onSelect(2),
          ),
          const Spacer(),
          _RailButton(
            icon: Icons.settings_outlined,
            label: 'Réglages',
            active: index == 3,
            onTap: () => onSelect(3),
          ),
          const SizedBox(height: 10),
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: DirectoColors.green,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              initialsOf(restaurantName),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RailButton extends StatelessWidget {
  const _RailButton({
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: active ? DirectoColors.statusNouvelleBg : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            width: 68,
            child: Stack(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 10, 2, 8),
                  child: Column(
                    children: <Widget>[
                      Icon(icon, size: 26, color: color),
                      const SizedBox(height: 4),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ),
                if (badge > 0)
                  Positioned(
                    top: 4,
                    right: 6,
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
          ),
        ),
      ),
    );
  }
}
