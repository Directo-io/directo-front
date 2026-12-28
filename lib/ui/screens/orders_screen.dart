import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../domain/order.dart';
import '../format.dart';
import '../print_flow.dart';
import '../widgets/order_detail.dart';
import '../widgets/order_row.dart';
import '../widgets/provider_badge.dart';

enum _Stage { nouvelles, preparation, pretes, terminees, annulees }
extension on _Stage {
  String get label => switch (this) {
    _Stage.nouvelles => 'Nouvelles', _Stage.preparation => 'En préparation',
    _Stage.pretes => 'Prêtes', _Stage.terminees => 'Terminées', _Stage.annulees => 'Annulées'};
  bool matches(KitchenOrder o) => switch (this) {
    _Stage.nouvelles => o.status == OrderStatus.nouvelle,
    _Stage.preparation => o.status == OrderStatus.preparation,
    _Stage.pretes => o.status == OrderStatus.prete,
    _Stage.terminees => o.status == OrderStatus.terminee,
    _Stage.annulees => o.status == OrderStatus.refusee};
  Color get color => switch (this) {
    _Stage.nouvelles => DirectoColors.blue, _Stage.preparation => DirectoColors.amber,
    _Stage.pretes => DirectoColors.green, _Stage.terminees => DirectoColors.secondary,
    _Stage.annulees => DirectoColors.red};
}

class OrdersScreen extends ConsumerStatefulWidget {
  OrdersScreen({super.key});
  @override ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  Timer? _ticker; String _query = ''; _Stage _stage = _Stage.nouvelles;
  final Set<String> _seenIncoming = {}; bool _incomingOpen = false; bool _firstBuild = true;
  @override void initState() { super.initState();
    _ticker = Timer.periodic(Duration(seconds: 15), (_) { if (mounted) setState(() {}); }); }
  @override void dispose() { _ticker?.cancel(); super.dispose(); }

  bool _matches(KitchenOrder o) {
    final q = _query.trim().toLowerCase(); if (q.isEmpty) return true;
    return [o.displayNumber, o.customerName, o.provider.label, o.brandName,
      for (final i in o.items) i.name].join(' ').toLowerCase().contains(q);
  }

