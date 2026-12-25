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
}
