import 'package:directo/core/di/app_providers.dart';
import 'package:directo/core/di/di_container.dart';
import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:directo/domain/models/order.dart';
import 'package:directo/domain/models/printer.dart';
import 'package:directo/ui/core/widgets/empty_state.dart';
import 'package:directo/ui/core/widgets/order_status.dart';
import 'package:directo/ui/core/widgets/status_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Width above which the printer detail sits beside the list.
const _splitBreakpoint = 840.0;

class PrintersView extends ConsumerStatefulWidget {
  const PrintersView({super.key});

  @override
  ConsumerState<PrintersView> createState() => _PrintersViewState();
}

class _PrintersViewState extends ConsumerState<PrintersView> {
  String? _selectedId;
  // No repository setting yet: kept on screen only
  bool _autoPrint = true;

  Future<void> _testPrint(AppStrings s, Printer printer) async {
    try {
      await ref.read(printerRepositoryProvider).testPrint(printer);
      if (mounted) showMessage(context, s.ticketPrinted);
    } catch (e) {
      if (mounted) showMessage(context, e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final printers = ref.watch(printersProvider).value;
    if (printers == null) return const LoadingState();
    final selected = printers.where((p) => p.id == _selectedId).firstOrNull ?? printers.firstOrNull;

    return LayoutBuilder(builder: (context, constraints) {
      final split = constraints.maxWidth >= _splitBreakpoint;
      final list = ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final p in printers)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _printerCard(s, p, selected: split && p.id == selected?.id, onTap: () {
                if (split) {
                  setState(() => _selectedId = p.id);
                } else {
                  _openDetail(s, p);
                }
              }),
            ),
        ],
      );

      return Column(
        children: [
          Container(
            color: AppTokens.surfaceDark,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Expanded(child: Text(s.navPrinters, style: const TextStyle(fontSize: AppTokens.textH1, fontWeight: FontWeight.w800, color: AppTokens.onSurface))),
                split
                    ? ElevatedButton.icon(onPressed: () => showComingSoon(context), icon: const Icon(Icons.add), label: Text(s.assignPrinter))
                    : IconButton.filled(onPressed: () => showComingSoon(context), tooltip: s.assignPrinter, icon: const Icon(Icons.add)),
              ],
            ),
          ),
          Expanded(
            child: printers.isEmpty
                ? EmptyState(title: s.noPrinter, hint: s.assignPrinter, icon: Icons.print_outlined)
                : !split
                    ? list
                    : Row(
                        children: [
                          Expanded(flex: 2, child: list),
                          const VerticalDivider(width: 1),
                          Expanded(flex: 3, child: selected == null ? const SizedBox.shrink() : _buildDetail(s, selected)),
                        ],
                      ),
          ),
        ],
      );
    });
  }

  void _openDetail(AppStrings s, Printer printer) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppTokens.bgDark,
      builder: (_) => FractionallySizedBox(heightFactor: 0.9, child: _buildDetail(s, printer)),
    );
  }

  Widget _printerCard(AppStrings s, Printer p, {required bool selected, required VoidCallback onTap}) {
    return Material(
      color: selected ? AppTokens.brandOrange.withValues(alpha: 0.08) : AppTokens.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        side: BorderSide(color: selected ? AppTokens.brandOrange : AppTokens.onSurfaceDisabled, width: selected ? 2 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.print, size: 28, color: _printerColor(p.status)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name, style: const TextStyle(fontSize: AppTokens.textBody, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
                    const SizedBox(height: 2),
                    Text('${p.model} · ${p.location}', style: const TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaption)),
                    const SizedBox(height: 8),
                    StatusPill(label: _statusLabel(s, p.status), color: _printerColor(p.status), icon: _printerIcon(p.status), dense: true),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppTokens.onSurfaceLow),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetail(AppStrings s, Printer printer) {
    final order = ref.watch(ordersProvider).value?.firstOrNull;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(printer.name, style: const TextStyle(fontSize: AppTokens.textH1, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
        const SizedBox(height: 12),
        OutlinedButton.icon(onPressed: () => _testPrint(s, printer), icon: const Icon(Icons.print), label: Text(s.testPrint)),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _infoTile(s.station, printer.assignedStation == PrinterStation.kitchen ? s.kitchen : s.receipt),
            _infoTile(s.copies, '${printer.copies}'),
            _infoTile(s.status, _statusLabel(s, printer.status)),
            _infoTile('IP', printer.ipAddress ?? '—'),
          ],
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _autoPrint,
          onChanged: (v) => setState(() => _autoPrint = v),
          title: Text(s.autoPrintOnAccept, style: const TextStyle(color: AppTokens.onSurfaceHigh, fontWeight: FontWeight.w600)),
        ),
        const SizedBox(height: 12),
        Text(s.ticketPreview, style: const TextStyle(fontSize: AppTokens.textH3, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
        const SizedBox(height: 12),
        if (order != null) _TicketPreview(order: order),
      ],
    );
  }

  Widget _infoTile(String label, String value) {
    return Container(
      width: 130,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppTokens.surfaceElevated, borderRadius: BorderRadius.circular(AppTokens.radiusMd)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: AppTokens.onSurfaceLow, fontSize: AppTokens.textCaptionSmall, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(color: AppTokens.onSurfaceHigh, fontSize: AppTokens.textBodySmall, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Color _printerColor(PrinterStatus status) {
    switch (status) {
      case PrinterStatus.online:
        return AppTokens.statusReady;
      case PrinterStatus.paperOut:
        return AppTokens.brandAmber;
      case PrinterStatus.offline:
        return AppTokens.statusRejected;
    }
  }

  IconData _printerIcon(PrinterStatus status) {
    switch (status) {
      case PrinterStatus.online:
        return Icons.check_circle;
      case PrinterStatus.paperOut:
        return Icons.inventory;
      case PrinterStatus.offline:
        return Icons.wifi_off;
    }
  }

  String _statusLabel(AppStrings s, PrinterStatus status) {
    switch (status) {
      case PrinterStatus.online:
        return s.online;
      case PrinterStatus.paperOut:
        return s.paperOut;
      case PrinterStatus.offline:
        return s.printerOffline;
    }
  }
}

/// An on-screen render of the ESC/POS ticket layout.
class _TicketPreview extends StatelessWidget {
  const _TicketPreview({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 320,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Column(
                children: [
                  const Text('PANUOZZO GROUP', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: 1)),
                  const Text('CUISINE', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w700, fontSize: 12)),
                ],
              ),
            ),
            const Divider(color: Colors.black),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Commande #${order.id.substring(order.id.length - 4)}', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w800, fontSize: 13)),
                Text(order.brandName, style: const TextStyle(color: Colors.black, fontSize: 11)),
              ],
            ),
            const SizedBox(height: 2),
            Text('${order.channelName} · ${order.type == OrderType.livraison ? "LIVRAISON" : "EMPORTER"}', style: const TextStyle(color: Colors.black, fontSize: 11)),
            const Divider(color: Colors.black),
            ...order.items.map((it) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(child: Text('${it.qty}x ${it.name}', style: const TextStyle(color: Colors.black, fontSize: 12, fontWeight: FontWeight.w600))),
                      Text('${it.total.toStringAsFixed(2)}', style: const TextStyle(color: Colors.black, fontSize: 12, fontFamily: 'monospace')),
                    ],
                  ),
                )),
            const Divider(color: Colors.black),
            if (order.notes != null) ...[
              const Text('** NOTE **', style: TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.w800)),
              Text(order.notes!, style: const TextStyle(color: Colors.black, fontSize: 11)),
              const Divider(color: Colors.black),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('TOTAL', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: 14)),
                Text('${order.total.toStringAsFixed(2)} EUR', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: 14, fontFamily: 'monospace')),
              ],
            ),
            const SizedBox(height: 8),
            Center(child: Text(_barcode(order.id.substring(order.id.length - 4)), style: const TextStyle(color: Colors.black, fontFamily: 'monospace', fontSize: 10, letterSpacing: -1))),
            const Center(child: Text('Merci !', style: TextStyle(color: Colors.black, fontSize: 11))),
          ],
        ),
      ),
    );
  }

  String _barcode(String seed) {
    return '‖‖| |‖ |‖‖|‖ |‖ |‖‖ ${seed.padLeft(4, "0")}';
  }
}
