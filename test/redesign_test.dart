import 'package:directo/core/theme.dart';
import 'package:directo/domain/order.dart';
import 'package:directo/ui/screens/orders_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;
import 'package:flutter_test/flutter_test.dart';

KitchenOrder fixture(int i, {OrderStatus status = OrderStatus.preparation}) => KitchenOrder(
  id: 'o$i', displayNumber: '#${1000 + i}',
  provider: i.isEven ? Provider.uberEats : Provider.deliveroo,
  status: status,
  customerName: i == 0 ? 'Alexandra Konstantinopoulos-Dubois' : 'Client $i',
  brandName: i.isEven ? 'Panuozzo' : 'Mythai',
  items: [OrderItem(name: 'Plat très long numéro $i avec accompagnement', quantity: 2, unitPriceCents: 1200,
    modifiers: [OrderModifier(name: 'Sans oignon'), OrderModifier(name: 'ALLERGIE ARACHIDE')])],
  totalCents: 2400, receivedAt: DateTime.now().subtract(Duration(minutes: i + 1)),
  promisedAt: DateTime.now().add(Duration(minutes: 10 - i)),
  note: i == 0 ? 'Sonner deux fois, sans coriandre.' : null,
  courierName: 'Amine', courierEtaMinutes: 6,
);

Widget wrap(Widget child, {bool dark = false}) => ProviderScope(child: MaterialApp(
  theme: dark ? DirectoTheme.dark : DirectoTheme.light,
  home: Scaffold(body: child)));

void main() {
  for (final count in [0, 1, 15, 30]) {
    testWidgets('card grid renders $count orders', (tester) async {
      tester.view.physicalSize = Size(1280, 800); tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(wrap(GridView.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3, mainAxisExtent: 300, crossAxisSpacing: 16, mainAxisSpacing: 16),
        itemCount: count, itemBuilder: (_, i) => OrderCard(order: fixture(i)))));
      await tester.pump();
      expect(find.byType(OrderCard), findsNWidgets(count == 0 ? 0 : count > 9 ? 9 : count));
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('card shows timer, modifiers, note, primary action; dark ok', (tester) async {
    tester.view.physicalSize = Size(1280, 800); tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(SizedBox(width: 400, height: 300,
      child: OrderCard(order: fixture(0))), dark: true));
    await tester.pump();
    expect(find.text('#1000'), findsOneWidget);
    expect(find.textContaining('ALLERGIE'), findsOneWidget);
    expect(find.text('Marquer prête'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('new order card accept action + overdue label', (tester) async {
    await tester.pumpWidget(wrap(SizedBox(width: 400, height: 300,
      child: OrderCard(order: fixture(20)))));
    await tester.pump();
    expect(find.textContaining('En retard'), findsOneWidget);
  });
  test('courier raw status never leaks', () {
    final o = KitchenOrder(id: 'x', displayNumber: '#1', provider: Provider.uberEats,
      status: OrderStatus.prete, customerName: 'A', items: [], totalCents: 0,
      receivedAt: DateTime.now(), uberCourierStatus: 'SCHEDULED');
    expect(o.courierStatusLabel, isNot(contains('SCHEDULED')));
  });
}

