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
import '../widgets/recap_pin_gate.dart';

/// Historique with three inner tabs (kitchen bottom nav stays at
/// three): Commandes / Remboursements / Récap. Filters + search
/// apply to Commandes and Remboursements. Tap a row → drawer.
class HistoryScreen extends ConsumerStatefulWidget {
  HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

enum _HistoryTab { commandes, remboursements, recap }

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  _HistoryTab _tab = _HistoryTab.commandes;
  Provider? _provider;
  String? _brandId;
  DateTime? _day; int _rangeDays = 0; OrderStatus? _status;
  String _query = '';

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _day ?? now,
      firstDate: now.subtract(Duration(days: 365)),
      lastDate: now,
      locale: Locale('fr', 'FR'),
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
      if (_status != null && order.status != _status) return false;
      if (_rangeDays > 0 && order.receivedAt.isBefore(DateTime.now().subtract(Duration(days: _rangeDays)))) return false;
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
          padding: EdgeInsets.fromLTRB(28, 20, 28, 4),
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
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: DirectoColors.ink,
                ),
              ),
              SizedBox(width: 14),
              Text(
                _tab == _HistoryTab.remboursements
                    ? refunds.isEmpty ? formatCents(0) : '-${formatCents(refunds.fold<int>(0, (sum, r) => sum + r.amountCents))}'
                    : _tab == _HistoryTab.recap
                        ? '${formatCents(caTodayCents)} · CA du jour'
                        : formatCents(revenueCents),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: DirectoColors.terracotta,
                ),
              ),
              Spacer(),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(28, 12, 28, 0),
          child: Row(
            children: <Widget>[
              _HistoryTabButton(
                label: 'Commandes',
                active: _tab == _HistoryTab.commandes,
                onTap: () => setState(() => _tab = _HistoryTab.commandes),
              ),
              SizedBox(width: 10),
              _HistoryTabButton(
                label: 'Remboursements',
                badge: refundsState.unreadCount,
                active: _tab == _HistoryTab.remboursements,
                onTap: () {
                  setState(() => _tab = _HistoryTab.remboursements);
                  ref.read(refundsProvider.notifier).markAllRead();
                },
              ),
              SizedBox(width: 10),
              _HistoryTabButton(
                label: 'Récap',
                active: _tab == _HistoryTab.recap,
                onTap: () => setState(() => _tab = _HistoryTab.recap),
              ),
              Spacer(),
              if (_tab == _HistoryTab.remboursements &&
                  ref.watch(settingsProvider).demoMode)
                OutlinedButton.icon(
                  onPressed: () =>
                      ref.read(refundsProvider.notifier).addDemoRefund(),
                  icon: Icon(Icons.add_alert_outlined, size: 18),
                  label: Text('Simuler un remboursement'),
                ),
            ],
          ),
        ),
        if (_tab != _HistoryTab.recap)
          Padding(
            padding: EdgeInsets.fromLTRB(28, 12, 28, 14),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 18,
              runSpacing: 10,
              children: <Widget>[
                for (final (label, days) in [('Aujourd\'hui', 1), ('Hier', -1), ('7 jours', 7), ('30 jours', 30), ('Tout', 0)])
                  ChoiceChip(label: Text(label), showCheckmark: false,
                    selected: days == -1 ? (_day != null && _sameDay(_day!, DateTime.now().subtract(Duration(days: 1)))) : (_rangeDays == days && _day == null),
                    onSelected: (_) => setState(() {
                      if (days == -1) { _day = DateTime.now().subtract(Duration(days: 1)); _rangeDays = 0; }
                      else if (days == 1) { _day = DateTime.now(); _rangeDays = 0; }
                      else { _day = null; _rangeDays = days; }
                    })),
                DropdownButton<OrderStatus?>(
                  value: _status, underline: SizedBox.shrink(), style: _dropdownStyle,
                  items: <DropdownMenuItem<OrderStatus?>>[
                    DropdownMenuItem(value: null, child: Text('Tous les statuts')),
                    DropdownMenuItem(value: OrderStatus.terminee, child: Text('Terminées')),
                    DropdownMenuItem(value: OrderStatus.refusee, child: Text('Annulées / refusées')),
                  ],
                  onChanged: (v) => setState(() => _status = v),
                ),
                DropdownButton<Provider?>(
                  value: _provider,
                  underline: SizedBox.shrink(),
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
                  underline: SizedBox.shrink(),
                  style: _dropdownStyle,
                  items: <DropdownMenuItem<String?>>[
                    DropdownMenuItem<String?>(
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
                  icon: Icon(Icons.calendar_today_outlined, size: 18),
                  label: Text(
                    _day == null
                        ? 'Toutes les dates'
                        : DateFormat('EEE d MMM yyyy', 'fr_FR').format(_day!),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: DirectoColors.ink,
                    side: BorderSide(
                        color: DirectoColors.border, width: 1.5),
                    padding: EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    textStyle: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_day != null)
                  TextButton(
                    onPressed: () => setState(() => _day = null),
                    child: Text('Réinitialiser la date'),
                  ),
                SizedBox(
                  width: 300,
                  child: TextField(
                    onChanged: (value) => setState(() => _query = value),
                    decoration: InputDecoration(
                      hintText: 'Trouver une commande',
                      prefixIcon:
                          Icon(Icons.search, color: DirectoColors.faint),
                      isDense: true,
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                    ),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: DirectoColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Divider(height: 1, color: DirectoColors.border),
        Expanded(
          child: switch (_tab) {
            _HistoryTab.commandes => done.isEmpty
                ? Center(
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
            _HistoryTab.recap => RecapPinGate(child: _RecapTab(orders: done)),
          },
        ),
      ],
    );
  }

  static TextStyle _dropdownStyle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: DirectoColors.ink,
  );
}

class _HistoryRow extends StatelessWidget {
  _HistoryRow({required this.order, required this.onTap});

  final KitchenOrder order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final summary =
        order.items.map((item) => '${item.quantity}× ${item.name}').join(', ');
    return Material(
      color: DirectoColors.card,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 28, vertical: 15),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: DirectoColors.border)),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 820;
              return Row(
                children: <Widget>[
                  ProviderBadge(provider: order.provider),
                  SizedBox(width: 16),
                  SizedBox(
                    width: 92,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          order.displayNumber,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: DirectoColors.ink,
                          ),
                        ),
                        Text(
                          formatTime(order.receivedAt),
                          style: TextStyle(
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
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: DirectoColors.ink,
                      ),
                    ),
                  ),
                  SizedBox(width: 16),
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
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: DirectoColors.ink,
                            ),
                          ),
                        Text(
                          summary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: DirectoColors.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!narrow) ...<Widget>[
                    SizedBox(width: 16),
                    SizedBox(
                      width: 110,
                      child: Text(
                        order.courierName ?? '—',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: DirectoColors.secondary,
                        ),
                      ),
                    ),
                  ],
                  SizedBox(width: 16),
                  SizedBox(
                    width: 92,
                    child: Text(
                      formatCents(order.totalCents),
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: DirectoColors.ink,
                      ),
                    ),
                  ),
                  SizedBox(width: 18),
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
        '${refused > 0 ? ' · $refused ${refused > 1 ? 'annulées' : 'annulée'}' : ''}',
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
  _HistoryTabButton({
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
      color: active ? DirectoColors.charcoal : DirectoColors.card,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? DirectoColors.charcoal : DirectoColors.border,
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
                SizedBox(width: 9),
                Container(
                  constraints: BoxConstraints(minWidth: 26),
                  height: 26,
                  padding: EdgeInsets.symmetric(horizontal: 7),
                  decoration: BoxDecoration(
                    color: DirectoColors.terracotta,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$badge',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: DirectoColors.card,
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
  _RefundsTab({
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
          padding: EdgeInsets.fromLTRB(28, 16, 28, 16),
          child: Wrap(
            spacing: 40,
            runSpacing: 12,
            children: <Widget>[
              _SummaryStat(
                label: "REMBOURSÉ AUJOURD'HUI",
                value: summary.todayCents == 0 ? formatCents(0) : '-${formatCents(summary.todayCents)}',
                detail:
                    '${summary.todayCount} remboursement${summary.todayCount > 1 ? 's' : ''} · $pctLabel % du CA du jour',
              ),
              _SummaryStat(
                label: 'CETTE SEMAINE',
                value: summary.weekCents == 0 ? formatCents(0) : '-${formatCents(summary.weekCents)}',
                detail:
                    '${summary.weekCount} remboursement${summary.weekCount > 1 ? 's' : ''}',
              ),
              _SummaryStat(
                valueColor: DirectoColors.ink,
                label: 'SOURCES',
                value: 'Temps réel · Rapport',
                detail: 'Deliveroo en direct, Uber via rapport de versement',
              ),
            ],
          ),
        ),
        Divider(height: 1, color: DirectoColors.border),
        Expanded(
          child: refunds.isEmpty
              ? Center(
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
  _SummaryStat({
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
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
            color: DirectoColors.faint,
          ),
        ),
        SizedBox(height: 4),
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
          style: TextStyle(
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
  _RefundRow({required this.refund});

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
      color: refund.unread ? DirectoColors.warnBg : DirectoColors.card,
      child: InkWell(
        onTap: () => showOrderDrawer(context, refund.orderId),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 28, vertical: 14),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: DirectoColors.border)),
          ),
          child: Row(
            children: <Widget>[
              if (refund.unread)
                Container(
                  width: 9,
                  height: 9,
                  margin: EdgeInsets.only(right: 10),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: DirectoColors.terracotta,
                  ),
                ),
              ProviderBadge(provider: refund.provider),
              SizedBox(width: 16),
              SizedBox(
                width: 92,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      refund.displayNumber,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: DirectoColors.ink,
                      ),
                    ),
                    Text(
                      when,
                      style: TextStyle(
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
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: DirectoColors.ink,
                      ),
                    ),
                    Text(
                      refund.brandName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: DirectoColors.secondary,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 14),
              _SourceBadge(source: refund.source),
              SizedBox(width: 14),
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
                      RefundStatus.enCours => Color(0xFFB45309),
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
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: DirectoColors.red,
                  ),
                ),
              ),
              SizedBox(width: 16),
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
                    side: BorderSide(
                        color: DirectoColors.border, width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    textStyle: TextStyle(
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
  _SourceBadge({required this.source});

  final RefundSource source;

  @override
  Widget build(BuildContext context) {
    final realtime = source == RefundSource.tempsReel;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 11, vertical: 6),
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
          SizedBox(width: 5),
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

/// Récap dashboard: real orders only, estimates labelled.
class _RecapTab extends ConsumerStatefulWidget {
  _RecapTab({required this.orders});
  final List<KitchenOrder> orders;
  @override ConsumerState<_RecapTab> createState() => _RecapTabState();
}
class _RecapTabState extends ConsumerState<_RecapTab> {
  int? _selectedHour;
  static const Map<Provider, double> _feeRate = {Provider.uberEats: 0.30, Provider.deliveroo: 0.25};
  @override Widget build(BuildContext context) {
    final all = ref.watch(ordersProvider).orders;
    final refunds = ref.watch(refundsProvider).refunds;
    final now = DateTime.now();
    bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
    final today = all.where((o) => sameDay(o.receivedAt, now)).toList();
    final done = today.where((o) => o.status == OrderStatus.terminee).toList();
    final cancelled = today.where((o) => o.status == OrderStatus.refusee).length;
    final gross = done.fold<int>(0, (s, o) => s + o.totalCents);
    final fees = done.fold<int>(0, (s, o) => s + (o.totalCents * (_feeRate[o.provider] ?? 0)).round());
    final refundCents = refunds.where((r) => sameDay(r.createdAt, now)).fold<int>(0, (s, r) => s + r.amountCents);
    final yesterday = all.where((o) => o.status == OrderStatus.terminee &&
        sameDay(o.receivedAt, now.subtract(Duration(days: 1)))).fold<int>(0, (s, o) => s + o.totalCents);
    final delta = yesterday == 0 ? null : (gross - yesterday) / yesterday * 100;
    final hourly = List<int>.filled(24, 0);
    for (final o in done) hourly[o.receivedAt.hour] += o.totalCents;
    final maxHour = hourly.fold<int>(1, (m, v) => v > m ? v : m);
    final brands = <String, int>{};
    for (final o in done) brands[o.brandLabel.isEmpty ? 'Sans marque' : o.brandLabel] =
        (brands[o.brandLabel.isEmpty ? 'Sans marque' : o.brandLabel] ?? 0) + o.totalCents;
    final products = <String, int>{};
    for (final o in done) for (final i in o.items) products[i.name] = (products[i.name] ?? 0) + i.quantity;
    final best = products.entries.toList()..sort((a, b) => b.value - a.value);
    final name = ref.watch(settingsProvider).restaurantName;
    final text = buildRecapText([...done, ...today.where((o) => o.status == OrderStatus.refusee)], name);
    Widget tile(String label, String value, String detail, [Color? color]) => Expanded(child: Container(
      height: 132, padding: EdgeInsets.all(18), decoration: BoxDecoration(color: DirectoColors.card,
        borderRadius: BorderRadius.circular(16), border: Border.all(color: DirectoColors.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.7, color: DirectoColors.faint)),
        SizedBox(height: 8),
        Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -0.5,
          color: color ?? DirectoColors.ink, fontFeatures: tabularFigures)),
        SizedBox(height: 4),
        Text(detail, style: TextStyle(fontSize: 13, color: DirectoColors.secondary)),
      ])));
    return ListView(padding: EdgeInsets.fromLTRB(24, 8, 24, 28), children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        tile("CHIFFRE D'AFFAIRES", formatCents(gross),
          delta == null ? 'Aucune donnée hier pour comparer' : '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1).replaceAll('.', ',')} % vs hier'),
        SizedBox(width: 14),
        tile('NET ESTIMÉ', formatCents(gross - fees - refundCents), 'Après commissions estimées et remboursements'),
        SizedBox(width: 14),
        tile('COMMANDES TERMINÉES', '${done.length}', 'Panier moyen ${done.isEmpty ? '—' : formatCents(gross ~/ done.length)}'),
        SizedBox(width: 14),
        tile('REMBOURSEMENTS', refundCents == 0 ? formatCents(0) : '-${formatCents(refundCents)}',
          'Annulations : $cancelled (${today.isEmpty ? '0' : (cancelled / today.length * 100).toStringAsFixed(1).replaceAll('.', ',')} %)',
          refundCents == 0 ? null : DirectoColors.red),
      ]),
      SizedBox(height: 10),
      Text(
        'CA du jour : commandes terminées aujourd’hui. Net estimé = CA − commissions estimées (${formatCents(fees)}) − remboursements du jour (${formatCents(refundCents)}). Versements confirmés : plateformes.',
        style: TextStyle(fontSize: 12.5, color: DirectoColors.secondary)),
      SizedBox(height: 14),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: 3, child: Container(padding: EdgeInsets.all(20),
          decoration: BoxDecoration(color: DirectoColors.card, borderRadius: BorderRadius.circular(16),
            border: Border.all(color: DirectoColors.border)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text("Chiffre d'affaires par heure",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600,
                  color: DirectoColors.ink))),
              Text(_selectedHour == null
                  ? 'Touchez une barre'
                  : '${_selectedHour}h–${_selectedHour! + 1}h · ${formatCents(hourly[_selectedHour!])}',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700,
                  color: _selectedHour == null
                      ? DirectoColors.faint : DirectoColors.charcoal,
                  fontFeatures: tabularFigures)),
            ]),
            SizedBox(height: 16),
            SizedBox(height: 176, child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(width: 58, child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final fraction in [1.0, 0.5, 0.0])
                  Text(formatCents((maxHour * fraction).round()),
                    style: TextStyle(fontSize: 10.5,
                      color: DirectoColors.faint,
                      fontFeatures: tabularFigures)),
                SizedBox(height: 18),
              ])),
              SizedBox(width: 10),
              Expanded(child: Stack(children: [
                Positioned.fill(bottom: 24, child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Divider(height: 1, color: DirectoColors.border),
                  ])),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (var h = 8; h < 24; h++)
                    Expanded(child: InkWell(
                      onTap: () => setState(() => _selectedHour = h),
                      borderRadius: BorderRadius.circular(6),
                      child: SizedBox(height: 176, child: Column(
                        mainAxisAlignment: MainAxisAlignment.end, children: [
                        Tooltip(
                          message: '${h}h–${h + 1}h · ${formatCents(hourly[h])}',
                          child: AnimatedContainer(
                            duration: DirectoMotion.duration(context, 200),
                            margin: EdgeInsets.symmetric(horizontal: 3),
                            height: hourly[h] == 0
                                ? 3 : 8 + 118 * hourly[h] / maxHour,
                            decoration: BoxDecoration(
                              color: hourly[h] == 0
                                  ? DirectoColors.panel
                                  : _selectedHour == h
                                      ? DirectoColors.charcoal
                                      : DirectoColors.terracotta,
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(5))))),
                        SizedBox(height: 6),
                        Text('${h}h', style: TextStyle(fontSize: 10.5,
                          fontWeight: _selectedHour == h
                              ? FontWeight.w800 : FontWeight.w500,
                          color: _selectedHour == h
                              ? DirectoColors.charcoal
                              : DirectoColors.faint)),
                      ])))),
                ]),
              ])),
            ])),
          ]))),
        SizedBox(width: 14),
        Expanded(flex: 2, child: Container(padding: EdgeInsets.all(20),
          decoration: BoxDecoration(color: DirectoColors.card, borderRadius: BorderRadius.circular(16),
            border: Border.all(color: DirectoColors.border)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Par plateforme', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DirectoColors.ink)),
            SizedBox(height: 14),
            for (final p in Provider.values) Builder(builder: (_) {
              final list = done.where((o) => o.provider == p).toList();
              final g = list.fold<int>(0, (s, o) => s + o.totalCents);
              final f = (g * (_feeRate[p] ?? 0)).round();
              return Padding(padding: EdgeInsets.only(bottom: 14), child: Row(children: [
                ProviderBadge(provider: p, size: 36), SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.label, style: TextStyle(fontWeight: FontWeight.w600, color: DirectoColors.ink)),
                  Text('${list.length} cmd · commission est. -${formatCents(f)}',
                    style: TextStyle(fontSize: 12.5, color: DirectoColors.secondary)),
                ])),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(formatCents(g), style: TextStyle(fontWeight: FontWeight.w700, color: DirectoColors.ink, fontFeatures: tabularFigures)),
                  Text('net est. ${formatCents(g - f)}', style: TextStyle(fontSize: 12.5, color: DirectoColors.secondary)),
                ]),
              ]));
            }),
            Divider(color: DirectoColors.border),
            Text('Par marque', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DirectoColors.ink)),
            SizedBox(height: 10),
            if (brands.isEmpty) Text('Aucune commande terminée aujourd\'hui.', style: TextStyle(color: DirectoColors.faint)),
            for (final e in brands.entries) Padding(padding: EdgeInsets.only(bottom: 8),
              child: Row(children: [Expanded(child: Text(e.key, style: TextStyle(color: DirectoColors.ink))),
                Text(formatCents(e.value), style: TextStyle(fontWeight: FontWeight.w600, color: DirectoColors.ink, fontFeatures: tabularFigures))])),
          ]))),
      ]),
      SizedBox(height: 14),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Container(padding: EdgeInsets.all(20),
          decoration: BoxDecoration(color: DirectoColors.card, borderRadius: BorderRadius.circular(16),
            border: Border.all(color: DirectoColors.border)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Meilleures ventes', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DirectoColors.ink)),
            SizedBox(height: 12),
            if (best.isEmpty) Text('Aucune vente terminée aujourd\'hui.', style: TextStyle(color: DirectoColors.faint)),
            for (final e in best.take(5)) Padding(padding: EdgeInsets.only(bottom: 8),
              child: Row(children: [Expanded(child: Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: DirectoColors.ink))),
                Text('${e.value}×', style: TextStyle(fontWeight: FontWeight.w700, color: DirectoColors.terracotta))])),
          ]))),
        SizedBox(width: 14),
        Expanded(child: Container(padding: EdgeInsets.all(20),
          decoration: BoxDecoration(color: DirectoColors.panel, borderRadius: BorderRadius.circular(16),
            border: Border.all(color: DirectoColors.border)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Récap à partager', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DirectoColors.ink)),
            SizedBox(height: 10),
            Text(text, style: TextStyle(fontSize: 14.5, height: 1.5, color: DirectoColors.secondary)),
            SizedBox(height: 16),
            FilledButton.icon(onPressed: () async {
                final ok = await BackgroundService.shareText(text);
                if (!context.mounted) return;
                if (!ok) showSnack(context, 'Partage non disponible ici.'); },
              icon: Icon(Icons.share_outlined), label: Text('Partager (WhatsApp)')),
          ]))),
      ]),
      SizedBox(height: 14),
      Text('Estimations basées sur les commandes reçues par Directo et des taux de commission indicatifs '
           '(Uber Eats 30 %, Deliveroo 25 %). Les versements confirmés restent ceux des plateformes.',
        style: TextStyle(fontSize: 12.5, color: DirectoColors.faint, height: 1.4)),
    ]);
  }
}
