
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../domain/order.dart';
import '../format.dart';
import '../print_flow.dart';
import '../widgets/directo_logo.dart';
import '../widgets/order_detail.dart';
import '../widgets/order_row.dart';
import '../widgets/provider_badge.dart';

enum _Stage { enCours, nouvelles, preparation, pretes, terminees, annulees }
extension on _Stage {
  String get label => switch (this) {
    _Stage.enCours => 'En cours', _Stage.nouvelles => 'Nouvelles',
    _Stage.preparation => 'Préparation', _Stage.pretes => 'Prêtes',
    _Stage.terminees => 'Terminées', _Stage.annulees => 'Annulées'};
  bool matches(KitchenOrder o) => switch (this) {
    _Stage.enCours => !o.status.isDone,
    _Stage.nouvelles => o.status == OrderStatus.nouvelle,
    _Stage.preparation => o.status == OrderStatus.preparation,
    _Stage.pretes => o.status == OrderStatus.prete,
    _Stage.terminees => o.status == OrderStatus.terminee,
    _Stage.annulees => o.status == OrderStatus.refusee};
  Color get color => switch (this) {
    _Stage.enCours => DirectoColors.charcoal,
    _Stage.nouvelles => DirectoColors.blue,
    _Stage.preparation => DirectoColors.amber,
    _Stage.pretes => DirectoColors.green,
    _Stage.terminees => DirectoColors.secondary,
    _Stage.annulees => DirectoColors.red};
}

/// Canonical kitchen urgency. Lower sorts first; receivedAt + id
/// are deterministic tie-breakers so polling never shuffles equals.
int orderUrgencyRank(KitchenOrder o, [DateTime? at]) {
  final now = at ?? DateTime.now();
  final overdue = o.status == OrderStatus.preparation &&
      o.promisedAt != null && o.promisedAt!.isBefore(now);
  if (overdue || o.courierLate ||
      (o.status == OrderStatus.nouvelle && o.elapsed.inMinutes >= 5)) return 0;
  if (o.status == OrderStatus.nouvelle) return 1;
  if (o.status == OrderStatus.prete) return 2;
  if (o.status == OrderStatus.preparation &&
      ((o.promisedAt != null && o.promisedAt!.difference(now).inMinutes <= 5) ||
       (o.courierEtaMinutes != null && o.courierEtaMinutes! <= 5))) return 3;
  if (o.status == OrderStatus.preparation) return 4;
  return 5;
}
int compareKitchenOrders(KitchenOrder a, KitchenOrder b) {
  final rank = orderUrgencyRank(a).compareTo(orderUrgencyRank(b));
  if (rank != 0) return rank;
  final promisedA = a.promisedAt, promisedB = b.promisedAt;
  if (promisedA != null && promisedB != null) {
    final p = promisedA.compareTo(promisedB);
    if (p != 0) return p;
  } else if (promisedA != null) return -1;
  else if (promisedB != null) return 1;
  final received = a.receivedAt.compareTo(b.receivedAt);
  return received != 0 ? received : a.id.compareTo(b.id);
}

class OrdersScreen extends ConsumerStatefulWidget {
  OrdersScreen({super.key});
  @override ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  Timer? _ticker;
  String _query = '';
  _Stage _stage = _Stage.enCours;
  final Set<String> _seenIncoming = {};
  bool _incomingOpen = false;
  bool _firstBuild = true;
  // Positions are frozen once shown; new orders append in urgency
  // order instead of moving cards under an employee's finger.
  final List<String> _stableIds = [];
  _Stage? _stableStage;

  @override void initState() {
    super.initState();
    _ticker = Timer.periodic(Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }
  @override void dispose() { _ticker?.cancel(); super.dispose(); }

  bool _matches(KitchenOrder o) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return [o.displayNumber, o.customerName, o.provider.label, o.brandName,
      for (final i in o.items) i.name].join(' ').toLowerCase().contains(q);
  }

  List<KitchenOrder> _stableSort(List<KitchenOrder> visible) {
    if (_stableStage != _stage) {
      _stableStage = _stage;
      _stableIds.clear();
    }
    final byId = {for (final o in visible) o.id: o};
    _stableIds.removeWhere((id) => !byId.containsKey(id));
    final fresh = visible.where((o) => !_stableIds.contains(o.id)).toList()
      ..sort(compareKitchenOrders);
    // A genuinely new order goes first; everything already on
    // screen keeps its relative position.
    final freshNew = fresh.where((o) => o.status == OrderStatus.nouvelle).map((o) => o.id);
    _stableIds.insertAll(0, freshNew);
    _stableIds.addAll(fresh.where((o) => o.status != OrderStatus.nouvelle).map((o) => o.id));
    return [for (final id in _stableIds) byId[id]!];
  }

