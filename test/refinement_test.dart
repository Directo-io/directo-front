import 'package:directo/core/theme.dart';
import 'package:directo/data/demo_generator.dart';
import 'package:directo/domain/order.dart';
import 'package:directo/ui/screens/orders_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;
import 'package:flutter_test/flutter_test.dart';

KitchenOrder o(String id, OrderStatus s, {int receivedMinAgo = 1, int? promisedInMin, int items = 1}) =>
    KitchenOrder(
      id: id, displayNumber: '#$id', provider: Provider.uberEats, status: s,
      customerName: 'Client', brandName: 'Panuozzo',
      items: [for (var i = 0; i < items; i++)
        OrderItem(name: 'Plat $i', quantity: 1, unitPriceCents: 1000)],
      totalCents: 1000 * items,
      receivedAt: DateTime.now().subtract(Duration(minutes: receivedMinAgo)),
      promisedAt: promisedInMin == null ? null
          : DateTime.now().add(Duration(minutes: promisedInMin)),
      note: 'Note importante à ne jamais tronquer',
    );

Widget wrap(Widget child) => ProviderScope(child: MaterialApp(
  theme: DirectoTheme.light, home: Scaffold(body: child)));

void main() {
  test('urgency: overdue and waiting nouvelles first, stable tie-break', () {
    final overdue = o('a', OrderStatus.preparation, promisedInMin: -3);
    final waiting = o('b', OrderStatus.nouvelle, receivedMinAgo: 7);
    final fresh = o('c', OrderStatus.nouvelle);
    final ready = o('d', OrderStatus.prete);
    final cooking = o('e', OrderStatus.preparation, promisedInMin: 12);
    final sorted = [cooking, ready, fresh, waiting, overdue]..sort(compareKitchenOrders);
    expect(sorted.map((e) => e.id).take(2).toSet(), {'a', 'b'});
    expect(sorted[2].id, 'c');
    expect(sorted.last.id, 'e');
    expect(compareKitchenOrders(o('x', OrderStatus.preparation), o('y', OrderStatus.preparation)) < 0, isTrue);
  });

  test('semantic colors: accept green, selected charcoal, brand orange', () {
    expect(DirectoColors.accept, DirectoColors.green);
    expect(DirectoColors.selected, Color(0xFF201F1D));
    expect(DirectoColors.orange, Color(0xFFF4511E));
    expect(DirectoTheme.light.chipTheme.selectedColor, DirectoColors.charcoal);
  });

  test('demo menu items carry images, isolated to demo seed', () {
    final items = DemoOrderGenerator().seedMenu();
    expect(items, isNotEmpty);
    expect(items.every((i) => (i.imageUrl ?? '').startsWith('https://')), isTrue);
  });

  testWidgets('large order: note pinned, expand reveals all items', (tester) async {
    tester.view.physicalSize = Size(1280, 800); tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(SizedBox(width: 400, height: 332,
      child: OrderCard(order: o('big', OrderStatus.preparation, items: 16, promisedInMin: 9)))));
    await tester.pump();
    expect(find.textContaining('Note importante'), findsOneWidget);
    expect(find.textContaining('Tout afficher'), findsOneWidget);
    await tester.tap(find.textContaining('Tout afficher'));
    await tester.pump();
    expect(find.textContaining('Réduire'), findsOneWidget);
    expect(find.textContaining('Note importante'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('compact card fits 302px, kitchen hides total', (tester) async {
    tester.view.physicalSize = Size(1280, 800); tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(SizedBox(width: 400, height: 302,
      child: OrderCard(order: o('k', OrderStatus.nouvelle), compact: true, kitchen: true))));
    await tester.pump();
    expect(find.textContaining('Accepter'), findsOneWidget);
    expect(find.textContaining('10,00'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final size in [Size(1024, 600), Size(1280, 800), Size(1920, 1080)]) {
    testWidgets('card grid no overflow at ${size.width}x${size.height}', (tester) async {
      tester.view.physicalSize = size; tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final cols = size.width >= 1600 ? 4 : size.width >= 1050 ? 3 : 2;
      await tester.pumpWidget(wrap(GridView.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols, mainAxisExtent: 302, crossAxisSpacing: 12, mainAxisSpacing: 12),
        itemCount: 30,
        itemBuilder: (_, i) => OrderCard(
          order: o('$i', i.isEven ? OrderStatus.nouvelle : OrderStatus.preparation,
            items: 3, promisedInMin: 8),
          compact: true))));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }
}
