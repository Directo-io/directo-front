import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../domain/order.dart';
import '../strings.dart';
import '../widgets/order_detail.dart';
import '../widgets/order_row.dart';

/// Commandes: three tabs (En cours / Terminées / Annulées),
/// search, one clean row per order. Tap a row → right drawer.
class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  Timer? _ticker;
  String _query = '';

  @override
  void initState() {
    super.initState();
    // Keep age labels fresh.
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  bool _matchesQuery(KitchenOrder order) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final haystack = <String>[
      order.displayNumber,
      order.customerName,
      order.provider.label,
      order.brandName,
      for (final item in order.items) item.name,
    ].join(' ').toLowerCase();
    return haystack.contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ordersProvider);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(ordersProvider.notifier);
    final visible = state.filtered.where(_matchesQuery).toList();
    final strings = AppStrings(settings.language);
    final scheduled = state.orders
        .where((o) => o.isScheduled && !o.status.isDone)
        .toList()
      ..sort((a, b) => a.scheduledFor!.compareTo(b.scheduledFor!));

    return Stack(
      children: <Widget>[
        Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 18, 28, 14),
              child: Row(
                children: <Widget>[
                  for (final filter in OrderFilter.values) ...<Widget>[
                    _Tab(
                      label: switch (filter) {
                        OrderFilter.enCours => strings.enCours,
                        OrderFilter.terminees => strings.terminees,
                        OrderFilter.annulees => strings.annulees,
                      },
                      count: state.countFor(filter),
                      active: state.filter == filter,
                      alert: filter == OrderFilter.enCours &&
                          state.nouvellesCount > 0,
                      onTap: () => notifier.setFilter(filter),
                    ),
                    const SizedBox(width: 10),
                  ],
                  const Spacer(),
                  SizedBox(
                    width: 340,
                    child: TextField(
                      onChanged: (value) => setState(() => _query = value),
                      decoration: InputDecoration(
                        hintText: strings.searchOrder,
                        prefixIcon:
                            Icon(Icons.search, color: DirectoColors.faint),
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 13,
                        ),
                      ),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: DirectoColors.ink,
                      ),
                    ),
                  ),
                  if (!settings.demoMode)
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
            for (final order in scheduled) _ScheduledBanner(order: order),
            Expanded(
              child: visible.isEmpty
                  ? _Empty(
                      searching: _query.trim().isNotEmpty,
                      filter: state.filter,
                    )
                  : ListView.builder(
                      itemCount: visible.length,
                      itemBuilder: (context, i) {
                        final order = visible[i];
                        return OrderRow(
                          key: ValueKey<String>(order.id),
                          order: order,
                          onTap: () => showOrderDrawer(context, order.id),
                        );
                      },
                    ),
            ),
          ],
        ),
        if (settings.demoMode)
          Positioned(
            right: 24,
            bottom: 20,
            child: FloatingActionButton.extended(
              onPressed: () => notifier.addDemoOrder(),
              backgroundColor: DirectoColors.ink,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add, size: 20),
              label: const Text(
                'Commande démo',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
      ],
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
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
    return Material(
      color: active ? DirectoColors.ink : Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? DirectoColors.ink : DirectoColors.border,
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                label,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: active ? Colors.white : DirectoColors.secondary,
                ),
              ),
              const SizedBox(width: 9),
              Container(
                constraints: const BoxConstraints(minWidth: 26),
                height: 26,
                padding: const EdgeInsets.symmetric(horizontal: 7),
                decoration: BoxDecoration(
                  color: alert
                      ? DirectoColors.terracotta
                      : active
                          ? Colors.white24
                          : DirectoColors.panel,
                  borderRadius: BorderRadius.circular(13),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: alert || active
                        ? Colors.white
                        : DirectoColors.secondary,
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

class _Empty extends StatelessWidget {
  const _Empty({required this.searching, required this.filter});

  final bool searching;
  final OrderFilter filter;

  @override
  Widget build(BuildContext context) {
    final (title, subtitle) = searching
        ? (
            'Aucun résultat',
            'Essayez un numéro, un client ou un produit.',
          )
        : switch (filter) {
            OrderFilter.enCours => (
                'Aucune commande en cours',
                'Les nouvelles commandes Uber Eats et Deliveroo '
                    'apparaîtront ici automatiquement.',
              ),
            OrderFilter.terminees => (
                'Aucune commande terminée',
                'Les commandes remises aux livreurs seront listées ici.',
              ),
            OrderFilter.annulees => (
                'Aucune commande annulée',
                'Bonne nouvelle : rien à signaler.',
              ),
          };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.check_circle_outline,
              size: 52,
              color: DirectoColors.faint,
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: DirectoColors.secondary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: DirectoColors.faint,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Scheduled order warning: "à préparer" countdown banner.
class _ScheduledBanner extends StatelessWidget {
  const _ScheduledBanner({required this.order});

  final KitchenOrder order;

  @override
  Widget build(BuildContext context) {
    final diff = order.scheduledFor!.difference(DateTime.now()).inMinutes;
    final label =
        diff <= 0 ? 'À préparer maintenant' : 'À préparer dans $diff min';
    return Material(
      color: DirectoColors.warnBg,
      child: InkWell(
        onTap: () => showOrderDrawer(context, order.id),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: DirectoColors.warnBorder),
            ),
          ),
          child: Row(
            children: <Widget>[
              const Icon(Icons.schedule,
                  size: 22, color: DirectoColors.warnText),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Commande programmée ${order.displayNumber} · '
                  '${order.customerName} — $label '
                  '(pour ${order.scheduledFor!.hour.toString().padLeft(2, '0')}:'
                  '${order.scheduledFor!.minute.toString().padLeft(2, '0')})',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: DirectoColors.warnText,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right, color: DirectoColors.warnText),
            ],
          ),
        ),
      ),
    );
  }
}