  void _maybeIncoming(List<KitchenOrder> nouvelles) {
    if (_incomingOpen || nouvelles.isEmpty) return;
    if (ref.read(settingsProvider).autoAccept) {
      _seenIncoming.addAll(nouvelles.map((o) => o.id));
      return;
    }
    if (_firstBuild) {
      _firstBuild = false;
      // Oldest first: show the oldest, seed the rest as seen.
      for (final o in nouvelles.skip(1)) _seenIncoming.add(o.id);
    }
    final next = nouvelles.where((o) => !_seenIncoming.contains(o.id)).toList();
    if (next.isEmpty) return;
    _incomingOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) { _incomingOpen = false; return; }
      final order = next.first;
      _seenIncoming.add(order.id);
      await showGeneralDialog<void>(
        context: context, barrierDismissible: false,
        barrierLabel: 'Nouvelle commande',
        transitionDuration: DirectoMotion.duration(context, 220),
        pageBuilder: (_, __, ___) => _IncomingOrder(
          orderId: order.id, seenIds: Set.of(_seenIncoming)),
        transitionBuilder: (context, animation, _, child) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween(begin: 0.97, end: 1.0).animate(
              CurvedAnimation(parent: animation, curve: DirectoMotion.curve)),
            child: child)),
      );
      _incomingOpen = false;
      if (mounted) setState(() {});
    });
  }

  @override Widget build(BuildContext context) {
    final state = ref.watch(ordersProvider);
    final settings = ref.watch(settingsProvider);
    final kitchen = settings.kitchenMode;
    final cards = settings.ordersLayout != 'list';
    final compact = settings.ordersDensity == 'compact';
    final active = state.orders.where((o) => !o.isStale).toList();
    final nouvelles = active.where((o) =>
        o.status == OrderStatus.nouvelle && o.alertDue).toList()
      ..sort((a, b) => a.receivedAt.compareTo(b.receivedAt));
    _maybeIncoming(nouvelles);
    final visible = _stableSort(
        active.where(_stage.matches).where(_matches).toList());
    final scheduled = active.where((o) =>
        o.isScheduled && !o.status.isDone && !o.scheduledQuiet).toList();
    final pad = kitchen ? 16.0 : 24.0;

    return Stack(children: [
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: EdgeInsets.fromLTRB(pad, kitchen ? 10 : 16, pad, 10),
          child: Row(children: [
            if (kitchen) ...[
              DirectoLogo(height: 28), SizedBox(width: 14),
              Text('Mode cuisine', style: TextStyle(fontSize: 20,
                fontWeight: FontWeight.w700, color: DirectoColors.ink)),
              SizedBox(width: 16),
            ],
            Expanded(child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final s in _Stage.values) ...[
                  _StageTab(stage: s,
                    count: active.where(s.matches).length,
                    active: _stage == s,
                    onTap: () => setState(() => _stage = s)),
                  SizedBox(width: 8)],
              ]))),
            if (!kitchen) ...[
              SizedBox(width: 116, child: TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(hintText: 'Rechercher',
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12, vertical: 12)))),
              SizedBox(width: 8),
            ],
            _SegToggle(
              options: [('cards', Icons.grid_view_rounded, 'Cartes'),
                ('list', Icons.view_list_rounded, 'Liste')],
              selected: cards ? 'cards' : 'list',
              onChanged: (v) =>
                ref.read(settingsProvider.notifier).setOrdersLayout(v)),
            SizedBox(width: 8),
            _SegToggle(
              options: [('comfortable', Icons.view_agenda_outlined, 'Confortable'),
                ('compact', Icons.density_small, 'Compact')],
              selected: compact ? 'compact' : 'comfortable',
              onChanged: (v) =>
                ref.read(settingsProvider.notifier).setOrdersDensity(v)),
            SizedBox(width: 8),
            if (kitchen)
              FilledButton.icon(
                onPressed: () =>
                  ref.read(settingsProvider.notifier).setKitchenMode(false),
                icon: Icon(Icons.fullscreen_exit, size: 20),
                label: Text('Quitter'),
                style: FilledButton.styleFrom(
                  backgroundColor: DirectoColors.charcoal,
                  foregroundColor: Colors.white,
                  minimumSize: Size(48, 48)))
            else
              OutlinedButton.icon(
                onPressed: () =>
                  ref.read(settingsProvider.notifier).setKitchenMode(true),
                icon: Icon(Icons.soup_kitchen_outlined, size: 20),
                label: Text('Mode cuisine'),
                style: OutlinedButton.styleFrom(
                  minimumSize: Size(48, 48),
                  foregroundColor: DirectoColors.charcoal)),
            if (!kitchen)
              IconButton(tooltip: 'Actualiser', onPressed: () async {
                  _stableIds.clear();
                  await ref.read(ordersProvider.notifier).refreshOrders();
                  if (context.mounted) {
                    showSnack(context, 'Commandes actualisées.');
                  }
                },
                icon: Icon(Icons.refresh, color: DirectoColors.secondary)),
          ])),
        if (!kitchen)
          for (final o in scheduled) _ScheduledBanner(order: o),
        if (state.staleCount > 0 && _stage.index < 4 && !kitchen)
          Padding(padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(
              '${state.staleCount} ${state.staleCount > 1 ? 'anciennes commandes' : 'ancienne commande'} de plus de 6 h ${state.staleCount > 1 ? 'masquées' : 'masquée'}',
              style: TextStyle(fontSize: 12.5, color: DirectoColors.faint))),
        if (!settings.demoMode && state.error != null && state.orders.isNotEmpty)
          Container(color: DirectoColors.warnBg,
            padding: EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            child: Row(children: [
              Icon(Icons.sync_problem_outlined, color: DirectoColors.warnText),
              SizedBox(width: 10),
              Expanded(child: Text(
                'Connexion interrompue. Dernière synchronisation : ${state.lastSync == null ? 'jamais' : formatTime(state.lastSync!)}',
                style: TextStyle(fontWeight: FontWeight.w600,
                  color: DirectoColors.warnText))),
              TextButton(
                onPressed: () => ref.read(ordersProvider.notifier).refresh(),
                child: Text('Réessayer'))])),
        Expanded(child: AnimatedSwitcher(
          duration: DirectoMotion.duration(context, 200),
          switchInCurve: DirectoMotion.curve,
          child: (!settings.demoMode && state.lastSync == null &&
                  state.orders.isEmpty && state.error == null)
              ? _Skeleton(key: ValueKey('skeleton'))
              : visible.isEmpty
                  ? _Empty(key: ValueKey('empty-${_stage.name}'),
                      stage: _stage, searching: _query.isNotEmpty)
                  : cards
                      ? _CardGrid(key: ValueKey('cards-$compact-$kitchen'),
                          orders: visible, compact: compact, kitchen: kitchen)
                      : _CompactList(key: ValueKey('list'),
                          orders: visible, kitchen: kitchen),
        )),
      ]),
      if (settings.demoMode && !kitchen) Positioned(right: 24, bottom: 20,
        child: FloatingActionButton.extended(
          onPressed: () => ref.read(ordersProvider.notifier).addDemoOrder(),
          backgroundColor: DirectoColors.charcoal,
          foregroundColor: Colors.white,
          icon: Icon(Icons.add),
          label: Text('Commande démo',
            style: TextStyle(fontWeight: FontWeight.w600)))),
    ]);
  }
}


