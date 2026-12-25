import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../domain/order.dart';
import '../widgets/order_detail.dart';
import '../widgets/order_row.dart';

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    // Keep ETA / waiting labels fresh.
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ordersProvider);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(ordersProvider.notifier);
    final filtered = state.filtered;
    final selected = state.selected;

    return Stack(
      children: <Widget>[
        Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 4),
              child: Row(
                children: <Widget>[
                  for (final filter in OrderFilter.values) ...<Widget>[
                    _FilterTab(
                      label: filter.label,
                      count: state.countFor(filter),
                      active: state.filter == filter,
                      alert: filter == OrderFilter.nouvelles &&
                          state.countFor(filter) > 0,
                      onTap: () => notifier.setFilter(filter),
                    ),
                    const SizedBox(width: 8),
                  ],
                  const Spacer(),
                  IconButton(
                    tooltip: 'Actualiser',
                    onPressed: () => notifier.refresh(),
                    icon: const Icon(
                      Icons.refresh,
                      color: DirectoColors.secondary,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 20),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    SizedBox(
                      width: 452,
                      child: filtered.isEmpty
                          ? const _FeedEmpty()
                          : ListView.builder(
                              padding: const EdgeInsets.only(right: 4),
                              itemCount: filtered.length,
                              itemBuilder: (context, i) {
                                final order = filtered[i];
                                return OrderRow(
                                  key: ValueKey<String>(order.id),
                                  order: order,
                                  selected: order.id == state.selectedId,
                                  onTap: () => notifier.select(order.id),
                                );
                              },
                            ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: OrderDetail(
                        key: ValueKey<String>(selected?.id ?? 'none'),
                        order: selected,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (settings.demoMode)
          Positioned(
            right: 22,
            bottom: 20,
            child: _DemoCorner(
              rushMode: settings.rushMode,
              demoOffline: state.demoOffline,
              onRush: () =>
                  ref.read(settingsProvider.notifier).setRushMode(
                        !settings.rushMode,
                      ),
              onAddOrder: () => notifier.addDemoOrder(),
              onOffline: () => notifier.toggleDemoOffline(),
            ),
          ),
      ],
    );
  }
}

class _FilterTab extends StatelessWidget {
  const _FilterTab({
    required this.label,
    required this.count,
    required this.active,
    required this.alert,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool active;
  final bool alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final countBg = (active || alert)
        ? DirectoColors.terracotta
        : DirectoColors.border;
    final countFg = (active || alert)
        ? Colors.white
        : const Color(0xFF5A5C64);
    return Material(
      color: active ? DirectoColors.ink : Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                label,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white : DirectoColors.secondary,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                constraints: const BoxConstraints(minWidth: 24),
                height: 24,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: countBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: countFg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeedEmpty extends StatelessWidget {
  const _FeedEmpty();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 30, vertical: 70),
      child: Column(
        children: <Widget>[
          Icon(
            Icons.check_circle_outline,
            size: 48,
            color: DirectoColors.faint,
          ),
          SizedBox(height: 14),
          Text(
            'Aucune commande ici',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: DirectoColors.secondary,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Les nouvelles commandes apparaîtront automatiquement.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14.5, color: DirectoColors.faint),
          ),
        ],
      ),
    );
  }
}

class _DemoCorner extends StatelessWidget {
  const _DemoCorner({
    required this.rushMode,
    required this.demoOffline,
    required this.onRush,
    required this.onAddOrder,
    required this.onOffline,
  });

  final bool rushMode;
  final bool demoOffline;
  final VoidCallback onRush;
  final VoidCallback onAddOrder;
  final VoidCallback onOffline;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: DirectoColors.ink,
        borderRadius: BorderRadius.circular(999),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Text(
            'DÉMO',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: DirectoColors.terracottaSoftBorder,
            ),
          ),
          const SizedBox(width: 10),
          _DemoButton(label: 'Rush vendredi', on: rushMode, onTap: onRush),
          const SizedBox(width: 8),
          _DemoButton(label: '+ Commande', on: false, onTap: onAddOrder),
          const SizedBox(width: 8),
          _DemoButton(label: 'Hors ligne', on: demoOffline, onTap: onOffline),
        ],
      ),
    );
  }
}

class _DemoButton extends StatelessWidget {
  const _DemoButton({
    required this.label,
    required this.on,
    required this.onTap,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: on ? DirectoColors.terracotta : const Color(0xFF2E2E33),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
