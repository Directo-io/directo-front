import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../domain/order.dart';
import '../format.dart';
import 'provider_badge.dart';

/// Age / urgency label for an order, e.g. "• 13 min".
/// Returns (label, color).
(String, Color) ageLabelFor(KitchenOrder order) {
  switch (order.status) {
    case OrderStatus.nouvelle:
      final waited = order.elapsed.inMinutes;
      if (waited >= 5) return ('• $waited min', DirectoColors.red);
      if (waited >= 3) return ('• $waited min', const Color(0xFFB45309));
      if (waited <= 0) return ("• à l'instant", DirectoColors.secondary);
      return ('• $waited min', DirectoColors.secondary);
    case OrderStatus.preparation:
      final promised = order.promisedAt;
      if (promised == null)
        return ('• en préparation', DirectoColors.secondary);
      final diff = promised.difference(DateTime.now()).inMinutes;
      if (diff < 0) return ('• retard ${-diff} min', DirectoColors.red);
      return ('• prête dans $diff min', DirectoColors.secondary);
    case OrderStatus.prete:
      if (order.courierLate) {
        return (
          '• livreur en retard ${order.readyWaitMinutes} min',
          DirectoColors.red,
        );
      }
      final eta = order.courierEtaMinutes;
      return (
        eta == null ? '• livreur attendu' : '• livreur ~$eta min',
        DirectoColors.statusPreteText,
      );
    case OrderStatus.terminee:
    case OrderStatus.refusee:
      return ('', DirectoColors.secondary);
  }
}

/// One clean full-width row per order (RusHour pattern):
/// provider chip · #id + time · age · customer · items · total ·
/// status pill. No card, just a divider — whitespace does the work.
class OrderRow extends StatelessWidget {
  const OrderRow({
    super.key,
    required this.order,
    required this.onTap,
  });

  final KitchenOrder order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isNew = order.status == OrderStatus.nouvelle;
    final (age, ageColor) = ageLabelFor(order);
    final summary =
        order.items.map((item) => '${item.quantity}× ${item.name}').join(', ');

    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: DirectoColors.border),
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 760;
              return Row(
                children: <Widget>[
                  // New-order dot, keeps the row aligned either way.
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color:
                          isNew ? DirectoColors.terracotta : Colors.transparent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  ProviderBadge(provider: order.provider),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: narrow ? 66 : 92,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          order.displayNumber,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight:
                                isNew ? FontWeight.w800 : FontWeight.w700,
                            color: DirectoColors.ink,
                          ),
                        ),
                        Text(
                          order.isScheduled
                              ? 'Prog. ${formatTime(order.scheduledFor!)}'
                              : formatTime(order.receivedAt),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: DirectoColors.faint,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!narrow && age.isNotEmpty) ...<Widget>[
                    SizedBox(
                      width: 128,
                      child: Text(
                        age,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: ageColor,
                        ),
                      ),
                    ),
                  ],
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          order.customerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: DirectoColors.ink,
                          ),
                        ),
                        if (order.brandLabel.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 5),
                          BrandChip(
                            label: order.brandLabel,
                            brandId: order.brandId,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  if (!narrow)
                    Expanded(
                      flex: 3,
                      child: Text(
                        summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                          color: DirectoColors.secondary,
                          height: 1.3,
                        ),
                      ),
                    ),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: narrow ? 70 : 92,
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
                  SizedBox(width: narrow ? 10 : 18),
                  StatusPill(status: order.status),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