class _SegToggle extends StatelessWidget {
  _SegToggle({required this.options, required this.selected,
    required this.onChanged});
  final List<(String, IconData, String)> options;
  final String selected;
  final ValueChanged<String> onChanged;
  @override Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: DirectoColors.card,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: DirectoColors.border)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      for (final (value, icon, label) in options)
        Tooltip(message: label, child: Material(
          color: selected == value
              ? DirectoColors.charcoal : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          child: InkWell(
            onTap: () => onChanged(value),
            borderRadius: BorderRadius.circular(11),
            child: SizedBox(width: 48, height: 48,
              child: Icon(icon, size: 20,
                color: selected == value
                    ? Colors.white : DirectoColors.secondary))))),
    ]));
}

class _StageTab extends StatelessWidget {
  _StageTab({required this.stage, required this.count,
    required this.active, required this.onTap});
  final _Stage stage; final int count; final bool active;
  final VoidCallback onTap;
  @override Widget build(BuildContext context) => Material(
    color: active ? DirectoColors.charcoal : DirectoColors.card,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: DirectoMotion.duration(context, 180),
        height: 48, padding: EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? DirectoColors.charcoal : DirectoColors.border)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: stage == _Stage.enCours && !active
                ? DirectoColors.secondary : stage.color)),
          SizedBox(width: 8),
          Text(stage.label, style: TextStyle(fontSize: 14.5,
            fontWeight: FontWeight.w600,
            color: active ? Colors.white : DirectoColors.secondary)),
          SizedBox(width: 8),
          Text('$count', style: TextStyle(fontSize: 14,
            fontWeight: FontWeight.w700, fontFeatures: tabularFigures,
            color: active ? Colors.white : DirectoColors.ink)),
        ]))));
}

class _CardGrid extends StatelessWidget {
  _CardGrid({super.key, required this.orders,
    required this.compact, required this.kitchen});
  final List<KitchenOrder> orders;
  final bool compact; final bool kitchen;
  @override Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final cols = c.maxWidth >= 1600 ? 4
          : c.maxWidth >= 1050 ? 3
          : c.maxWidth >= 640 ? 2 : 1;
      final extent = kitchen ? (compact ? 330.0 : 356.0)
          : (compact ? 302.0 : 316.0);
      return GridView.builder(
        padding: EdgeInsets.fromLTRB(kitchen ? 16 : 24, 4,
          kitchen ? 16 : 24, kitchen ? 16 : 24),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols, crossAxisSpacing: 14,
          mainAxisSpacing: 14, mainAxisExtent: extent),
        itemCount: orders.length,
        itemBuilder: (_, i) => _Entrance(
          key: ValueKey('entrance-${orders[i].id}'),
          child: OrderCard(key: ValueKey(orders[i].id), order: orders[i],
            compact: compact, kitchen: kitchen)));
    });
}

