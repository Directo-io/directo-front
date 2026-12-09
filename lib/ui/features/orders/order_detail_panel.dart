import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:directo/domain/models/order.dart';
import 'package:flutter/material.dart';

class OrderDetailPanel extends StatelessWidget {
  const OrderDetailPanel({super.key, required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Container(
      width: double.infinity,
      color: AppTokens.surfaceElevated,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '#${order.id.substring(order.id.length - 4)}',
                style: const TextStyle(fontSize: AppTokens.textH1, fontWeight: FontWeight.w800, color: AppTokens.onSurface),
              ),
              const SizedBox(width: 12),
              Text(
                order.brandName,
                style: TextStyle(fontSize: AppTokens.textBody, color: AppTokens.onSurfaceMid, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              IconButton(icon: const Icon(Icons.close), onPressed: () {}),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...order.items.map((item) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppTokens.surfaceBright,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${item.qty}x',
                                style: const TextStyle(color: AppTokens.onSurface, fontWeight: FontWeight.w800, fontSize: AppTokens.textBodySmall),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.name,
                                    style: const TextStyle(color: AppTokens.onSurfaceHigh, fontWeight: FontWeight.w700, fontSize: AppTokens.textBody),
                                  ),
                                  if (item.modifiers.isNotEmpty)
                                    Text(
                                      item.modifiers.map((m) => '${m.name} (+${m.price.toStringAsFixed(2)} €)').join(', '),
                                      style: TextStyle(color: AppTokens.onSurfaceLow, fontSize: AppTokens.textCaption),
                                    ),
                                  if (item.notes != null)
                                    Text(
                                      item.notes!,
                                      style: TextStyle(color: AppTokens.brandAmber, fontSize: AppTokens.textCaption, fontStyle: FontStyle.italic),
                                    ),
                                ],
                              ),
                            ),
                            Text(
                              '${item.total.toStringAsFixed(2)} €',
                              style: const TextStyle(color: AppTokens.onSurface, fontWeight: FontWeight.w700, fontSize: AppTokens.textBody),
                            ),
                          ],
                        ),
                      )),
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(s.customerNote, style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall, fontWeight: FontWeight.w700)),
                      Text('${order.total.toStringAsFixed(2)} €', style: const TextStyle(color: AppTokens.onSurface, fontWeight: FontWeight.w800, fontSize: AppTokens.textH3)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    order.type == OrderType.livraison ? s.delivery : s.pickup,
                    style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaption, fontWeight: FontWeight.w600),
                  ),
                  if (order.courier != null) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.motorcycle, size: 16, color: AppTokens.onSurfaceMid),
                        const SizedBox(width: 6),
                        Text(
                          '${s.courier} · ${order.courier!.etaMinutes ?? 0} ${s.min}',
                          style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaption, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ],
                  if (order.notes != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTokens.surfaceBright,
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.note, size: 16, color: AppTokens.brandAmber),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              order.notes!,
                              style: TextStyle(color: AppTokens.onSurfaceHigh, fontSize: AppTokens.textBodySmall, fontStyle: FontStyle.italic),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.check),
                  label: Text(s.markReady),
                  style: ElevatedButton.styleFrom(backgroundColor: AppTokens.statusReady),
                  onPressed: () {},
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.print),
                  label: Text(s.reprint),
                  onPressed: () {},
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.cancel),
                  label: Text(s.reject),
                  style: OutlinedButton.styleFrom(foregroundColor: AppTokens.brandRed, side: const BorderSide(color: AppTokens.brandRed, width: 1.5)),
                  onPressed: () {},
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
