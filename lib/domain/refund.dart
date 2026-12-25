import 'order.dart';

/// How the refund reached Directo. Deliveroo pushes adjustments
/// in near real time; Uber Eats surfaces many via payout reports.
enum RefundSource { tempsReel, rapport }

extension RefundSourceX on RefundSource {
  String get label => switch (this) {
        RefundSource.tempsReel => 'Temps réel',
        RefundSource.rapport => 'Rapport',
      };

  static RefundSource fromApi(String? value, Provider provider) {
    final v = (value ?? '').toLowerCase();
    if (v.contains('rapport') || v.contains('report')) {
      return RefundSource.rapport;
    }
    if (v.contains('temps') || v.contains('realtime') || v.contains('real')) {
      return RefundSource.tempsReel;
    }
    return provider == Provider.deliveroo
        ? RefundSource.tempsReel
        : RefundSource.rapport;
  }
}

enum RefundStatus { nouveau, enCours, conteste, cloture }

extension RefundStatusX on RefundStatus {
  String get label => switch (this) {
        RefundStatus.nouveau => 'Nouveau',
        RefundStatus.enCours => 'En cours',
        RefundStatus.conteste => 'Contesté',
        RefundStatus.cloture => 'Clôturé',
      };

  static RefundStatus fromApi(String? value) {
    final v = (value ?? '').toLowerCase();
    if (v.contains('contest') || v.contains('disput')) {
      return RefundStatus.conteste;
    }
    if (v.contains('cours') || v.contains('review') || v.contains('pending')) {
      return RefundStatus.enCours;
    }
    if (v.contains('clot') || v.contains('clos') || v.contains('done')) {
      return RefundStatus.cloture;
    }
    return RefundStatus.nouveau;
  }
}

/// One platform refund/adjustment against an order. Amount is
/// stored positive (cents taken back); UI renders it negative red.
class Refund {
  const Refund({
    required this.id,
    required this.orderId,
    required this.displayNumber,
    required this.provider,
    required this.brandName,
    required this.reason,
    required this.amountCents,
    required this.createdAt,
    required this.source,
    this.brandId,
    this.status = RefundStatus.nouveau,
    this.unread = false,
  });

  final String id;
  final String orderId;
  final String displayNumber;
  final Provider provider;
  final String brandName;
  final String? brandId;

  /// French reason, e.g. "Article manquant".
  final String reason;
  final int amountCents;
  final DateTime createdAt;
  final RefundSource source;
  final RefundStatus status;
  final bool unread;

  Refund copyWith({RefundStatus? status, bool? unread}) => Refund(
        id: id,
        orderId: orderId,
        displayNumber: displayNumber,
        provider: provider,
        brandName: brandName,
        brandId: brandId,
        reason: reason,
        amountCents: amountCents,
        createdAt: createdAt,
        source: source,
        status: status ?? this.status,
        unread: unread ?? this.unread,
      );
}

/// Summary maths for the Remboursements header.
class RefundSummary {
  const RefundSummary({
    required this.todayCents,
    required this.weekCents,
    required this.todayCount,
    required this.weekCount,
  });

  final int todayCents;
  final int weekCents;
  final int todayCount;
  final int weekCount;

  static RefundSummary of(List<Refund> refunds, DateTime now) {
    final startToday = DateTime(now.year, now.month, now.day);
    final startWeek = startToday.subtract(Duration(days: now.weekday - 1));
    var today = 0, week = 0, todayCount = 0, weekCount = 0;
    for (final refund in refunds) {
      if (!refund.createdAt.isBefore(startWeek)) {
        week += refund.amountCents;
        weekCount++;
      }
      if (!refund.createdAt.isBefore(startToday)) {
        today += refund.amountCents;
        todayCount++;
      }
    }
    return RefundSummary(
      todayCents: today,
      weekCents: week,
      todayCount: todayCount,
      weekCount: weekCount,
    );
  }
}