class _Entrance extends StatefulWidget {
  _Entrance({super.key, required this.child});
  final Widget child;
  @override State<_Entrance> createState() => _EntranceState();
}
class _EntranceState extends State<_Entrance> {
  bool _shown = false;
  @override void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _shown = true);
    });
  }
  @override Widget build(BuildContext context) => AnimatedOpacity(
    opacity: _shown ? 1 : 0,
    duration: DirectoMotion.duration(context, 200),
    child: AnimatedSlide(
      offset: _shown ? Offset.zero : Offset(0, 0.015),
      duration: DirectoMotion.duration(context, 200),
      curve: DirectoMotion.curve, child: widget.child));
}

class _CompactList extends StatelessWidget {
  _CompactList({super.key, required this.orders, required this.kitchen});
  final List<KitchenOrder> orders; final bool kitchen;
  @override Widget build(BuildContext context) => ListView.builder(
    padding: EdgeInsets.fromLTRB(kitchen ? 16 : 24, 4,
      kitchen ? 16 : 24, kitchen ? 16 : 24),
    itemCount: orders.length,
    itemBuilder: (_, i) => Padding(padding: EdgeInsets.only(bottom: 8),
      child: Material(color: DirectoColors.card,
        borderRadius: BorderRadius.circular(12),
        child: Container(decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: DirectoColors.border)),
          child: OrderRow(key: ValueKey(orders[i].id), order: orders[i],
            kitchen: kitchen,
            onTap: () => showOrderDrawer(context, orders[i].id))))));
}

/// Kitchen card: warnings pinned, items expandable, one action.
class OrderCard extends ConsumerStatefulWidget {
  OrderCard({super.key, required this.order,
    this.compact = false, this.kitchen = false});
  final KitchenOrder order;
  final bool compact; final bool kitchen;
  @override ConsumerState<OrderCard> createState() => _OrderCardState();
}

class _OrderCardState extends ConsumerState<OrderCard> {
  bool _expanded = false;
  bool _busy = false;

