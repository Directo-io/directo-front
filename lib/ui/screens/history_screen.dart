import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../domain/order.dart';
import '../format.dart';
import '../widgets/provider_badge.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(ordersProvider);
    final done = state.orders
        .where((order) => OrderFilter.terminees.matches(order))
        .toList()
      ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
    final revenueCents = done
        .where((order) => order.status == OrderStatus.terminee)
        .fold<int>(0, (sum, order) => sum + order.totalCents);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(26, 22, 26, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Historique du service',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: DirectoColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${done.length} '
                'commande${done.length > 1 ? 's' : ''} '
                'traitée${done.length > 1 ? 's' : ''} · '
                "${formatCents(revenueCents)} de chiffre d'affaires ce soir",
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: DirectoColors.secondary,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: done.isEmpty
              ? const Center(
                  child: Text(
                    'Aucune commande terminée pour le moment.',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: DirectoColors.faint,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(26, 14, 26, 24),
                  itemCount: done.length,
                  itemBuilder: (context, i) => _HistoryRow(order: done[i]),
                ),
        ),
      ],
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.order});

  final KitchenOrder order;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: DirectoColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: DirectoColors.border),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: DirectoColors.shadow,
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          ProviderBadge(provider: order.provider),
          const SizedBox(width: 14),
          Text(
            order.displayNumber,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: DirectoColors.ink,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              order.customerName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Color(0xFF4B4D55),
              ),
            ),
          ),
          Text(
            '${order.itemCount} article${order.itemCount > 1 ? 's' : ''}',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: DirectoColors.secondary,
            ),
          ),
          const SizedBox(width: 18),
          Text(
            formatTime(order.receivedAt),
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: DirectoColors.secondary,
            ),
          ),
          const SizedBox(width: 18),
          StatusPill(status: order.status),
          const SizedBox(width: 18),
          SizedBox(
            width: 92,
            child: Text(
              formatCents(order.totalCents),
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: DirectoColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
