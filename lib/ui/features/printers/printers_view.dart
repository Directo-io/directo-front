import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:directo/data/mock/mock_data.dart';
import 'package:directo/domain/models/order.dart';
import 'package:directo/domain/models/printer.dart';
import 'package:directo/ui/core/widgets/empty_state.dart';
import 'package:directo/ui/core/widgets/status_pill.dart';
import 'package:flutter/material.dart';

class PrintersView extends StatefulWidget {
  const PrintersView({super.key});

  @override
  State<PrintersView> createState() => _PrintersViewState();
}

class _PrintersViewState extends State<PrintersView> {
  Printer? _selected;

  @override
  void initState() {
    super.initState();
    _selected = MockData.printers.first;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Column(
      children: [
        Container(
          color: AppTokens.surfaceDark,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
          child: Row(
            children: [
              Text(s.navPrinters, style: const TextStyle(fontSize: AppTokens.textH1, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
              const Spacer(),
              ElevatedButton.icon(onPressed: () {}, icon: const Icon(Icons.add), label: Text(s.assignPrinter)),
            ],
          ),
        ),
        Expanded(
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: MockData.printers.length,
                  itemBuilder: (context, i) {
                    final p = MockData.printers[i];
                    return GestureDetector(
                      onTap: () => setState(() => _selected = p),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: _selected?.id == p.id ? AppTokens.brandOrange.withValues(alpha: 0.10) : AppTokens.surfaceElevated,
                          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                          border: Border.all(color: _selected?.id == p.id ? AppTokens.brandOrange : AppTokens.onSurfaceDisabled, width: _selected?.id == p.id ? 2 : 1),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.print, size: 28, color: _printerColor(p.status)),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(p.name, style: const TextStyle(fontSize: AppTokens.textH3, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
                                  Text('${p.model} · ${p.location}', style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaption)),
                                ],
                              ),
                            ),
                            StatusPill(
                              label: _statusLabel(s, p.status),
                              color: _printerColor(p.status),
                              icon: _printerIcon(p.status),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                flex: 3,
                child: _selected == null
                    ? EmptyState(title: s.navPrinters, hint: s.selectOrderHint, icon: Icons.print_outlined)
                    : _buildDetail(s, _selected!),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDetail(AppStrings s, Printer printer) {
    final order = MockData.mockOrders.first;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          children: [
            Text(printer.name, style: const TextStyle(fontSize: AppTokens.textH1, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
            const Spacer(),
            OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.print), label: Text(s.testPrint)),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 16,
          runSpacing: 12,
          children: [
            _infoTile(s.station, printer.assignedStation == PrinterStation.kitchen ? s.kitchen : s.receipt),
            _infoTile(s.copies, '${printer.copies}'),
            _infoTile(s.status, _statusLabel(s, printer.status)),
            _infoTile('IP', printer.ipAddress ?? '—'),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Switch(value: true, onChanged: (_) {}),
            const SizedBox(width: 8),
            Text(s.autoPrintOnAccept, style: TextStyle(color: AppTokens.onSurfaceHigh, fontSize: AppTokens.textBodySmall, fontWeight: FontWeight.w600)),
          ],
        ),
        const SizedBox(height: 20),
        Text(s.ticketPreview, style: const TextStyle(fontSize: AppTokens.textH3, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
        const SizedBox(height: 12),
        _TicketPreview(order: order),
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

class Dot extends StatelessWidget {
  const Dot({super.key, required this.color, this.size = 10});
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}