  void _maybeIncoming(List<KitchenOrder> nouvelles) {
    if (_incomingOpen || nouvelles.isEmpty) return;
    if (ref.read(settingsProvider).autoAccept) {
      _seenIncoming.addAll(nouvelles.map((o) => o.id)); return; }
    // First data build (not the empty loading build): seed existing
    // as seen except newest, so launch shows one takeover, not a
    // queue of stale orders.
    if (_firstBuild) { _firstBuild = false;
      for (final o in nouvelles.skip(1)) _seenIncoming.add(o.id); }
    final next = nouvelles.where((o) => !_seenIncoming.contains(o.id)).toList();
    if (next.isEmpty) return;
    _incomingOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) { _incomingOpen = false; return; }
      final order = next.first; _seenIncoming.add(order.id);
      await showDialog<void>(context: context, barrierDismissible: false,
        builder: (_) => _IncomingOrder(orderId: order.id, moreCount: next.length - 1));
      _incomingOpen = false;
      if (mounted) setState(() {});
    });
  }

  @override Widget build(BuildContext context) {
    final state = ref.watch(ordersProvider);
    final settings = ref.watch(settingsProvider);
    final cards = settings.ordersLayout != 'list';
    final active = state.orders.where((o) => !o.isStale).toList();
    final nouvelles = active.where(_Stage.nouvelles.matches).where((o) => o.alertDue).toList()
      ..sort((a, b) => a.receivedAt.compareTo(b.receivedAt));
    _maybeIncoming(nouvelles);
    var visible = active.where(_stage.matches).where(_matches).toList();
    // Kitchen priority: overdue first, then promise deadline, then age.
    visible.sort((a, b) {
      int rank(KitchenOrder o) => (o.promisedAt != null && o.promisedAt!.isBefore(DateTime.now())) ? 0 : 1;
      if (rank(a) != rank(b)) return rank(a) - rank(b);
      final pa = a.promisedAt, pb = b.promisedAt;
      if (pa != null && pb != null) return pa.compareTo(pb);
      return a.receivedAt.compareTo(b.receivedAt);
    });
    final scheduled = active.where((o) => o.isScheduled && !o.status.isDone && !o.scheduledQuiet).toList();
    return Stack(children: [
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: EdgeInsets.fromLTRB(24, 16, 24, 12), child: Row(children: [
          Text('Commandes', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: DirectoColors.ink)),
          SizedBox(width: 16),
          Expanded(child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
            for (final s in _Stage.values) ...[
              _StageTab(stage: s, count: active.where(s.matches).length, active: _stage == s,
                onTap: () => setState(() => _stage = s)), SizedBox(width: 8)],
          ]))),
          SizedBox(width: 172, child: TextField(onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(hintText: 'Rechercher…', prefixIcon: Icon(Icons.search, size: 20, color: DirectoColors.faint),
              isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12)))),
          SizedBox(width: 8),
          SegmentedButton<String>(segments: [
              ButtonSegment(value: 'cards', icon: Icon(Icons.grid_view_rounded, size: 19), tooltip: 'Cartes cuisine'),
              ButtonSegment(value: 'list', icon: Icon(Icons.view_list_rounded, size: 19), tooltip: 'Liste compacte')],
            selected: {cards ? 'cards' : 'list'}, showSelectedIcon: false,
            onSelectionChanged: (v) => ref.read(settingsProvider.notifier).setOrdersLayout(v.first),
            style: SegmentedButton.styleFrom(minimumSize: Size(48, 48))),
          SizedBox(width: 8),
          IconButton(tooltip: 'Actualiser', onPressed: () async {
              await ref.read(ordersProvider.notifier).refreshOrders();
              if (context.mounted) showSnack(context, 'Commandes actualisées.'); },
            icon: Icon(Icons.refresh, color: DirectoColors.secondary)),
        ])),
        for (final o in scheduled) _ScheduledBanner(order: o),
        if (state.staleCount > 0 && _stage.index < 3)
          Padding(padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text('${state.staleCount} ancienne(s) commande(s) de plus de 6 h masquée(s)',
              style: TextStyle(fontSize: 12.5, color: DirectoColors.faint))),
        if (!settings.demoMode && state.error != null && state.orders.isNotEmpty)
          Container(color: DirectoColors.warnBg, padding: EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            child: Row(children: [Icon(Icons.sync_problem_outlined, color: DirectoColors.warnText),
              SizedBox(width: 10), Expanded(child: Text(
                'Connexion interrompue. Dernière synchronisation : ${state.lastSync == null ? 'jamais' : formatTime(state.lastSync!)}',
                style: TextStyle(fontWeight: FontWeight.w600, color: DirectoColors.warnText))),
              TextButton(onPressed: () => ref.read(ordersProvider.notifier).refresh(), child: Text('Réessayer'))])),
        Expanded(child: (!settings.demoMode && state.lastSync == null && state.orders.isEmpty && state.error == null)
          ? _Skeleton()
          : visible.isEmpty ? _Empty(stage: _stage, searching: _query.isNotEmpty)
          : cards ? _CardGrid(orders: visible) : _CompactList(orders: visible)),
      ]),
      if (settings.demoMode) Positioned(right: 24, bottom: 20,
        child: FloatingActionButton.extended(onPressed: () => ref.read(ordersProvider.notifier).addDemoOrder(),
          backgroundColor: DirectoColors.ink, foregroundColor: DirectoColors.bg,
          icon: Icon(Icons.add), label: Text('Commande démo', style: TextStyle(fontWeight: FontWeight.w600)))),
    ]);
  }
}

class _StageTab extends StatelessWidget {
  _StageTab({required this.stage, required this.count, required this.active, required this.onTap});
  final _Stage stage; final int count; final bool active; final VoidCallback onTap;
  @override Widget build(BuildContext context) => Material(
    color: active ? DirectoColors.ink : DirectoColors.card, borderRadius: BorderRadius.circular(12),
    child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(12),
      child: Container(height: 48, padding: EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12),
          border: Border.all(color: active ? DirectoColors.ink : DirectoColors.border)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: stage.color)),
          SizedBox(width: 8),
          Text(stage.label, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600,
            color: active ? DirectoColors.bg : DirectoColors.secondary)),
          SizedBox(width: 8),
          Text('$count', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, fontFeatures: tabularFigures,
            color: active ? DirectoColors.bg : DirectoColors.ink)),
        ]))));
}

class _CardGrid extends StatelessWidget {
  _CardGrid({required this.orders}); final List<KitchenOrder> orders;
  @override Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
    final cols = c.maxWidth >= 1500 ? 4 : c.maxWidth >= 1050 ? 3 : c.maxWidth >= 680 ? 2 : 1;
    return GridView.builder(padding: EdgeInsets.fromLTRB(24, 4, 24, 24),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols,
        crossAxisSpacing: 16, mainAxisSpacing: 16, mainAxisExtent: 300),
      itemCount: orders.length,
      itemBuilder: (_, i) => OrderCard(key: ValueKey(orders[i].id), order: orders[i]));
  });
}

