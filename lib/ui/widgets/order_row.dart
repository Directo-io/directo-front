import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../domain/order.dart';
import '../format.dart';
import 'provider_badge.dart';

/// ETA tag with the kitchen urgency rules. Rebuilt by the orders
/// screen's 30s timer so labels stay fresh.
class EtaTag extends StatelessWidget {
  const EtaTag({super.key, required this.order});

  final KitchenOrder order;

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg, icon) = _etaFor(order);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  (String, Color, Color, IconData) _etaFor(KitchenOrder o) {
    switch (o.status) {
      case OrderStatus.terminee:
        return (
          'Terminée',
          DirectoColors.etaGrayBg,
          DirectoColors.etaGrayText,
          Icons.check,
        );
      case OrderStatus.refusee:
        return (
          'Refusée',
          DirectoColors.etaGrayBg,
          DirectoColors.etaGrayText,
          Icons.close,
        );
      case OrderStatus.prete:
        final eta = o.courierEtaMinutes;
        return (
          eta == null ? 'En attente du livreur' : 'Livreur dans ~$eta min',
          DirectoColors.etaGreenBg,
          DirectoColors.etaGreenText,
          Icons.delivery_dining,
        );
      case OrderStatus.nouvelle:
        final waited = o.elapsed.inMinutes;
        if (waited >= 5) {
          return (
            'En attente depuis $waited min',
            DirectoColors.etaRedBg,
            DirectoColors.etaRedText,
            Icons.schedule,
          );
        }
        if (waited >= 3) {
          return (
            'En attente depuis $waited min',
            DirectoColors.etaAmberBg,
            DirectoColors.etaAmberText,
            Icons.schedule,
          );
        }
        return (
          "À l'instant",
          DirectoColors.etaGrayBg,
          DirectoColors.etaGrayText,
          Icons.schedule,
        );
      case OrderStatus.preparation:
        final promised = o.promisedAt;
        if (promised == null) {
          return (
            'En préparation',
            DirectoColors.etaAmberBg,
            DirectoColors.etaAmberText,
            Icons.restaurant,
          );
        }
        final diff = promised.difference(DateTime.now()).inMinutes;
        if (diff < 0) {
          return (
            'En retard de ${-diff} min',
            DirectoColors.etaRedBg,
            DirectoColors.etaRedText,
            Icons.warning_amber,
          );
        }
        if (diff <= 3) {
          return (
            'Prête dans $diff min',
            DirectoColors.etaAmberBg,
            DirectoColors.etaAmberText,
            Icons.schedule,
          );
        }
        return (
          'Prête dans $diff min',
          DirectoColors.etaGreenBg,
          DirectoColors.etaGreenText,
          Icons.schedule,
        );
    }
  }
}

class OrderRow extends StatelessWidget {
  const OrderRow({
    super.key,
    required this.order,
    required this.selected,
    required this.onTap,
  });

  final KitchenOrder order;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isNew = order.status == OrderStatus.nouvelle;
    final borderColor = selected
        ? DirectoColors.terracotta
        : isNew
            ? DirectoColors.terracottaSoftBorder
            : Colors.transparent;
    final summary = order.items
        .map((item) => '${item.quantity}× ${item.name}')
        .join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: DirectoColors.card,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderColor, width: 2.5),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: selected
                      ? const Color(0x2ED94F30)
                      : DirectoColors.shadow,
                  blurRadius: selected ? 20 : 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: <Widget>[
                  if (isNew)
                    const Positioned(
                      left: 0,
                      top: 16,
                      bottom: 16,
                      child: SizedBox(
                        width: 5,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: DirectoColors.terracotta,
                            borderRadius: BorderRadius.only(
                              topRight: Radius.circular(3),
                              bottomRight: Radius.circular(3),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            ProviderBadge(provider: order.provider),
                            const SizedBox(width: 10),
                            Text(
                              order.displayNumber,
                              style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: DirectoColors.ink,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              formatCents(order.totalCents),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: DirectoColors.ink,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Text(
                          '${order.customerName} · $summary',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF4B4D55),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            EtaTag(order: order),
                            const Spacer(),
                            StatusPill(status: order.status),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
