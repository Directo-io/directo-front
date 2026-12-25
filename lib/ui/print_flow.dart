import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../data/printer_service.dart';
import '../data/providers.dart';
import '../domain/order.dart';

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Explicit print only — never auto-prints. Works in demo mode.
/// Dispatches to the selected Wi-Fi or Bluetooth printer; with no
/// printer selected it shows the receipt preview and points to
/// Réglages → Imprimante → Rechercher.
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
    if (!context.mounted) return;
    showSnack(context, 'Ticket ${order.displayNumber} imprimé');
  } on PrinterException catch (e) {
    if (!context.mounted) return;
    showSnack(context, e.message);
  } catch (_) {
    if (!context.mounted) return;
    showSnack(context, "Échec d'impression du ticket ${order.displayNumber}");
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
      title: const Text('Aperçu du ticket'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Aucune imprimante sélectionnée. Dans Réglages → '
                'Imprimante, touchez Rechercher pour trouver votre '
                'imprimante Wi-Fi ou Bluetooth.',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: DirectoColors.panel,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  receipt,
                  style: const TextStyle(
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
          child: const Text('Fermer'),
        ),
      ],
    ),
  );
}
