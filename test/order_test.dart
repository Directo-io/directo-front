import 'package:directo/domain/order.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('orderStatusFromApi', () {
    test('maps DirectoBack canonical statuses', () {
      expect(orderStatusFromApi('received'), OrderStatus.nouvelle);
      expect(orderStatusFromApi('confirmed'), OrderStatus.nouvelle);
      expect(orderStatusFromApi('accepted'), OrderStatus.preparation);
      expect(orderStatusFromApi('preparing'), OrderStatus.preparation);
      expect(orderStatusFromApi('ready'), OrderStatus.prete);
      expect(orderStatusFromApi('picked_up'), OrderStatus.terminee);
      expect(orderStatusFromApi('delivered'), OrderStatus.terminee);
    });
  });

  group('providerFromApi', () {
    test('detects deliveroo, defaults to uber', () {
      expect(providerFromApi('deliveroo'), Provider.deliveroo);
      expect(providerFromApi('uber'), Provider.uberEats);
      expect(providerFromApi('uber_eats'), Provider.uberEats);
    });
  });

  group('OrderFilter tabs', () {
    KitchenOrder orderWith(OrderStatus status) => KitchenOrder(
          id: 'x',
          displayNumber: '#1',
          provider: Provider.uberEats,
          status: status,
          customerName: 'Client',
          items: const [],
          totalCents: 0,
          receivedAt: DateTime(2026, 12, 25),
        );

    test('en cours = everything not done', () {
      expect(
          OrderFilter.enCours.matches(orderWith(OrderStatus.nouvelle)), isTrue);
      expect(OrderFilter.enCours.matches(orderWith(OrderStatus.preparation)),
          isTrue);
      expect(OrderFilter.enCours.matches(orderWith(OrderStatus.prete)), isTrue);
      expect(OrderFilter.enCours.matches(orderWith(OrderStatus.terminee)),
          isFalse);
      expect(
          OrderFilter.enCours.matches(orderWith(OrderStatus.refusee)), isFalse);
    });

    test('terminées and annulées are separate', () {
      expect(OrderFilter.terminees.matches(orderWith(OrderStatus.terminee)),
          isTrue);
      expect(OrderFilter.terminees.matches(orderWith(OrderStatus.refusee)),
          isFalse);
      expect(
          OrderFilter.annulees.matches(orderWith(OrderStatus.refusee)), isTrue);
      expect(OrderFilter.annulees.matches(orderWith(OrderStatus.terminee)),
          isFalse);
    });
  });
  test('courierLate after 10 min ready', () {
    final late = KitchenOrder(
      id: 'x',
      displayNumber: '#1',
      provider: Provider.uberEats,
      status: OrderStatus.prete,
      customerName: 'Client',
      items: const [],
      totalCents: 0,
      receivedAt: DateTime.now().subtract(const Duration(minutes: 30)),
      readyAt: DateTime.now().subtract(const Duration(minutes: 12)),
    );
    expect(late.courierLate, isTrue);
    expect(late.readyWaitMinutes, greaterThanOrEqualTo(12));
  });
}
