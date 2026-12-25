import 'package:directo/data/api_client.dart';
import 'package:directo/data/demo_generator.dart';
import 'package:directo/domain/order.dart';
import 'package:directo/domain/refund.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('refund summary', () {
    test('today and week totals with counts', () {
      final now = DateTime(2026, 12, 25, 22); // Friday
      Refund make(int cents, DateTime at) => Refund(
            id: 'r$cents-${at.day}',
            orderId: 'o',
            displayNumber: '#1',
            provider: Provider.deliveroo,
            brandName: 'Pizza Napoli',
            reason: 'Article manquant',
            amountCents: cents,
            createdAt: at,
            source: RefundSource.tempsReel,
          );
      final summary = RefundSummary.of(
        [
          make(590, DateTime(2026, 12, 25, 21)),
          make(1290, DateTime(2026, 12, 25, 12)),
          make(790, DateTime(2026, 12, 23, 20)), // same week (Mon 21st)
          make(500, DateTime(2026, 12, 18, 20)), // previous week
        ],
        now,
      );
      expect(summary.todayCents, 1880);
      expect(summary.todayCount, 2);
      expect(summary.weekCents, 2670);
      expect(summary.weekCount, 3);
    });
  });

  group('demo refunds', () {
    test('sources follow provider, reasons French, some unread', () {
      final refunds = DemoOrderGenerator().seedRefunds(DateTime.now());
      expect(refunds.length, greaterThanOrEqualTo(6));
      for (final refund in refunds) {
        expect(
          refund.source,
          refund.provider == Provider.deliveroo
              ? RefundSource.tempsReel
              : RefundSource.rapport,
        );
        expect(refund.reason, isNotEmpty);
        expect(refund.amountCents, greaterThan(0));
      }
      expect(refunds.where((r) => r.unread).length, 2);
    });
  });

  group('refund parsing (GET /refunds)', () {
    test('flexible aliases, negative amount normalised', () {
      final refund = DirectoApiClient.parseRefund({
        'id': 'rf1',
        'orderId': 'ord9',
        'displayNumber': '#5155C',
        'provider': 'deliveroo',
        'brandName': 'My Thai Street Food',
        'reason': 'Article manquant',
        'amountCents': -590,
        'createdAt': '2026-12-25T21:40:00',
        'status': 'pending_review',
      });
      expect(refund.amountCents, 590);
      expect(refund.source, RefundSource.tempsReel);
      expect(refund.status, RefundStatus.enCours);
      expect(refund.displayNumber, '#5155C');
    });
  });
}
