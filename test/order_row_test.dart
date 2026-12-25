import 'package:directo/domain/order.dart';
import 'package:directo/ui/widgets/order_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final order = KitchenOrder(
    id: 'demo-1',
    displayNumber: '#1046',
    provider: Provider.deliveroo,
    status: OrderStatus.preparation,
    customerName: 'Jade V.',
    items: const [
      OrderItem(
          name: 'Burger double cheese', quantity: 1, unitPriceCents: 1250),
      OrderItem(name: 'Tacos M poulet', quantity: 2, unitPriceCents: 990),
    ],
    totalCents: 3230,
    receivedAt: DateTime.now().subtract(const Duration(minutes: 8)),
    promisedAt: DateTime.now().add(const Duration(minutes: 5)),
    brandName: 'Tacos & Co — Lyon 7e',
    courierName: 'Amine',
    courierEtaMinutes: 4,
  );

  for (final width in <double>[640, 800, 1280]) {
    testWidgets('order row has no overflow at ${width}px', (tester) async {
      tester.view.physicalSize = Size(width, 400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OrderRow(order: order, onTap: () {}),
          ),
        ),
      );
      expect(find.text('#1046'), findsOneWidget);
      expect(find.text('Jade V.'), findsOneWidget);
      // Brand chip stays on the row as before; provider shown
      // as a logo disc with an accessible label, not a text pill.
      expect(find.text('Tacos & Co'), findsOneWidget);
      expect(find.bySemanticsLabel('Deliveroo'), findsOneWidget);
      expect(find.text('Deliveroo'), findsNothing);
      if (width >= 900) {
        expect(find.text('Amine'), findsOneWidget);
        expect(find.text('arrivée ~4 min'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }
}