  @override Widget build(BuildContext context) {
    final order = widget.order;
    final now = DateTime.now();
    final overdue = order.status == OrderStatus.preparation &&
        order.promisedAt != null && order.promisedAt!.isBefore(now);
    final accent = overdue || order.courierLate
        ? DirectoColors.red
        : switch (order.status) {
            OrderStatus.nouvelle => DirectoColors.blue,
            OrderStatus.preparation => DirectoColors.amber,
            OrderStatus.prete => DirectoColors.green,
            _ => DirectoColors.faint};
    final (timer, timerColor) = _timerLabel(order, now);
    var lineBudget = widget.kitchen ? 6 : (widget.compact ? 3 : 5);
    // Pinned allergy/note banner and courier row eat item space:
    // never let an item line clip under the expand control.
    if (order.hasAllergy) lineBudget -= 1;
    if (order.note?.trim().isNotEmpty ?? false) lineBudget -= 2;
    if (order.courierName != null || order.courierStatusLabel != null) {
      lineBudget -= 1;
    }
    if (lineBudget < 1) lineBudget = 1;
    var usedLines = 0;
    final shownItems = <OrderItem>[];
    for (final item in order.items) {
      final lines = 1 + item.modifiers.where((m) => !m.isWarning).length +
          ((item.instructions?.trim().isNotEmpty ?? false) ? 1 : 0);
      if (!_expanded && shownItems.isNotEmpty &&
          usedLines + lines > lineBudget) break;
      shownItems.add(item);
      usedLines += lines;
      if (!_expanded && usedLines >= lineBudget) break;
    }
    final hiddenItems = order.items.length - shownItems.length;
    final itemFont = widget.kitchen ? 17.5 : (widget.compact ? 14.5 : 15.5);

    return Material(color: DirectoColors.card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => showOrderDrawer(context, order.id),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: overdue || order.courierLate
                  ? DirectoColors.red : DirectoColors.border,
              width: overdue || order.courierLate ? 1.6 : 1)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(width: 6, decoration: BoxDecoration(color: accent,
              borderRadius: BorderRadius.horizontal(
                left: Radius.circular(16)))),
            Expanded(child: Padding(
              padding: EdgeInsets.all(widget.kitchen ? 16 : 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                Row(children: [
                  ProviderBadge(provider: order.provider,
                    size: widget.kitchen ? 44 : 38),
                  SizedBox(width: 10),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(order.displayNumber, style: TextStyle(
                      fontSize: widget.kitchen ? 30 : 25,
                      fontWeight: FontWeight.w700, letterSpacing: -0.5,
                      color: DirectoColors.ink,
                      fontFeatures: tabularFigures)),
                    Text([if (order.brandLabel.isNotEmpty) order.brandLabel,
                        order.customerName,
                        'reçue ${formatTime(order.receivedAt)}'].join(' · '),
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: DirectoColors.secondary)),
                  ])),
                  StatusPill(status: order.status)]),
                SizedBox(height: 6),
                Row(children: [
                  Icon(overdue || order.courierLate
                      ? Icons.warning_amber_rounded : Icons.timer_outlined,
                    size: 18, color: timerColor),
                  SizedBox(width: 6),
                  Expanded(child: Text(timer, maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: widget.kitchen ? 16.5 : 15,
                      fontWeight: FontWeight.w700, color: timerColor,
                      fontFeatures: tabularFigures))),
                  if (!widget.kitchen)
                    Text(formatCents(order.totalCents), style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700,
                      color: DirectoColors.ink,
                      fontFeatures: tabularFigures)),
                ]),
                if (order.courierName != null ||
                    order.courierStatusLabel != null) ...[
                  SizedBox(height: 3),
                  Row(children: [
                    Icon(Icons.delivery_dining, size: 18,
                      color: order.courierLate
                          ? DirectoColors.red : DirectoColors.secondary),
                    SizedBox(width: 6),
                    Expanded(child: Text(
                      [order.courierName ?? order.courierStatusLabel,
                       if (order.courierEtaMinutes != null)
                         'arrivée ~${order.courierEtaMinutes} min'].join(' · '),
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13.5,
                        fontWeight: order.courierLate
                            ? FontWeight.w700 : FontWeight.w500,
                        color: order.courierLate
                            ? DirectoColors.red : DirectoColors.secondary)))]),
                ],
                if (order.hasAllergy ||
                    (order.note?.trim().isNotEmpty ?? false)) ...[
                  SizedBox(height: 5),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: order.hasAllergy
                          ? Color(0xFFFEE2E2) : DirectoColors.warnBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: order.hasAllergy
                          ? DirectoColors.red : DirectoColors.warnBorder)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (order.hasAllergy)
                        Row(crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                          Icon(Icons.warning_amber_rounded, size: 18,
                            color: DirectoColors.red),
                          SizedBox(width: 8),
                          Expanded(child: Text(
                            order.allergyWarnings.join(' · '),
                            style: TextStyle(fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF991B1B), height: 1.25))),
                        ]),
                      if (order.note?.trim().isNotEmpty ?? false) ...[
                        if (order.hasAllergy) SizedBox(height: 4),
                        Row(crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                          Icon(Icons.sticky_note_2_outlined, size: 18,
                            color: DirectoColors.warnText),
                          SizedBox(width: 8),
                          Expanded(child: Text(order.note!.trim(),
                            style: TextStyle(fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: DirectoColors.warnText, height: 1.25))),
                        ]),
                      ],
                    ])),
                ],
                Divider(height: 10,
                  color: DirectoColors.border),
                Expanded(child: ListView(
                  physics: _expanded
                      ? ClampingScrollPhysics()
                      : NeverScrollableScrollPhysics(),
                  children: [
                    for (final item in shownItems)
                      _ItemLines(item: item, fontSize: itemFont),
                  ])),
                if (hiddenItems > 0 || _expanded)
                  SizedBox(height: 48, child: TextButton.icon(
                    onPressed: () => setState(() => _expanded = !_expanded),
                    icon: Icon(_expanded
                        ? Icons.expand_less : Icons.expand_more, size: 20),
                    label: Text(_expanded
                        ? 'Réduire'
                        : '+$hiddenItems article${hiddenItems > 1 ? 's' : ''} · Tout afficher'),
                    style: TextButton.styleFrom(
                      foregroundColor: DirectoColors.charcoal,
                      textStyle: TextStyle(fontSize: 14,
                        fontWeight: FontWeight.w700)))),
                SizedBox(height: 6),
                _PrimaryAction(order: order, busy: _busy,
                  onBusy: (v) { if (mounted) setState(() => _busy = v); }),
              ]))),
          ]))));
  }

  (String, Color) _timerLabel(KitchenOrder o, DateTime now) {
    return switch (o.status) {
      OrderStatus.nouvelle => (
          o.elapsed.inMinutes <= 0
              ? 'À accepter · à l’instant'
              : 'En attente depuis ${o.elapsed.inMinutes} min',
          o.elapsed.inMinutes >= 5
              ? DirectoColors.red : DirectoColors.blue),
      OrderStatus.preparation => o.promisedAt == null
          ? ('En préparation · reçue il y a ${o.elapsed.inMinutes} min',
              DirectoColors.amber)
          : o.promisedAt!.isBefore(now)
              ? ('En retard de ${now.difference(o.promisedAt!).inMinutes} min · promise ${formatTime(o.promisedAt!)}',
                  DirectoColors.red)
              : ('Prête dans ${o.promisedAt!.difference(now).inMinutes} min · pour ${formatTime(o.promisedAt!)}',
                  DirectoColors.amber),
      OrderStatus.prete => (
          o.courierLate
              ? 'Prête ${o.readyWaitMinutes} min · livreur en retard'
              : 'Prête depuis ${o.readyWaitMinutes} min',
          o.courierLate ? DirectoColors.red : DirectoColors.green),
      _ => ('Reçue à ${formatTime(o.receivedAt)}', DirectoColors.secondary),
    };
  }
}

