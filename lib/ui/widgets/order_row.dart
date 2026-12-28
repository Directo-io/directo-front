import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;
import '../../data/providers.dart';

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
      if (waited >= 3) return ('• $waited min', Color(0xFFB45309));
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
/// provider logo disc · #id + time · age · customer (+ brand
/// chip) · items · courier + ETA · total · status pill.
/// No card, just a divider — whitespace does the work.
class OrderRow extends ConsumerWidget {
  OrderRow({
    super.key,
    required this.order,
    required this.onTap,
    this.kitchen = false,
  });

  final KitchenOrder order;
  final VoidCallback onTap;
  final bool kitchen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isNew = order.status == OrderStatus.nouvelle;
    final (age, ageColor) = ageLabelFor(order);
    final summary =
        order.items.map((item) => '${item.quantity}× ${item.name}').join(', ');

    return Material(
      color: DirectoColors.card,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: DirectoColors.border),
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 900;
              return Row(
                children: <Widget>[
                  // New-order dot, keeps the row aligned either way.
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color:
                          isNew ? DirectoColors.blue : Colors.transparent,
                    ),
                  ),
                  SizedBox(width: 12),
                  ProviderBadge(provider: order.provider),
                  SizedBox(width: 12),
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
                          formatTime(order.receivedAt),
                          style: TextStyle(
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
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: DirectoColors.ink,
                          ),
                        ),
                        if (order.isScheduled) ...<Widget>[
                          SizedBox(height: 5),
                          Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: DirectoColors.warnBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Programmée ${formatTime(order.scheduledFor!)}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: DirectoColors.warnText,
                              ),
                            ),
                          ),
                        ] else if (order.brandLabel.isNotEmpty) ...<Widget>[
                          SizedBox(height: 3),
                          Text(
                            order.brandLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: DirectoColors.faint,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(width: 16),
                  if (!narrow)
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(summary, maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: kitchen ? 17 : 15.5,
                              fontWeight: FontWeight.w700,
                              color: DirectoColors.ink, height: 1.3)),
                          if (order.hasAllergy)
                            Text(order.allergyWarnings.join(' · '),
                              style: TextStyle(fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: DirectoColors.red)),
                          if (order.note?.trim().isNotEmpty ?? false)
                            Text(order.note!.trim(), maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: DirectoColors.warnText)),
                        ]),
                    ),
                  if (constraints.maxWidth >= 900) ...<Widget>[
                    SizedBox(width: 16),
                    SizedBox(
                      width: 138,
                      child: _CourierCell(order: order),
                    ),
                  ],
                  SizedBox(width: 16),
                  if (!kitchen) SizedBox(
                    width: narrow ? 70 : 92,
                    child: Text(
                      formatCents(order.totalCents),
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: DirectoColors.ink,
                      ),
                    ),
                  ),
                  SizedBox(width: narrow ? 10 : 18),
                  if (!order.status.isDone) ...[
                    SizedBox(height: 48, child: FilledButton(
                      onPressed: () {
                        final n = ref.read(ordersProvider.notifier);
                        switch (order.status) {
                          case OrderStatus.nouvelle:
                            n.accept(order.id, ref.read(settingsProvider).prepMinutes);
                          case OrderStatus.preparation:
                            n.markReady(order.id);
                          case OrderStatus.prete:
                            n.markHandoff(order.id);
                          default:
                            break;
                        }
                      },
                      style: FilledButton.styleFrom(
                        padding: EdgeInsets.symmetric(horizontal: 14),
                        backgroundColor: order.status == OrderStatus.nouvelle
                            ? DirectoColors.green : DirectoColors.charcoal,
                        foregroundColor: Colors.white),
                      child: Text(switch (order.status) {
                        OrderStatus.nouvelle => 'Accepter',
                        OrderStatus.preparation => 'Prête',
                        OrderStatus.prete => 'Remise',
                        _ => 'Voir'}))),
                    SizedBox(width: 12),
                  ],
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

/// Courier column (RusHour pattern): bike icon, rider name and
/// ETA minutes, coloured by urgency — green >10 min, amber
/// 5–10, red <5 or courier already late on a ready order.
/// Empty until the platform assigns a rider.
class _CourierCell extends StatelessWidget {
  _CourierCell({required this.order});

  final KitchenOrder order;

  @override
  Widget build(BuildContext context) {
    final name = order.courierName?.trim();
    if (name == null || name.isEmpty) {
      return Text(
        '—',
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: DirectoColors.faint,
        ),
      );
    }
    final eta = order.courierEtaMinutes;
    final color = order.courierLate || (eta != null && eta < 5)
        ? DirectoColors.red
        : eta != null && eta <= 10
            ? Color(0xFFB45309)
            : DirectoColors.statusPreteText;
    return Row(
      children: <Widget>[
        Icon(Icons.delivery_dining, size: 21, color: color),
        SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: DirectoColors.ink,
                ),
              ),
              Text(
                order.courierLate
                    ? 'en retard ${order.readyWaitMinutes} min'
                    : eta == null
                        ? 'en route'
                        : 'arrivée ~$eta min',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
