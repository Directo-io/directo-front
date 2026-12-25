import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../domain/order.dart';
import '../strings.dart';
import '../widgets/order_detail.dart';
import '../widgets/order_row.dart';
import '../widgets/provider_badge.dart';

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
    final brands = ref.watch(brandsProvider);
    final notifier = ref.read(ordersProvider.notifier);
    final visible =
        state.filteredFor(brands).where(_matchesQuery).toList();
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
                      count: state.countFor(filter, brands),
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
            if (brands.length > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 0, 28, 12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _BrandFilterChip(
                      label: 'Toutes les marques',
                      count: state.orders
                          .where(OrderFilter.enCours.matches)
                          .length,
                      active: state.brandFilterId == null,
                      onTap: () => notifier.setBrandFilter(null),
                    ),
                    for (final brand in brands)
                      _BrandFilterChip(
                        label: brand.shortName,
                        brandId: brand.id,
                        count: state.enCoursCountForBrand(brand),
                        active: state.brandFilterId == brand.id,
                        paused: !brand.open,
                        onTap: () => notifier.setBrandFilter(
                          state.brandFilterId == brand.id ? null : brand.id,
                        ),
                      ),
                  ],
                ),
              ),
            for (final order in scheduled) _ScheduledBanner(order: order),
            if (!settings.demoMode &&
                state.error != null &&
                state.orders.isNotEmpty)
              Container(
                width: double.infinity,
                color: DirectoColors.warnBg,
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 10),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.sync_problem_outlined,
                        color: DirectoColors.warnText, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${state.error} '
                        'Dernière synchronisation : '
                        '${state.lastSync == null ? 'jamais' : '${state.lastSync!.hour.toString().padLeft(2, '0')}:${state.lastSync!.minute.toString().padLeft(2, '0')}'}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: DirectoColors.warnText,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => notifier.refresh(),
                      child: const Text('Réessayer'),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: (!settings.demoMode &&
                      state.lastSync == null &&
                      state.orders.isEmpty &&
                      state.error == null)
                  ? const _LoadingSkeleton()
                  : (!settings.demoMode &&
                          state.lastSync == null &&
                          state.orders.isEmpty &&
                          state.error != null)
                      ? _ErrorState(
                          message: state.error!,
                          onRetry: () => notifier.refresh(),
                        )
                      : visible.isEmpty
                  ? _Empty(
                      searching: _query.trim().isNotEmpty || state.brandFilterId != null,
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

/// Brand filter chip (Toutes + one per brand), RusHour-clean:
/// pill, brand dot, en-cours count, paused brands dimmed.
class _BrandFilterChip extends StatelessWidget {
  const _BrandFilterChip({
    required this.label,
    required this.count,
    required this.active,
    required this.onTap,
    this.brandId,
    this.paused = false,
  });

  final String label;
  final String? brandId;
  final int count;
  final bool active;
  final bool paused;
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
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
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
              if (brandId != null) ...<Widget>[
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: brandDotColor(brandId!),
                  ),
                ),
                const SizedBox(width: 7),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: active ? Colors.white : DirectoColors.secondary,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: active ? Colors.white : DirectoColors.faint,
                ),
              ),
              if (paused) ...<Widget>[
                const SizedBox(width: 6),
                Icon(
                  Icons.pause_circle_outline,
                  size: 16,
                  color: active ? Colors.white : const Color(0xFFB45309),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// First live poll in flight: skeleton rows instead of a blank
/// board (kitchen must see the app is working).
class _LoadingSkeleton extends StatelessWidget {
  const _LoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 12),
      children: <Widget>[
        const Padding(
          padding: EdgeInsets.fromLTRB(28, 8, 28, 16),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
              SizedBox(width: 12),
              Text(
                'Connexion au serveur, récupération des commandes…',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: DirectoColors.secondary,
                ),
              ),
            ],
          ),
        ),
        for (var i = 0; i < 5; i++)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 28, vertical: 7),
            height: 64,
            decoration: BoxDecoration(
              color: DirectoColors.panel,
              borderRadius: BorderRadius.circular(16),
            ),
          ),
      ],
    );
  }
}

/// Live connection failed before any order arrived: French error
/// + retry, never a silent blank screen.
class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.cloud_off_outlined,
                size: 52, color: DirectoColors.red),
            const SizedBox(height: 16),
            const Text(
              'Impossible de joindre le serveur',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: DirectoColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '$message\nVérifiez l\'URL et le jeton dans Paramètres, '
              'puis réessayez.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                height: 1.45,
                color: DirectoColors.secondary,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 56,
              child: FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Réessayer'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