class _WarningBanner extends StatelessWidget {
  _WarningBanner({required this.icon, required this.text,
    required this.bg, required this.border, required this.fg});
  final IconData icon; final String text;
  final Color bg; final Color border; final Color fg;
  @override Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10),
      border: Border.all(color: border)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 18, color: fg), SizedBox(width: 8),
      Expanded(child: Text(text, style: TextStyle(fontSize: 14,
        fontWeight: FontWeight.w700, color: fg, height: 1.3))),
    ]));
}

class _ItemLines extends StatelessWidget {
  _ItemLines({required this.item, required this.fontSize});
  final OrderItem item; final double fontSize;
  @override Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: 5),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 32, alignment: Alignment.center,
          padding: EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(color: DirectoColors.panel,
            borderRadius: BorderRadius.circular(8)),
          child: Text('${item.quantity}×', style: TextStyle(
            fontSize: fontSize - 1, fontWeight: FontWeight.w700,
            color: DirectoColors.ink, fontFeatures: tabularFigures))),
        SizedBox(width: 10),
        Expanded(child: Text(item.name, style: TextStyle(
          fontSize: fontSize, fontWeight: FontWeight.w600,
          color: DirectoColors.ink, height: 1.25))),
      ]),
      for (final m in item.modifiers.where((m) => !m.isWarning))
        Padding(padding: EdgeInsets.only(left: 42, top: 1),
          child: Text('— ${m.name}', style: TextStyle(
            fontSize: fontSize - 2,
            fontWeight: m.isWarning ? FontWeight.w700 : FontWeight.w500,
            color: m.isWarning
                ? DirectoColors.red : DirectoColors.secondary))),
      if (item.instructions?.trim().isNotEmpty ?? false)
        Padding(padding: EdgeInsets.only(left: 42, top: 1),
          child: Text(item.instructions!.trim(), style: TextStyle(
            fontSize: fontSize - 2, fontStyle: FontStyle.italic,
            fontWeight: FontWeight.w600, color: DirectoColors.warnText))),
    ]));
}

class _PrimaryAction extends ConsumerWidget {
  _PrimaryAction({required this.order, required this.busy,
    required this.onBusy});
  final KitchenOrder order; final bool busy;
  final ValueChanged<bool> onBusy;
  @override Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(ordersProvider.notifier);
    final settings = ref.watch(settingsProvider);
    final stale = ref.watch(ordersProvider).stale;
    final (label, icon, color, action) = switch (order.status) {
      OrderStatus.nouvelle => (
          'Accepter · ${settings.prepMinutes} min', Icons.check,
          DirectoColors.green,
          () => notifier.accept(order.id, settings.prepMinutes)),
      OrderStatus.preparation => (
          'Marquer prête', Icons.done_all, DirectoColors.charcoal,
          () => notifier.markReady(order.id)),
      OrderStatus.prete => (
          'Remise au livreur', Icons.delivery_dining,
          DirectoColors.charcoal,
          () => notifier.markHandoff(order.id)),
      _ => ('Voir le détail', Icons.open_in_new,
          DirectoColors.charcoal,
          () async => showOrderDrawer(context, order.id)),
    };
    return SizedBox(height: 52, child: FilledButton.icon(
      onPressed: (busy || (stale && order.status != OrderStatus.terminee && order.status != OrderStatus.refusee)) ? null : () async {
        onBusy(true);
        try { await action(); } finally { onBusy(false); }
      },
      icon: busy
          ? SizedBox(width: 20, height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5,
                color: Colors.white))
          : Icon(icon, size: 20),
      label: Text(label),
      style: FilledButton.styleFrom(backgroundColor: color,
        foregroundColor: Colors.white,
        disabledBackgroundColor: color.withValues(alpha: 0.55),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12)))));
  }
}

