import 'dart:async';

import 'package:directo/core/di/app_providers.dart';
import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:directo/domain/models/brand.dart';
import 'package:directo/domain/models/order.dart';
import 'package:directo/ui/core/widgets/empty_state.dart';
import 'package:directo/ui/core/widgets/order_status.dart';
import 'package:directo/ui/core/widgets/status_pill.dart';
import 'package:directo/ui/features/orders/order_detail_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Width above which the order detail sits beside the list instead of in a sheet.
const _splitBreakpoint = 840.0;

class OrdersView extends ConsumerStatefulWidget {
  const OrdersView({super.key});

  @override
  ConsumerState<OrdersView> createState() => _OrdersViewState();
}

class _OrdersViewState extends ConsumerState<OrdersView> {
  /// null = every order the kitchen still has to act on.
  OrderStatus? _status;
  String? _brandId;
  String? _channelId;
  String? _selectedId;
  bool _isOffline = false;
  late final Timer _ageTicker;

  @override
  void initState() {
    super.initState();
    // Order ages ("12 min") must keep moving while the screen stays open
    _ageTicker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ageTicker.cancel();
    super.dispose();
  }

  List<Order> _filter(List<Order> all) {
    return all.where((o) {
      if (_status == null ? !o.status.isActive : o.status != _status)
        return false;
      if (_brandId != null && o.brandId != _brandId) return false;
      if (_channelId != null && o.channelId != _channelId) return false;
      return true;
    }).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  void _open(Order order, bool split) {
    if (split) {
      setState(() => _selectedId = order.id);
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      // Root navigator: the sheet must cover the bottom nav and the "add order" button
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppTokens.surfaceElevated,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (_, scrollController) => Consumer(
          // Re-read the order so the sheet reflects accept/ready/reject live
          builder: (context, ref, _) {
            final latest =
                ref
                    .watch(ordersProvider)
                    .value
                    ?.where((o) => o.id == order.id)
                    .firstOrNull ??
                order;
            return OrderDetailPanel(
              order: latest,
              scrollController: scrollController,
              onClose: () => Navigator.pop(sheetContext),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final ordersAsync = ref.watch(ordersProvider);
    final brands = ref.watch(brandsProvider).value ?? const <Brand>[];
    final allOrders = ordersAsync.value ?? const <Order>[];
    final orders = _filter(allOrders);
    final channels = {for (final o in allOrders) o.channelId: o.channelName};
    final selected = allOrders.where((o) => o.id == _selectedId).firstOrNull;

    return LayoutBuilder(
      builder: (context, constraints) {
        final split = constraints.maxWidth >= _splitBreakpoint;

        final list = Column(
          children: [
            _header(s, allOrders, brands, channels),
            Expanded(
              child: _isOffline
                  ? OfflineState(
                      onToggle: () => setState(() => _isOffline = false),
                      isOnline: false,
                    )
                  : ordersAsync.isLoading && allOrders.isEmpty
                  ? const LoadingState()
                  : orders.isEmpty
                  ? EmptyState(
                      title: s.noOrders,
                      hint: s.noOrdersHint,
                      icon: Icons.receipt_long_outlined,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                      itemCount: orders.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, i) => OrderCard(
                        order: orders[i],
                        selected: split && orders[i].id == _selectedId,
                        onTap: () => _open(orders[i], split),
                      ),
                    ),
            ),
          ],
        );

        if (!split) return list;
        return Row(
          children: [
            Expanded(child: list),
            const VerticalDivider(width: 1),
            SizedBox(
              width: 420,
              child: selected == null
                  ? EmptyState(
                      title: s.selectOrder,
                      hint: s.selectOrderHint,
                      icon: Icons.touch_app_outlined,
                    )
                  : OrderDetailPanel(
                      key: ValueKey(selected.id),
                      order: selected,
                      onClose: () => setState(() => _selectedId = null),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _header(
    AppStrings s,
    List<Order> all,
    List<Brand> brands,
    Map<String, String> channels,
  ) {
    int count(OrderStatus? status) => all
        .where((o) => status == null ? o.status.isActive : o.status == status)
        .length;

    return Container(
      color: AppTokens.surfaceDark,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                s.navOrders,
                style: const TextStyle(
                  fontSize: AppTokens.textH1,
                  fontWeight: FontWeight.w800,
                  color: AppTokens.onSurface,
                ),
              ),
              const Spacer(),
              _FilterMenu(
                icon: Icons.storefront_outlined,
                label: _brandId == null
                    ? s.allBrands
                    : brands.where((b) => b.id == _brandId).firstOrNull?.name ??
                          s.allBrands,
                active: _brandId != null,
                options: {
                  _FilterMenu.all: s.allBrands,
                  for (final b in brands) b.id: b.name,
                },
                onSelected: (id) => setState(
                  () => _brandId = id == _FilterMenu.all ? null : id,
                ),
              ),
              const SizedBox(width: 8),
              _FilterMenu(
                icon: Icons.call_split,
                label: _channelId == null
                    ? s.allChannels
                    : channels[_channelId] ?? s.allChannels,
                active: _channelId != null,
                options: {_FilterMenu.all: s.allChannels, ...channels},
                onSelected: (id) => setState(
                  () => _channelId = id == _FilterMenu.all ? null : id,
                ),
              ),
              IconButton(
                icon: Icon(
                  _isOffline ? Icons.wifi_off : Icons.wifi,
                  color: _isOffline
                      ? AppTokens.brandRed
                      : AppTokens.onSurfaceMid,
                ),
                onPressed: () => setState(() => _isOffline = !_isOffline),
                tooltip: _isOffline ? s.goOnline : s.goOffline,
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _statusChip(s.statusActive, null, count(null)),
                for (final status in OrderStatus.values)
                  _statusChip(status.label(s), status, count(status)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusChip(String label, OrderStatus? status, int count) {
    final selected = _status == status;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        selected: selected,
        showCheckmark: false,
        label: Text('$label  $count'),
        labelStyle: TextStyle(
          color: selected ? Colors.white : AppTokens.onSurfaceMid,
          fontWeight: FontWeight.w700,
          fontSize: AppTokens.textBodySmall,
        ),
        selectedColor: AppTokens.brandOrange,
        backgroundColor: AppTokens.surfaceBright,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        onSelected: (_) => setState(() => _status = status),
      ),
    );
  }
}

/// Compact dropdown used for the brand and channel filters.
class _FilterMenu extends StatelessWidget {
  const _FilterMenu({
    required this.icon,
    required this.label,
    required this.active,
    required this.options,
    required this.onSelected,
  });
  final IconData icon;
  final String label;
  final bool active;
  final Map<String, String> options;
  final ValueChanged<String> onSelected;

  /// Menu value for "no filter" (a null value would be read as "menu dismissed").
  static const all = '';

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 600;
    return PopupMenuButton<String>(
      tooltip: label,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final e in options.entries)
          PopupMenuItem(value: e.key, child: Text(e.value)),
      ],
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 14,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: active
              ? AppTokens.brandOrange.withValues(alpha: 0.12)
              : AppTokens.surfaceBright,
          borderRadius: BorderRadius.circular(AppTokens.radiusFull),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: active ? AppTokens.brandOrange : AppTokens.onSurfaceMid,
            ),
            if (!compact) ...[
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 140),
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: active
                        ? AppTokens.brandOrange
                        : AppTokens.onSurfaceHigh,
                    fontWeight: FontWeight.w700,
                    fontSize: AppTokens.textBodySmall,
                  ),
                ),
              ),
            ],
            const Icon(
              Icons.arrow_drop_down,
              size: 20,
              color: AppTokens.onSurfaceMid,
            ),
          ],
        ),
      ),
    );
  }
}

class OrderCard extends StatelessWidget {
  const OrderCard({
    super.key,
    required this.order,
    required this.selected,
    required this.onTap,
  });
  final Order order;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final status = order.status;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        boxShadow: AppTokens.softShadow,
      ),
      child: Material(
        color: AppTokens.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          side: selected
              ? const BorderSide(color: AppTokens.brandOrange, width: 2)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Status colour strip: readable from across the kitchen
                Container(width: 6, color: status.color),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              order.shortNumber,
                              style: const TextStyle(
                                fontSize: AppTokens.textH2,
                                fontWeight: FontWeight.w800,
                                color: AppTokens.onSurface,
                              ),
                            ),
                            if (order.late) ...[
                              const SizedBox(width: 8),
                              StatusPill(
                                label: s.late,
                                color: AppTokens.statusLate,
                                icon: Icons.schedule,
                                dense: true,
                              ),
                            ],
                            const Spacer(),
                            Text(
                              '${order.total.toStringAsFixed(2)} €',
                              style: const TextStyle(
                                fontSize: AppTokens.textH2,
                                fontWeight: FontWeight.w800,
                                color: AppTokens.onSurface,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${order.customerName} · ${order.type == OrderType.livraison ? s.delivery : s.pickup}',
                          style: const TextStyle(
                            fontSize: AppTokens.textBody,
                            fontWeight: FontWeight.w600,
                            color: AppTokens.onSurfaceHigh,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            StatusPill(
                              label: status.label(s),
                              color: status.color,
                              icon: status.icon,
                              dense: true,
                            ),
                            if (order.autoAccepted)
                              StatusPill(
                                label: s.autoAccepted,
                                color: AppTokens.statusReady,
                                icon: Icons.auto_awesome,
                                dense: true,
                              ),
                            Text(
                              '${order.channelName} · ${order.brandName} · ${order.ageMinutes} ${s.min}',
                              style: const TextStyle(
                                color: AppTokens.onSurfaceMid,
                                fontSize: AppTokens.textCaption,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