class _CompactList extends StatelessWidget {
  _CompactList({required this.orders}); final List<KitchenOrder> orders;
  @override Widget build(BuildContext context) => ListView.builder(
    padding: EdgeInsets.fromLTRB(24, 4, 24, 24), itemCount: orders.length,
    itemBuilder: (_, i) => Padding(padding: EdgeInsets.only(bottom: 8),
      child: Material(color: DirectoColors.card, borderRadius: BorderRadius.circular(12),
        child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(12),
          border: Border.all(color: DirectoColors.border)),
          child: OrderRow(key: ValueKey(orders[i].id), order: orders[i],
            onTap: () => showOrderDrawer(context, orders[i].id))))));
}

/// Kitchen card: readable at distance, one primary action.
class OrderCard extends ConsumerWidget {
  OrderCard({super.key, required this.order}); final KitchenOrder order;
  @override Widget build(BuildContext context, WidgetRef ref) {
    final overdue = order.promisedAt != null && order.status == OrderStatus.preparation &&
        order.promisedAt!.isBefore(DateTime.now());
    final accent = overdue ? DirectoColors.red : switch (order.status) {
      OrderStatus.nouvelle => DirectoColors.blue, OrderStatus.preparation => DirectoColors.amber,
      OrderStatus.prete => DirectoColors.green, _ => DirectoColors.faint};
    final (timer, _) = ageLabelFor(order);
    return Material(color: DirectoColors.card, borderRadius: BorderRadius.circular(16),
      child: InkWell(onTap: () => showOrderDrawer(context, order.id), borderRadius: BorderRadius.circular(16),
        child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(16),
            border: Border.all(color: overdue ? DirectoColors.red : DirectoColors.border, width: overdue ? 1.6 : 1)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(width: 6, decoration: BoxDecoration(color: accent,
              borderRadius: BorderRadius.horizontal(left: Radius.circular(16)))),
            Expanded(child: Padding(padding: EdgeInsets.all(16), child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [ProviderBadge(provider: order.provider, size: 38), SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(order.displayNumber, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700,
                    letterSpacing: -0.5, color: DirectoColors.ink, fontFeatures: tabularFigures)),
                  Text([if (order.brandLabel.isNotEmpty) order.brandLabel, order.customerName].join(' · '),
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: DirectoColors.secondary)),
                ])),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  StatusPill(status: order.status),
                  SizedBox(height: 6),
                  Text(formatTime(order.receivedAt), style: TextStyle(fontSize: 12.5, color: DirectoColors.faint, fontFeatures: tabularFigures)),
                ])]),
              SizedBox(height: 10),
              Row(children: [
                Icon(overdue ? Icons.warning_amber_rounded : Icons.timer_outlined, size: 18, color: accent),
                SizedBox(width: 6),
                Expanded(child: Text(overdue ? 'En retard ${DateTime.now().difference(order.promisedAt!).inMinutes} min' : timer.replaceFirst('• ', ''),
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: accent, fontFeatures: tabularFigures))),
                Text(formatCents(order.totalCents), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700,
                  color: DirectoColors.ink, fontFeatures: tabularFigures)),
              ]),
              if (order.courierName != null || order.courierStatusLabel != null) ...[
                SizedBox(height: 6),
                Row(children: [Icon(Icons.delivery_dining, size: 18, color: DirectoColors.secondary), SizedBox(width: 6),
                  Expanded(child: Text([order.courierName ?? order.courierStatusLabel,
                    if (order.courierEtaMinutes != null) 'arrivée ~${order.courierEtaMinutes} min'].join(' · '),
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13.5, color: DirectoColors.secondary)))]),
              ],
              Divider(height: 20, color: DirectoColors.border),
              Expanded(child: ListView(children: [
                for (final item in order.items) Padding(padding: EdgeInsets.only(bottom: 4),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(width: 30, alignment: Alignment.center, padding: EdgeInsets.symmetric(vertical: 2),
                        decoration: BoxDecoration(color: DirectoColors.panel, borderRadius: BorderRadius.circular(8)),
                        child: Text('${item.quantity}×', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: DirectoColors.ink))),
                      SizedBox(width: 10),
                      Expanded(child: Text(item.name, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: DirectoColors.ink))),
                    ]),
                    for (final m in item.modifiers) Padding(padding: EdgeInsets.only(left: 40, top: 1),
                      child: Text('— ${m.name}', style: TextStyle(fontSize: 13.5,
                        fontWeight: m.isWarning ? FontWeight.w700 : FontWeight.w500,
                        color: m.isWarning ? DirectoColors.red : DirectoColors.secondary))),
                    if (item.instructions?.trim().isNotEmpty ?? false)
                      Padding(padding: EdgeInsets.only(left: 40, top: 1),
                        child: Text(item.instructions!, style: TextStyle(fontSize: 13.5, fontStyle: FontStyle.italic, color: DirectoColors.amber))),
                  ])),
                if (order.note?.trim().isNotEmpty ?? false)
                  Container(margin: EdgeInsets.only(top: 6), padding: EdgeInsets.all(10),
                    decoration: BoxDecoration(color: DirectoColors.warnBg, borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: DirectoColors.warnBorder)),
                    child: Row(children: [Icon(Icons.sticky_note_2_outlined, size: 18, color: DirectoColors.warnText),
                      SizedBox(width: 8), Expanded(child: Text(order.note!,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: DirectoColors.warnText)))])),
              ])),
              SizedBox(height: 12),
              _PrimaryAction(order: order),
            ]))),
          ]))));
  }
}