/// Incoming takeover; queue-safe, warnings pinned, busy-guarded.
class _IncomingOrder extends ConsumerStatefulWidget {
  _IncomingOrder({required this.orderId, required this.seenIds});
  final String orderId; final Set<String> seenIds;
  @override ConsumerState<_IncomingOrder> createState() => _IncomingOrderState();
}
class _IncomingOrderState extends ConsumerState<_IncomingOrder> {
  int? _prep; bool _closed = false; bool _busy = false;
  Timer? _ticker;
  @override void initState() {
    super.initState();
    _ticker = Timer.periodic(Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }
  @override void dispose() { _ticker?.cancel(); super.dispose(); }
  void _close() {
    if (_closed || !mounted) return;
    _closed = true;
    Navigator.of(context).pop();
  }

  @override Widget build(BuildContext context) {
    final orders = ref.watch(ordersProvider).orders;
    final settings = ref.watch(settingsProvider);
    KitchenOrder? order;
    for (final o in orders) if (o.id == widget.orderId) order = o;
    if (order == null || order.status != OrderStatus.nouvelle) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _close());
      return SizedBox.shrink();
    }
    _prep ??= settings.prepMinutes;
    final o = order;
    final moreCount = orders.where((x) =>
        x.status == OrderStatus.nouvelle && x.alertDue &&
        x.id != o.id && !widget.seenIds.contains(x.id)).length;
    final waited = o.elapsed;
    final waitedLabel = waited.inMinutes > 0
        ? '${waited.inMinutes} min ${waited.inSeconds % 60} s'
        : '${waited.inSeconds} s';
    return Dialog(insetPadding: EdgeInsets.all(32), child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 780, maxHeight: 760),
      child: Padding(padding: EdgeInsets.all(28), child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(color: DirectoColors.blue,
              borderRadius: BorderRadius.circular(10)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.notifications_active, size: 18, color: Colors.white),
              SizedBox(width: 8),
              Text('NOUVELLE COMMANDE', style: TextStyle(color: Colors.white,
                fontWeight: FontWeight.w700, letterSpacing: 0.6))])),
          SizedBox(width: 12),
          Text('En attente depuis $waitedLabel', style: TextStyle(
            fontWeight: FontWeight.w700,
            color: waited.inMinutes >= 3
                ? DirectoColors.red : DirectoColors.secondary,
            fontFeatures: tabularFigures)),
          Spacer(),
          if (moreCount > 0)
            Text('+$moreCount autre${moreCount > 1 ? 's' : ''} en attente',
              style: TextStyle(fontWeight: FontWeight.w700,
                color: DirectoColors.red)),
        ]),
        SizedBox(height: 20),
        Row(children: [
          ProviderBadge(provider: o.provider, size: 52), SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            Text(o.displayNumber, style: TextStyle(fontSize: 40,
              fontWeight: FontWeight.w700, letterSpacing: -1,
              color: DirectoColors.ink)),
            Text([o.provider.label,
                  if (o.brandLabel.isNotEmpty) o.brandLabel,
                  o.customerName].join(' · '),
              style: TextStyle(fontSize: 16, color: DirectoColors.secondary)),
          ])),
          if (!settings.kitchenMode)
            Text(formatCents(o.totalCents), style: TextStyle(fontSize: 24,
              fontWeight: FontWeight.w700, color: DirectoColors.ink)),
        ]),
        if (o.hasAllergy) ...[
          SizedBox(height: 14),
          _WarningBanner(icon: Icons.warning_amber_rounded,
            text: o.allergyWarnings.join(' · '),
            bg: Color(0xFFFEE2E2), border: DirectoColors.red,
            fg: Color(0xFF991B1B)),
        ],
        if (o.note?.trim().isNotEmpty ?? false) ...[
          SizedBox(height: 10),
          _WarningBanner(icon: Icons.sticky_note_2_outlined,
            text: o.note!.trim(), bg: DirectoColors.warnBg,
            border: DirectoColors.warnBorder, fg: DirectoColors.warnText),
        ],
        Divider(height: 28, color: DirectoColors.border),
        Flexible(child: ListView(shrinkWrap: true, children: [
          for (final item in o.items)
            _ItemLines(item: item, fontSize: 19),
        ])),
        SizedBox(height: 14),
        Text('Temps de préparation', style: TextStyle(fontSize: 13,
          fontWeight: FontWeight.w700, letterSpacing: 0.6,
          color: DirectoColors.faint)),
        SizedBox(height: 8),
        Row(children: [for (final m in [5, 10, 15, 20, 30]) ...[
          Expanded(child: ChoiceChip(
            label: Center(child: Text('$m min')), selected: _prep == m,
            onSelected: _busy ? null : (_) => setState(() => _prep = m),
            showCheckmark: false,
            labelStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w700,
              color: _prep == m ? Colors.white : DirectoColors.ink),
            selectedColor: DirectoColors.terracotta,
            backgroundColor: DirectoColors.panel,
            side: BorderSide(color: DirectoColors.border),
            padding: EdgeInsets.symmetric(vertical: 12))),
          if (m != 30) SizedBox(width: 8)]]),
        SizedBox(height: 18),
        Row(children: [
          SizedBox(height: 64, width: 180, child: OutlinedButton(
            onPressed: (_busy || ref.watch(ordersProvider).stale) ? null : () async {
              final ok = await showDialog<bool>(context: context,
                builder: (_) => AlertDialog(
                  title: Text('Refuser ${o.displayNumber} ?'),
                  content: Text('Le client et ${o.provider.label} seront informés. Cette action est définitive.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context, false),
                      child: Text('Retour')),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: DirectoColors.red),
                      onPressed: () => Navigator.pop(context, true),
                      child: Text('Refuser'))]));
              if (ok == true && context.mounted) {
                setState(() => _busy = true);
                await ref.read(ordersProvider.notifier)
                    .reject(o.id, 'Trop de commandes');
                if (context.mounted) _close();
              }
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: DirectoColors.red,
              side: BorderSide(color: DirectoColors.red)),
            child: Text('Refuser', style: TextStyle(fontSize: 17,
              fontWeight: FontWeight.w700)))),
          SizedBox(width: 16),
          Expanded(child: SizedBox(height: 64, child: FilledButton.icon(
            onPressed: (_busy || ref.watch(ordersProvider).stale) ? null : () async {
              setState(() => _busy = true);
              await ref.read(ordersProvider.notifier).accept(o.id, _prep!);
              if (context.mounted) _close();
            },
            icon: _busy
                ? SizedBox(width: 22, height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5,
                      color: Colors.white))
                : Icon(Icons.check, size: 24),
            label: Text('Accepter · $_prep min', style: TextStyle(
              fontSize: 19, fontWeight: FontWeight.w700)),
            style: FilledButton.styleFrom(
              backgroundColor: DirectoColors.green,
              foregroundColor: Colors.white,
              disabledBackgroundColor:
                  DirectoColors.green.withValues(alpha: 0.55))))),
        ]),
        SizedBox(height: 4),
        TextButton(onPressed: _busy ? null : _close,
          style: TextButton.styleFrom(
            foregroundColor: DirectoColors.secondary,
            minimumSize: Size(48, 48)),
          child: Text('Voir plus tard')),
      ]))));
  }
}

