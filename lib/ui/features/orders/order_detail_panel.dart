import 'package:directo/core/di/app_providers.dart';
import 'package:directo/core/di/di_container.dart';
import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:directo/domain/models/order.dart';
import 'package:directo/ui/core/widgets/order_status.dart';
import 'package:directo/ui/core/widgets/status_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Order detail with the actions that make sense for its current status.
/// Shown as a side panel on tablets and inside a bottom sheet on phones.
class OrderDetailPanel extends ConsumerStatefulWidget {
  const OrderDetailPanel({super.key, required this.order, required this.onClose, this.scrollController});
  final Order order;
  final VoidCallback onClose;
  final ScrollController? scrollController;

  @override
  ConsumerState<OrderDetailPanel> createState() => _OrderDetailPanelState();
}

class _OrderDetailPanelState extends ConsumerState<OrderDetailPanel> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String successMessage) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) showMessage(context, successMessage);
    } catch (e) {
      if (mounted) showMessage(context, e.toString().isNotEmpty ? e.toString() : AppStrings.of(context).actionFailed, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _accept(AppStrings s) => _run(
        () => ref.read(orderRepositoryProvider).acceptOrder(widget.order.id, prepTimeMinutes: widget.order.prepTimeMinutes),
        s.orderAccepted,
      );

  Future<void> _markReady(AppStrings s) => _run(
        () => ref.read(orderRepositoryProvider).markReady(widget.order.id),
        s.orderReady,
      );

  Future<void> _reject(AppStrings s) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(s.rejectReason),
        children: [
          for (final r in [s.reasonOutOfStock, s.reasonTooBusy, s.reasonClosing, s.reasonOther])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, r),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Text(r, style: const TextStyle(fontSize: AppTokens.textBody)),
            ),
        ],
      ),
    );
    if (reason == null) return;
    await _run(() => ref.read(orderRepositoryProvider).rejectOrder(widget.order.id, reason), s.orderRejected);
  }

  Future<void> _print(AppStrings s) async {
    final printers = ref.read(printersProvider).value ?? const [];
    if (printers.isEmpty) {
      showMessage(context, s.noPrinter, error: true);
      return;
    }
    final printer = printers.firstWhere((p) => p.assignedBrandId == widget.order.brandId, orElse: () => printers.first);
    await _run(() => ref.read(printerRepositoryProvider).printTicket(widget.order, printer), s.ticketPrinted);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final order = widget.order;

    return Container(
      color: AppTokens.surfaceElevated,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.shortNumber,
                        style: const TextStyle(fontSize: AppTokens.textH1, fontWeight: FontWeight.w800, color: AppTokens.onSurface),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${order.brandName} · ${order.channelName} · ${order.ageMinutes} ${s.min}',
                        style: const TextStyle(fontSize: AppTokens.textBodySmall, color: AppTokens.onSurfaceMid, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                StatusPill(label: order.status.label(s), color: order.status.color, icon: order.status.icon, compact: true),
                IconButton(icon: const Icon(Icons.close), tooltip: s.close, onPressed: widget.onClose),
              ],
            ),
          ),
          const Divider(),
          // Items, totals, delivery info
          Expanded(
            child: ListView(
              controller: widget.scrollController,
              padding: const EdgeInsets.all(24),
              children: [
                ...order.items.map((item) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppTokens.surfaceBright,
                              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                            ),
                            child: Text(
                              '${item.qty}×',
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
                                    style: const TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaption),
                                  ),
                                if (item.notes != null)
                                  Text(
                                    item.notes!,
                                    style: const TextStyle(color: AppTokens.brandOrange, fontSize: AppTokens.textCaption, fontStyle: FontStyle.italic, fontWeight: FontWeight.w600),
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
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Text(s.total, style: const TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBody, fontWeight: FontWeight.w700)),
                      const Spacer(),
                      Text('${order.total.toStringAsFixed(2)} €', style: const TextStyle(color: AppTokens.onSurface, fontWeight: FontWeight.w800, fontSize: AppTokens.textH2)),
                    ],
                  ),
                ),
                Row(
                  children: [
                    Icon(order.type == OrderType.livraison ? Icons.delivery_dining : Icons.shopping_bag_outlined, size: 18, color: AppTokens.onSurfaceMid),
                    const SizedBox(width: 6),
                    Text(
                      order.type == OrderType.livraison ? s.delivery : s.pickup,
                      style: const TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 12),
                    Text(order.customerName, style: const TextStyle(color: AppTokens.onSurfaceHigh, fontSize: AppTokens.textBodySmall, fontWeight: FontWeight.w700)),
                  ],
                ),
                if (order.courier != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.motorcycle, size: 18, color: AppTokens.onSurfaceMid),
                      const SizedBox(width: 6),
                      Text(
                        '${s.courier} · ${order.courier!.etaMinutes ?? 0} ${s.min}',
                        style: const TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ],
                if (order.notes != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTokens.warningSurface,
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.sticky_note_2_outlined, size: 18, color: AppTokens.brandOrange),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            order.notes!,
                            style: const TextStyle(color: AppTokens.onSurfaceHigh, fontSize: AppTokens.textBodySmall),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (order.rejectedReason != null) ...[
                  const SizedBox(height: 16),
                  Text('${s.rejectReason} : ${order.rejectedReason}', style: const TextStyle(color: AppTokens.brandRed, fontSize: AppTokens.textBodySmall, fontWeight: FontWeight.w600)),
                ],
              ],
            ),
          ),
          // Actions for the current status
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: _busy ? const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())) : _actions(s, order),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actions(AppStrings s, Order order) {
    final reprint = OutlinedButton.icon(icon: const Icon(Icons.print), label: Text(s.reprint), onPressed: () => _print(s));
    switch (order.status) {
      case OrderStatus.nouvelle:
        return Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.close),
                label: Text(s.reject),
                style: OutlinedButton.styleFrom(foregroundColor: AppTokens.brandRed, side: const BorderSide(color: AppTokens.brandRed, width: 1.5)),
                onPressed: () => _reject(s),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(icon: const Icon(Icons.check), label: Text(s.accept), onPressed: () => _accept(s)),
            ),
          ],
        );
      case OrderStatus.preparation:
        return Row(
          children: [
            Expanded(child: reprint),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                icon: const Icon(Icons.check_circle),
                label: Text(s.markReady),
                style: ElevatedButton.styleFrom(backgroundColor: AppTokens.statusReady),
                onPressed: () => _markReady(s),
              ),
            ),
          ],
        );
      case OrderStatus.prete:
      case OrderStatus.terminee:
        return reprint;
      case OrderStatus.rejetee:
        return const SizedBox.shrink();
    }
  }
}