class _PrimaryAction extends ConsumerWidget {
  _PrimaryAction({required this.order}); final KitchenOrder order;
  @override Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(ordersProvider.notifier);
    final settings = ref.watch(settingsProvider);
    final (label, icon, color, action) = switch (order.status) {
      OrderStatus.nouvelle => ('Accepter · ${settings.prepMinutes} min', Icons.check, DirectoColors.blue,
        () => notifier.accept(order.id, settings.prepMinutes)),
      OrderStatus.preparation => ('Marquer prête', Icons.done_all, DirectoColors.green,
        () => notifier.markReady(order.id)),
      OrderStatus.prete => ('Remise au livreur', Icons.delivery_dining, DirectoColors.ink,
        () => notifier.markHandoff(order.id)),
      _ => ('Voir le détail', Icons.open_in_new, DirectoColors.secondary,
        () async => showOrderDrawer(context, order.id)),
    };
    return SizedBox(height: 54, child: FilledButton.icon(onPressed: () async { await action(); },
      icon: Icon(icon, size: 20), label: Text(label),
      style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))));
  }
}

/// Premium incoming takeover; queue-safe (one at a time, +N badge).
class _IncomingOrder extends ConsumerStatefulWidget {
  _IncomingOrder({required this.orderId, required this.moreCount});
  final String orderId; final int moreCount;
  @override ConsumerState<_IncomingOrder> createState() => _IncomingOrderState();
}
class _IncomingOrderState extends ConsumerState<_IncomingOrder> {
  int? _prep; bool _closed = false;
  // Single-close guard: accepting updates the order, which triggers
  // the auto-close below; without this the explicit pop after accept
  // would pop the home route and blank the tablet.
  void _close() { if (_closed || !mounted) return; _closed = true;
    Navigator.of(context).pop(); }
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
    return Dialog(insetPadding: EdgeInsets.all(32), child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 760, maxHeight: 720),
      child: Padding(padding: EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [Container(padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(color: DirectoColors.blue, borderRadius: BorderRadius.circular(10)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.notifications_active, size: 18, color: Colors.white), SizedBox(width: 8),
              Text('NOUVELLE COMMANDE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, letterSpacing: 0.6))])),
          Spacer(),
          if (widget.moreCount > 0) Text('+${widget.moreCount} autre(s) en attente',
            style: TextStyle(fontWeight: FontWeight.w700, color: DirectoColors.red)),
        ]),
        SizedBox(height: 20),
        Row(children: [ProviderBadge(provider: o.provider, size: 52), SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(o.displayNumber, style: TextStyle(fontSize: 40, fontWeight: FontWeight.w700, letterSpacing: -1, color: DirectoColors.ink)),
            Text([o.provider.label, if (o.brandLabel.isNotEmpty) o.brandLabel, o.customerName].join(' · '),
              style: TextStyle(fontSize: 16, color: DirectoColors.secondary)),
          ])),
          Text(formatCents(o.totalCents), style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: DirectoColors.ink)),
        ]),
        Divider(height: 32, color: DirectoColors.border),
        Flexible(child: ListView(shrinkWrap: true, children: [
          for (final item in o.items) Padding(padding: EdgeInsets.only(bottom: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${item.quantity}×  ${item.name}', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: DirectoColors.ink)),
              for (final m in item.modifiers) Padding(padding: EdgeInsets.only(left: 36, top: 2),
                child: Text('— ${m.name}', style: TextStyle(fontSize: 15,
                  fontWeight: m.isWarning ? FontWeight.w700 : FontWeight.w500,
                  color: m.isWarning ? DirectoColors.red : DirectoColors.secondary))),
            ])),
          if (o.note?.trim().isNotEmpty ?? false)
            Container(padding: EdgeInsets.all(14), decoration: BoxDecoration(color: DirectoColors.warnBg,
              borderRadius: BorderRadius.circular(12), border: Border.all(color: DirectoColors.warnBorder)),
              child: Text(o.note!, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DirectoColors.warnText))),
        ])),
        SizedBox(height: 16),
        Text('Temps de préparation', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: DirectoColors.faint)),
        SizedBox(height: 8),
        Row(children: [for (final m in [5, 10, 15, 20, 30]) ...[
          Expanded(child: ChoiceChip(label: Center(child: Text('$m min')), selected: _prep == m,
            onSelected: (_) => setState(() => _prep = m), showCheckmark: false,
            labelStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w700,
              color: _prep == m ? Colors.white : DirectoColors.ink),
            selectedColor: DirectoColors.terracotta, backgroundColor: DirectoColors.panel,
            side: BorderSide(color: DirectoColors.border), padding: EdgeInsets.symmetric(vertical: 12))),
          if (m != 30) SizedBox(width: 8)]]),
        SizedBox(height: 20),
        Row(children: [
          SizedBox(height: 64, width: 180, child: OutlinedButton(onPressed: () async {
              final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
                title: Text('Refuser ${o.displayNumber} ?'),
                content: Text('Le client et ${o.provider.label} seront informés. Cette action est définitive.'),
                actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: Text('Retour')),
                  FilledButton(style: FilledButton.styleFrom(backgroundColor: DirectoColors.red),
                    onPressed: () => Navigator.pop(context, true), child: Text('Refuser'))]));
              if (ok == true && context.mounted) {
                await ref.read(ordersProvider.notifier).reject(o.id, 'Trop de commandes');
                if (context.mounted) _close();
              } },
            style: OutlinedButton.styleFrom(foregroundColor: DirectoColors.red, side: BorderSide(color: DirectoColors.red)),
            child: Text('Refuser', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)))),
          SizedBox(width: 16),
          Expanded(child: SizedBox(height: 64, child: FilledButton.icon(
            onPressed: () async {
              await ref.read(ordersProvider.notifier).accept(o.id, _prep!);
              if (context.mounted) _close(); },
            icon: Icon(Icons.check, size: 24), label: Text('Accepter · $_prep min', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
            style: FilledButton.styleFrom(backgroundColor: DirectoColors.green, foregroundColor: Colors.white)))),
        ]),
        TextButton(onPressed: _close, child: Text('Voir plus tard')),
      ]))));
  }
}