class _Empty extends StatelessWidget {
  _Empty({super.key, required this.stage, required this.searching});
  final _Stage stage; final bool searching;
  @override Widget build(BuildContext context) => Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(searching ? Icons.search_off : Icons.check_circle_outline,
        size: 52, color: DirectoColors.faint),
      SizedBox(height: 16),
      Text(searching ? 'Aucun résultat' : 'Aucune commande · ${stage.label}',
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600,
          color: DirectoColors.secondary)),
      SizedBox(height: 6),
      Text('Les commandes Uber Eats et Deliveroo apparaîtront ici automatiquement.',
        style: TextStyle(fontSize: 15, color: DirectoColors.faint)),
    ]));
}

class _ScheduledBanner extends StatelessWidget {
  _ScheduledBanner({required this.order});
  final KitchenOrder order;
  @override Widget build(BuildContext context) {
    final diff = order.scheduledFor!.difference(DateTime.now()).inMinutes;
    return Material(color: DirectoColors.warnBg, child: InkWell(
      onTap: () => showOrderDrawer(context, order.id),
      child: Padding(padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Row(children: [
          Icon(Icons.schedule, color: DirectoColors.warnText),
          SizedBox(width: 10),
          Expanded(child: Text(
            'Programmée ${order.displayNumber} · ${order.customerName} — ${diff <= 0 ? 'à préparer maintenant' : 'à préparer dans $diff min'} (pour ${formatTime(order.scheduledFor!)})',
            style: TextStyle(fontWeight: FontWeight.w600,
              color: DirectoColors.warnText))),
          Icon(Icons.chevron_right, color: DirectoColors.warnText)]))));
  }
}

class _Skeleton extends StatefulWidget {
  _Skeleton({super.key});
  @override State<_Skeleton> createState() => _SkeletonState();
}
class _SkeletonState extends State<_Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  @override void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this,
      duration: Duration(milliseconds: 900))..repeat(reverse: true);
  }
  @override void dispose() { _pulse.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(animation: _pulse, builder: (_, __) =>
      Opacity(opacity: reduced ? 1 : 0.55 + _pulse.value * 0.45,
        child: GridView.builder(
          padding: EdgeInsets.all(24), itemCount: 6,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3, crossAxisSpacing: 16,
            mainAxisSpacing: 16, mainAxisExtent: 300),
          itemBuilder: (_, __) => Container(decoration: BoxDecoration(
            color: DirectoColors.panel,
            borderRadius: BorderRadius.circular(16))))));
  }
}
