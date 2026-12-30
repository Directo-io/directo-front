import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../data/device_session.dart';
import '../data/printer_service.dart';
import '../data/providers.dart';
import '../domain/order.dart';

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// In-flight guard: a double-tap must not send the same ticket
/// twice (module-level so every print button shares it).
final PrintGuard _printGuard = PrintGuard();

/// Explicit print only — never auto-prints. Works in demo mode.
/// Dispatches to the selected Wi-Fi or Bluetooth printer; with no
/// printer selected it shows the receipt preview and points to
/// Réglages → Imprimante → Rechercher.
///
/// Duplicate prevention (2.3.0): printed order ids + timestamps
/// are persisted per account; reprinting asks
/// "Déjà imprimé à HH:mm — Réimprimer?" first. Outcomes feed the
/// printer status pill/banner + device heartbeat.
Future<void> printOrderFlow(
  BuildContext context,
  WidgetRef ref,
  KitchenOrder order,
) async {
  final settings = ref.read(settingsProvider);
  const printer = PrinterService();

  if (!settings.hasPrinter) {
    await _showReceiptPreview(context, order, printer, settings);
    return;
  }
  if (!_printGuard.tryAcquire(order.id)) {
    showSnack(context, 'Impression déjà en cours pour ${order.displayNumber}');
    return;
  }
  try {
    final printedAt = ref.read(printedOrdersProvider.notifier).printedAt(order.id);
    if (printedAt != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Ticket déjà imprimé'),
          content: Text(alreadyPrintedMessage(printedAt)),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text('Réimprimer'),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
    }
    try {
      switch (settings.printerKind) {
        case PrinterKind.wifi:
          await printer.printOrder(
            order,
            host: settings.printerIp,
            port: settings.printerPort,
            restaurantName: settings.restaurantName,
            demoMode: settings.demoMode,
            storefrontUrl: settings.storefrontUrl,
          );
        case PrinterKind.bluetooth:
          await printer.printOrderBluetooth(
            order,
            address: settings.printerAddress,
            restaurantName: settings.restaurantName,
            demoMode: settings.demoMode,
            storefrontUrl: settings.storefrontUrl,
          );
        case PrinterKind.none:
          await _showReceiptPreview(context, order, printer, settings);
          return;
      }
    } catch (e) {
      ref.read(printerStatusProvider.notifier).recordPrintResult(false);
      ref.read(deviceSessionProvider.notifier).heartbeatNow();
      if (!context.mounted) return;
      showSnack(
        context,
        e is PrinterException
            ? e.message
            : "Échec d'impression du ticket ${order.displayNumber}",
      );
      return;
    }
    await ref.read(printedOrdersProvider.notifier).record(order.id);
    ref.read(printerStatusProvider.notifier).recordPrintResult(true);
    ref.read(deviceSessionProvider.notifier).heartbeatNow();
    if (!context.mounted) return;
    showSnack(context, 'Ticket ${order.displayNumber} imprimé');
  } finally {
    _printGuard.release(order.id);
  }
}

Future<void> _showReceiptPreview(
  BuildContext context,
  KitchenOrder order,
  PrinterService printer,
  AppSettings settings,
) {
  final receipt = printer.buildReceiptText(
    order,
    restaurantName: settings.restaurantName,
    demoMode: settings.demoMode,
    storefrontUrl: settings.storefrontUrl,
  );
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Aperçu du ticket'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Aucune imprimante sélectionnée. Dans Réglages → '
                'Imprimante, touchez Rechercher pour trouver votre '
                'imprimante Wi-Fi ou Bluetooth.',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: DirectoColors.panel,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  receipt,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Fermer'),
        ),
      ],
    ),
  );
}