class _Empty extends StatelessWidget {
  _Empty({required this.stage, required this.searching});
  final _Stage stage; final bool searching;
  @override Widget build(BuildContext context) => Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
    Icon(searching ? Icons.search_off : Icons.check_circle_outline, size: 52, color: DirectoColors.faint),
    SizedBox(height: 16),
    Text(searching ? 'Aucun résultat' : 'Aucune commande · ${stage.label}',
      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: DirectoColors.secondary)),
    SizedBox(height: 6),
    Text('Les commandes Uber Eats et Deliveroo apparaîtront ici automatiquement.',
      style: TextStyle(fontSize: 15, color: DirectoColors.faint)),
  ]));
}

class _ScheduledBanner extends StatelessWidget {
  _ScheduledBanner({required this.order}); final KitchenOrder order;
  @override Widget build(BuildContext context) {
    final diff = order.scheduledFor!.difference(DateTime.now()).inMinutes;
    return Material(color: DirectoColors.warnBg, child: InkWell(
      onTap: () => showOrderDrawer(context, order.id),
      child: Padding(padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Row(children: [Icon(Icons.schedule, color: DirectoColors.warnText), SizedBox(width: 10),
          Expanded(child: Text('Programmée ${order.displayNumber} · ${order.customerName} — ${diff <= 0 ? 'à préparer maintenant' : 'à préparer dans $diff min'} (pour ${formatTime(order.scheduledFor!)})',
            style: TextStyle(fontWeight: FontWeight.w600, color: DirectoColors.warnText))),
          Icon(Icons.chevron_right, color: DirectoColors.warnText)]))));
  }
}

class _Skeleton extends StatelessWidget {
  @override Widget build(BuildContext context) => GridView.builder(
    padding: EdgeInsets.all(24), itemCount: 6,
    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 16, mainAxisSpacing: 16, mainAxisExtent: 300),
    itemBuilder: (_, __) => Container(decoration: BoxDecoration(color: DirectoColors.panel, borderRadius: BorderRadius.circular(16))));
}
