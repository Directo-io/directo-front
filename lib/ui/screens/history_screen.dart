import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../data/background_service.dart';
import '../../data/providers.dart';
import '../print_flow.dart';
import '../../domain/order.dart';
import '../../domain/refund.dart';
import '../format.dart';
import '../widgets/order_detail.dart';
import '../widgets/provider_badge.dart';

/// Historique with three inner tabs (kitchen bottom nav stays at
/// three): Commandes / Remboursements / Récap. Filters + search
/// apply to Commandes and Remboursements. Tap a row → drawer.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

enum _HistoryTab { commandes, remboursements, recap }

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  _HistoryTab _tab = _HistoryTab.commandes;
  Provider? _provider;
  String? _brandId;
  DateTime? _day; // null = all days
  String _query = '';

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _day ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now,
      locale: const Locale('fr', 'FR'),
    );
    if (picked != null) setState(() => _day = picked);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ordersProvider);
    final brands = ref.watch(brandsProvider);
    final q = _query.trim().toLowerCase();

    final done = state.orders.where((order) {
      if (!order.status.isDone) return false;
      if (_provider != null && order.provider != _provider) return false;
      if (_brandId != null) {
        String? brandName;
        for (final brand in brands) {
          if (brand.id == _brandId) brandName = brand.name;
        }
        if (!order.matchesBrand(_brandId, name: brandName)) return false;
      }
      if (_day != null) {
        final r = order.receivedAt;
        if (r.year != _day!.year ||
            r.month != _day!.month ||
            r.day != _day!.day) {
          return false;
        }
      }
      if (q.isNotEmpty) {
        final haystack = <String>[
          order.displayNumber,
          order.customerName,
          order.brandName,
          order.courierName ?? '',
          for (final item in order.items) item.name,
        ].join(' ').toLowerCase();
        if (!haystack.contains(q)) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));

    final revenueCents = done
        .where((order) => order.status == OrderStatus.terminee)
        .fold<int>(0, (sum, order) => sum + order.totalCents);
    // CA denominator for refund %: all completed orders, unfiltered.
    final caTodayCents = state.orders
        .where((o) =>
            o.status == OrderStatus.terminee &&
            _sameDay(o.receivedAt, DateTime.now()))
        .fold<int>(0, (sum, o) => sum + o.totalCents);
    final refundsState = ref.watch(refundsProvider);
    final refunds = refundsState.refunds.where((refund) {
      if (_provider != null && refund.provider != _provider) return false;
      if (_brandId != null && refund.brandId != _brandId) return false;
      if (_day != null && !_sameDay(refund.createdAt, _day!)) return false;
      if (q.isNotEmpty) {
        final haystack =
            '${refund.displayNumber} ${refund.brandName} ${refund.reason}'
                .toLowerCase();
        if (!haystack.contains(q)) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 20, 28, 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                switch (_tab) {
                  _HistoryTab.commandes =>
                    '${done.length} commande${done.length > 1 ? 's' : ''}',
                  _HistoryTab.remboursements =>
                    '${refunds.length} remboursement${refunds.length > 1 ? 's' : ''}',
                  _HistoryTab.recap => 'Récap du jour',
                },
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: DirectoColors.ink,
                ),
              ),
              const SizedBox(width: 14),
              Text(
                _tab == _HistoryTab.remboursements
                    ? '-${formatCents(refunds.fold<int>(0, (sum, r) => sum + r.amountCents))}'
                    : formatCents(revenueCents),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: DirectoColors.terracotta,
                ),
              ),
              const Spacer(),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 12, 28, 0),
          child: Row(
            children: <Widget>[
              _HistoryTabButton(
                label: 'Commandes',
                active: _tab == _HistoryTab.commandes,
                onTap: () => setState(() => _tab = _HistoryTab.commandes),
              ),
              const SizedBox(width: 10),
              _HistoryTabButton(
                label: 'Remboursements',
                badge: refundsState.unreadCount,
                active: _tab == _HistoryTab.remboursements,
                onTap: () {
                  setState(() => _tab = _HistoryTab.remboursements);
                  ref.read(refundsProvider.notifier).markAllRead();
                },
              ),
              const SizedBox(width: 10),
              _HistoryTabButton(
                label: 'Récap',
                active: _tab == _HistoryTab.recap,
                onTap: () => setState(() => _tab = _HistoryTab.recap),
              ),
              const Spacer(),
              if (_tab == _HistoryTab.remboursements &&
                  ref.watch(settingsProvider).demoMode)
                OutlinedButton.icon(
                  onPressed: () =>
                      ref.read(refundsProvider.notifier).addDemoRefund(),
                  icon: const Icon(Icons.add_alert_outlined, size: 18),
                  label: const Text('Simuler un remboursement'),
                ),
            ],
          ),
        ),
        if (_tab != _HistoryTab.recap)
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 12, 28, 14),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 18,
              runSpacing: 10,
              children: <Widget>[
                DropdownButton<Provider?>(
                  value: _provider,
                  underline: const SizedBox.shrink(),
                  style: _dropdownStyle,
                  items: const <DropdownMenuItem<Provider?>>[
                    DropdownMenuItem<Provider?>(
                      value: null,
                      child: Text('Toutes les plateformes'),
                    ),
                    DropdownMenuItem<Provider?>(
                      value: Provider.uberEats,
                      child: Text('Uber Eats'),
                    ),
                    DropdownMenuItem<Provider?>(
                      value: Provider.deliveroo,
                      child: Text('Deliveroo'),
                    ),
                  ],
                  onChanged: (value) => setState(() => _provider = value),
                ),
                DropdownButton<String?>(
                  value: _brandId,
                  underline: const SizedBox.shrink(),
                  style: _dropdownStyle,
                  items: <DropdownMenuItem<String?>>[
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Toutes les marques'),
                    ),
                    for (final brand in brands)
                      DropdownMenuItem<String?>(
                        value: brand.id,
                        child: Text(brand.name),
                      ),
                  ],
                  onChanged: (value) => setState(() => _brandId = value),
                ),
                OutlinedButton.icon(
                  onPressed: _pickDay,
                  icon: const Icon(Icons.calendar_today_outlined, size: 18),
                  label: Text(
                    _day == null
                        ? 'Toutes les dates'
                        : DateFormat('EEE d MMM yyyy', 'fr_FR').format(_day!),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: DirectoColors.ink,
                    side: const BorderSide(
                        color: DirectoColors.border, width: 1.5),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_day != null)
                  TextButton(
                    onPressed: () => setState(() => _day = null),
                    child: const Text('Réinitialiser la date'),
                  ),
                SizedBox(
                  width: 300,
                  child: TextField(
                    onChanged: (value) => setState(() => _query = value),
                    decoration: const InputDecoration(
                      hintText: 'Trouver une commande',
                      prefixIcon:
                          Icon(Icons.search, color: DirectoColors.faint),
                      isDense: true,
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                    ),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: DirectoColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const Divider(height: 1, color: DirectoColors.border),
        Expanded(
          child: switch (_tab) {
            _HistoryTab.commandes => done.isEmpty
                ? const Center(
                    child: Text(
                      'Aucune commande terminée pour ces filtres.',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: DirectoColors.faint,
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: done.length,
                    itemBuilder: (context, i) => _HistoryRow(
                      order: done[i],
                      onTap: () => showOrderDrawer(context, done[i].id),
                    ),
                  ),
            _HistoryTab.remboursements => _RefundsTab(
                refunds: refunds,
                allRefunds: refundsState.refunds,
                caTodayCents: caTodayCents,
              ),
            _HistoryTab.recap => _RecapTab(orders: done),
          },
        ),
      ],
    );
  }

  static const TextStyle _dropdownStyle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: DirectoColors.ink,
  );
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.order, required this.onTap});

  final KitchenOrder order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final summary =
        order.items.map((item) => '${item.quantity}× ${item.name}').join(', ');
    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 15),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: DirectoColors.border)),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 820;
              return Row(
                children: <Widget>[
                  ProviderBadge(provider: order.provider),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 92,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          order.displayNumber,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: DirectoColors.ink,
                          ),
                        ),
                        Text(
                          formatTime(order.receivedAt),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: DirectoColors.faint,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      order.customerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: DirectoColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        if (order.brandName.isNotEmpty)
                          Text(
                            order.brandName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: DirectoColors.ink,
                            ),
                          ),
                        Text(
                          summary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: DirectoColors.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!narrow) ...<Widget>[
                    const SizedBox(width: 16),
                    SizedBox(
                      width: 110,
                      child: Text(
                        order.courierName ?? '—',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: DirectoColors.secondary,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 92,
                    child: Text(
                      formatCents(order.totalCents),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: DirectoColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 18),
                  StatusPill(status: order.status),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// End-of-day recap text (WhatsApp-ready).
String buildRecapText(List<KitchenOrder> orders, String restaurantName) {
  final done = orders.where((o) => o.status == OrderStatus.terminee).toList();
  final refused = orders.where((o) => o.status == OrderStatus.refusee).length;
  final revenue = done.fold<int>(0, (sum, o) => sum + o.totalCents);
  String money(int cents) =>
      '${(cents / 100).toStringAsFixed(2).replaceAll('.', ',')} €';

  Map<String, (int, int)> groupBy(String Function(KitchenOrder) key) {
    final map = <String, (int, int)>{};
    for (final order in done) {
      final k = key(order);
      final (count, sum) = map[k] ?? (0, 0);
      map[k] = (count + 1, sum + order.totalCents);
    }
    return map;
  }

  final lines = <String>[
    'Récap Directo — $restaurantName',
    '${done.length} commandes terminées · ${money(revenue)}'
        '${refused > 0 ? ' · $refused annulée(s)' : ''}',
    '',
    'Par marque :',
    for (final e in groupBy(
      (o) => o.brandName.isEmpty ? 'Sans marque' : o.brandName,
    ).entries)
      '• ${e.key} : ${e.value.$1} cmd · ${money(e.value.$2)}',
    '',
    'Par plateforme :',
    for (final e in groupBy((o) => o.provider.label).entries)
      '• ${e.key} : ${e.value.$1} cmd · ${money(e.value.$2)}',
  ];
  return lines.join('\n');
}

class _HistoryTabButton extends StatelessWidget {
  const _HistoryTabButton({
    required this.label,
    required this.active,
    required this.onTap,
    this.badge = 0,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? DirectoColors.ink : Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? DirectoColors.ink : DirectoColors.border,
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                label,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: active ? Colors.white : DirectoColors.secondary,
                ),
              ),
              if (badge > 0) ...<Widget>[
                const SizedBox(width: 9),
                Container(
                  constraints: const BoxConstraints(minWidth: 26),
                  height: 26,
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  decoration: BoxDecoration(
                    color: DirectoColors.terracotta,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$badge',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Remboursements tab: summary header (today / week / % du CA),
/// then one row per refund. Tap → order drawer, Contester button.
class _RefundsTab extends ConsumerWidget {
  const _RefundsTab({
    required this.refunds,
    required this.allRefunds,
    required this.caTodayCents,
  });

  /// Filtered rows.
  final List<Refund> refunds;

  /// Unfiltered, for the summary header.
  final List<Refund> allRefunds;
  final int caTodayCents;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = RefundSummary.of(allRefunds, DateTime.now());
    final pct =
        caTodayCents > 0 ? (summary.todayCents / caTodayCents * 100) : 0.0;
    final pctLabel = pct.toStringAsFixed(1).replaceAll('.', ',');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          color: DirectoColors.panel,
          padding: const EdgeInsets.fromLTRB(28, 16, 28, 16),
          child: Wrap(
            spacing: 40,
            runSpacing: 12,
            children: <Widget>[
              _SummaryStat(
                label: "REMBOURSÉ AUJOURD'HUI",
                value: '-${formatCents(summary.todayCents)}',
                detail:
                    '${summary.todayCount} remboursement${summary.todayCount > 1 ? 's' : ''} · $pctLabel % du CA du jour',
              ),
              _SummaryStat(
                label: 'CETTE SEMAINE',
                value: '-${formatCents(summary.weekCents)}',
                detail:
                    '${summary.weekCount} remboursement${summary.weekCount > 1 ? 's' : ''}',
              ),
              const _SummaryStat(
                valueColor: DirectoColors.ink,
                label: 'SOURCES',
                value: 'Temps réel · Rapport',
                detail: 'Deliveroo en direct, Uber via rapport de versement',
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: DirectoColors.border),
        Expanded(
          child: refunds.isEmpty
              ? const Center(
                  child: Text(
                    'Aucun remboursement pour ces filtres. Bonne nouvelle !',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: DirectoColors.faint,
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: refunds.length,
                  itemBuilder: (context, i) => _RefundRow(refund: refunds[i]),
                ),
        ),
      ],
    );
  }
}

class _SummaryStat extends StatelessWidget {
  const _SummaryStat({
    required this.label,
    required this.value,
    required this.detail,
    this.valueColor = DirectoColors.red,
  });

  final String label;
  final String value;
  final String detail;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
            color: DirectoColors.faint,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: valueColor,
          ),
        ),
        Text(
          detail,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: DirectoColors.secondary,
          ),
        ),
      ],
    );
  }
}

class _RefundRow extends ConsumerWidget {
  const _RefundRow({required this.refund});

  final Refund refund;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final sameDay = refund.createdAt.year == now.year &&
        refund.createdAt.month == now.month &&
        refund.createdAt.day == now.day;
    final when = sameDay
        ? formatTime(refund.createdAt)
        : DateFormat('EEE d MMM · HH:mm', 'fr_FR').format(refund.createdAt);
    final canContest = refund.status == RefundStatus.nouveau ||
        refund.status == RefundStatus.enCours;
    return Material(
      color: refund.unread ? const Color(0xFFFFF7ED) : Colors.white,
      child: InkWell(
        onTap: () => showOrderDrawer(context, refund.orderId),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: DirectoColors.border)),
          ),
          child: Row(
            children: <Widget>[
              if (refund.unread)
                Container(
                  width: 9,
                  height: 9,
                  margin: const EdgeInsets.only(right: 10),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: DirectoColors.terracotta,
                  ),
                ),
              ProviderBadge(provider: refund.provider),
              const SizedBox(width: 16),
              SizedBox(
                width: 92,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      refund.displayNumber,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: DirectoColors.ink,
                      ),
                    ),
                    Text(
                      when,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: DirectoColors.faint,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      refund.reason,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: DirectoColors.ink,
                      ),
                    ),
                    Text(
                      refund.brandName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: DirectoColors.secondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              _SourceBadge(source: refund.source),
              const SizedBox(width: 14),
              SizedBox(
                width: 104,
                child: Text(
                  refund.status.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: switch (refund.status) {
                      RefundStatus.nouveau => DirectoColors.red,
                      RefundStatus.enCours => const Color(0xFFB45309),
                      RefundStatus.conteste => DirectoColors.secondary,
                      RefundStatus.cloture => DirectoColors.faint,
                    },
                  ),
                ),
              ),
              SizedBox(
                width: 110,
                child: Text(
                  '-${formatCents(refund.amountCents)}',
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: DirectoColors.red,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              SizedBox(
                height: 48,
                width: 132,
                child: OutlinedButton(
                  onPressed: canContest
                      ? () async {
                          final demo = ref.read(settingsProvider).demoMode;
                          final error = await ref
                              .read(refundsProvider.notifier)
                              .contest(refund);
                          if (!context.mounted) return;
                          showSnack(
                            context,
                            error ??
                                (demo
                                    ? 'Litige démo contesté pour ${refund.displayNumber} — en production, Directo envoie la contestation à la plateforme.'
                                    : 'Contestation envoyée pour ${refund.displayNumber}.'),
                          );
                        }
                      : null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: DirectoColors.ink,
                    side: const BorderSide(
                        color: DirectoColors.border, width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: Text(
                    refund.status == RefundStatus.conteste
                        ? 'Contesté'
                        : refund.status == RefundStatus.cloture
                            ? 'Clôturé'
                            : 'Contester',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Temps réel" (Deliveroo push) vs "Rapport" (Uber payout report).
class _SourceBadge extends StatelessWidget {
  const _SourceBadge({required this.source});

  final RefundSource source;

  @override
  Widget build(BuildContext context) {
    final realtime = source == RefundSource.tempsReel;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: realtime
            ? DirectoColors.statusPreteBg
            : DirectoColors.statusPreparationBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            realtime ? Icons.bolt : Icons.description_outlined,
            size: 15,
            color: realtime
                ? DirectoColors.statusPreteText
                : DirectoColors.statusPreparationText,
          ),
          const SizedBox(width: 5),
          Text(
            source.label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: realtime
                  ? DirectoColors.statusPreteText
                  : DirectoColors.statusPreparationText,
            ),
          ),
        ],
      ),
    );
  }
}

/// Récap tab: payout estimates per platform + WhatsApp-ready recap.
class _RecapTab extends ConsumerWidget {
  const _RecapTab({required this.orders});

  final List<KitchenOrder> orders;

  static const Map<Provider, double> _feeRate = {
    Provider.uberEats: 0.30,
    Provider.deliveroo: 0.25,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = orders.where((o) => o.status == OrderStatus.terminee).toList();
    final name = ref.watch(settingsProvider).restaurantName;
    final text = buildRecapText(orders, name);
    return ListView(
      padding: const EdgeInsets.fromLTRB(28, 20, 28, 28),
      children: <Widget>[
        const Text(
          'VERSEMENTS ESTIMÉS',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
            color: DirectoColors.faint,
          ),
        ),
        const SizedBox(height: 10),
        for (final provider in Provider.values)
          Builder(builder: (context) {
            final list = done.where((o) => o.provider == provider).toList();
            final gross = list.fold<int>(0, (sum, o) => sum + o.totalCents);
            final fees = (gross * (_feeRate[provider] ?? 0)).round();
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: <Widget>[
                  ProviderBadge(provider: provider),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      '${list.length} cmd · brut ${formatCents(gross)} · '
                      'frais est. -${formatCents(fees)} · '
                      'net est. ${formatCents(gross - fees)}',
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: DirectoColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        const Text(
          'Estimation — versements réels via DirectoBack (GET /payouts).',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: DirectoColors.faint,
          ),
        ),
        const SizedBox(height: 28),
        const Text(
          'RÉCAP DU JOUR',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
            color: DirectoColors.faint,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: DirectoColors.panel,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: DirectoColors.border),
          ),
          child: Text(
            text,
            style: const TextStyle(fontSize: 15.5, height: 1.55),
          ),
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            height: 56,
            child: FilledButton.icon(
              onPressed: () async {
                final ok = await BackgroundService.shareText(text);
                if (!context.mounted) return;
                if (!ok) {
                  showSnack(context, 'Partage non disponible ici.');
                }
              },
              icon: const Icon(Icons.share_outlined, size: 19),
              label: const Text('Partager (WhatsApp)'),
            ),
          ),
        ),
      ],
    );
  }
}
