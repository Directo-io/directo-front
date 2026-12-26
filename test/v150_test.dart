import 'package:directo/data/api_client.dart';
import 'package:directo/data/providers.dart';
import 'package:directo/domain/order.dart';
import 'package:flutter_test/flutter_test.dart';

KitchenOrder o(String id,
        {DateTime? sched,
        DateTime? recv,
        OrderStatus st = OrderStatus.nouvelle}) =>
    KitchenOrder(
        id: id,
        displayNumber: '#1',
        provider: Provider.deliveroo,
        status: st,
        customerName: 'J',
        items: const [],
        totalCents: 100,
        receivedAt: recv ?? DateTime.now(),
        scheduledFor: sched);
void main() {
  test('scheduled aliases parse', () {
    for (final k in [
      'scheduledFor',
      'scheduledAt',
      'pickupAt',
      'scheduledPickupAt'
    ]) {
      final x =
          DirectoApiClient.parseOrder({'id': '1', k: '2026-12-26T19:30:00'});
      expect(x.scheduledFor?.hour, 19, reason: k);
    }
    final f = DirectoApiClient.parseOrder({
      'id': '1',
      'isScheduled': true,
      'promisedAt': {'_seconds': 1798247907}
    });
    expect(f.isScheduled, true);
  });
  test('quiet until 15min, stale hidden, immediate first', () {
    final now = DateTime.now();
    final imm = o('imm'),
        sched = o('sch', sched: now.add(const Duration(hours: 2))),
        stale = o('old', recv: now.subtract(const Duration(hours: 7)));
    expect(sched.scheduledQuiet, true);
    expect(sched.alertDue, false);
    expect(
        o('due', sched: now.add(const Duration(minutes: 10))).alertDue, true);
    expect(stale.isStale, true);
    final st = OrdersState(orders: [sched, stale, imm]);
    expect(st.filteredFor().map((e) => e.id), ['imm', 'sch']);
    expect(st.countFor(OrderFilter.enCours), 2);
    expect(st.nouvellesCount, 1);
  });
}
// ticket covered in printer_test additions below
