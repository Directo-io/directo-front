import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:directo/data/mock/mock_data.dart';
import 'package:directo/domain/models/order.dart';
import 'package:directo/ui/core/widgets/empty_state.dart';
import 'package:directo/ui/core/widgets/status_pill.dart';
import 'package:directo/ui/features/orders/order_detail_panel.dart';
import 'package:flutter/material.dart';

class OrdersView extends StatefulWidget {
  const OrdersView({super.key});

  @override
  State<OrdersView> createState() => _OrdersViewState();
}

class _OrdersViewState extends State<OrdersView> {
  OrderStatus _selectedStatus = OrderStatus.nouvelle;
  String? _selectedBrand;
  String? _selectedChannel;
  Order? _selectedOrder;
  bool _isOffline = false;

  List<Order> get _filtered {
    var orders = MockData.mockOrders
        .where((o) => o.brandId == (_selectedBrand ?? MockData.brands.first.id))
        .toList();
    if (_selectedChannel != null) {
      orders = orders.where((o) => o.channelId == _selectedChannel).toList();
    }
    if (_selectedStatus != OrderStatus.nouvelle) {
      orders = orders.where((o) => o.status == _selectedStatus).toList();
    }
    orders.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return orders;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final orders = _filtered;

    return Column(
      children: [
        // Top controls
        Container(
          color: AppTokens.surfaceDark,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Column(
            children: [
              Row(
                children: [
                  Text(
                    s.navOrders,
                    style: const TextStyle(fontSize: AppTokens.textH1, fontWeight: FontWeight.w800, color: AppTokens.onSurface),
                  ),
                  const Spacer(),
                  if (_isOffline)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppTokens.brandRed.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                        border: Border.all(color: AppTokens.brandRed.withValues(alpha: 0.6)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.cloud_off, size: 16, color: AppTokens.brandRed),
                          const SizedBox(width: 6),
                          Text(s.offline, style: TextStyle(color: AppTokens.brandRed, fontSize: AppTokens.textBodySmall, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  const SizedBox(width: 12),
                  IconButton(
                    icon: Icon(_isOffline ? Icons.wifi_off : Icons.wifi, color: _isOffline ? AppTokens.brandRed : AppTokens.onSurfaceMid),
                    onPressed: () => setState(() => _isOffline = !_isOffline),
                    tooltip: _isOffline ? s.goOnline : s.goOffline,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Status tabs
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    ...OrderStatus.values.map((status) {
                      final selected = _selectedStatus == status;
                      return Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: ChoiceChip(
                          selected: selected,
                          label: Text(
                            _statusLabel(s, status).toUpperCase(),
                            style: TextStyle(
                              color: selected ? AppTokens.onSurface : AppTokens.onSurfaceMid,
                              fontWeight: FontWeight.w700,
                              fontSize: AppTokens.textCaption,
                            ),
                          ),
                          onSelected: (v) => setState(() => _selectedStatus = status),
                          selectedColor: AppTokens.brandOrange,
                          backgroundColor: AppTokens.surfaceBright,
                          shape: const StadiumBorder(side: BorderSide(color: AppTokens.onSurfaceDisabled, width: 1)),
                          showCheckmark: false,
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // Brand filter chips
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _brandChip(s, s.allBrands, null),
                    const SizedBox(width: 10),
                    ...MockData.brands.map((b) => _brandChip(s, b.name, b.id)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // Channel filter chip
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _channelChip(s, s.allChannels, null),
                    const SizedBox(width: 10),
                    ...const ['ch_directo', 'ch_uber', 'ch_deliveroo']
                        .map((id) => _channelChip(s, MockData.mockOrders.firstWhere((o) => o.channelId == id).channelName, id)),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _isOffline
              ? OfflineState(onToggle: () => setState(() => _isOffline = !_isOffline), isOnline: false)
              : orders.isEmpty
                  ? EmptyState(title: s.noOrders, hint: s.noOrdersHint, icon: Icons.receipt_long_outlined)
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: orders.length,
                      itemBuilder: (context, i) => OrderCard(
                        order: orders[i],
                        selected: _selectedOrder?.id == orders[i].id,
                        onTap: () => setState(() => _selectedOrder = orders[i]),
                        onStatusTap: (status) => setState(() => _selectedOrder = null),
                        soundPlaying: false,
                        onToggleSound: (v) {},
                      ),
                    ),
        ),
        if (_selectedOrder != null) OrderDetailPanel(order: _selectedOrder!),
      ],
    );
  }

  Widget _brandChip(AppStrings s, String label, String? brandId) {
    final selected = _selectedBrand == brandId;
    return FilterChip(
      selected: selected,
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: TextStyle(color: selected ? AppTokens.onSurface : AppTokens.onSurfaceMid, fontWeight: FontWeight.w700, fontSize: AppTokens.textCaption)),
          const SizedBox(width: 6),
          Dot(color: brandId == null ? AppTokens.brandBlue : (MockData.brandById(brandId).isPaused ? AppTokens.statusPaused : AppTokens.statusOpen), size: 10),
        ],
      ),
      onSelected: (v) => setState(() => _selectedBrand = v ? brandId : null),
      backgroundColor: AppTokens.surfaceBright,
      selectedColor: AppTokens.brandOrange.withValues(alpha: 0.2),
      shape: const StadiumBorder(side: BorderSide(color: AppTokens.onSurfaceDisabled, width: 1)),
      checkmarkColor: AppTokens.onSurface,
      labelPadding: const EdgeInsets.symmetric(horizontal: 10),
      padding: const EdgeInsets.symmetric(horizontal: 4),
    );
  }

  Widget _channelChip(AppStrings s, String label, String? channelId) {
    final selected = _selectedChannel == channelId;
    return FilterChip(
      selected: selected,
      label: Text(label, style: TextStyle(color: selected ? AppTokens.onSurface : AppTokens.onSurfaceMid, fontWeight: FontWeight.w700, fontSize: AppTokens.textCaption)),
      onSelected: (v) => setState(() => _selectedChannel = v ? channelId : null),
      backgroundColor: AppTokens.surfaceBright,
      selectedColor: AppTokens.brandOrange.withValues(alpha: 0.2),
      shape: const StadiumBorder(side: BorderSide(color: AppTokens.onSurfaceDisabled, width: 1)),
      checkmarkColor: AppTokens.onSurface,
      labelPadding: const EdgeInsets.symmetric(horizontal: 10),
      padding: const EdgeInsets.symmetric(horizontal: 4),
    );
  }

  String _statusLabel(AppStrings s, OrderStatus status) {
    switch (status) {
      case OrderStatus.nouvelle:
        return s.statusNew;
      case OrderStatus.preparation:
        return s.statusPreparing;
      case OrderStatus.prete:
        return s.statusReady;
      case OrderStatus.terminee:
        return s.statusDone;
      case OrderStatus.rejetee:
        return s.statusRejected;
    }
  }
}

/// A dot helper used in chips.
class Dot extends StatelessWidget {
  const Dot({super.key, required this.color, this.size = 10});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: color.withValues(alpha: 0.3), width: 2)),
    );
  }
}

class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.order, required this.selected, required this.onTap, required this.onStatusTap, required this.soundPlaying, required this.onToggleSound});
  final Order order;
  final bool selected;
  final VoidCallback onTap;
  final ValueChanged<OrderStatus> onStatusTap;
  final bool soundPlaying;
  final ValueChanged<bool> onToggleSound;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final minutes = order.createdAt.difference(DateTime.now()).inMinutes.abs();
    Color statusColor;
    IconData statusIcon;
    switch (order.status) {
      case OrderStatus.nouvelle:
        statusColor = AppTokens.statusNew;
        statusIcon = Icons.new_releases;
        break;
      case OrderStatus.preparation:
        statusColor = AppTokens.statusPreparing;
        statusIcon = Icons.kitchen;
        break;
      case OrderStatus.prete:
        statusColor = AppTokens.statusReady;
        statusIcon = Icons.check_circle;
        break;
      case OrderStatus.terminee:
        statusColor = AppTokens.statusDone;
        statusIcon = Icons.done_all;
        break;
      case OrderStatus.rejetee:
        statusColor = AppTokens.statusRejected;
        statusIcon = Icons.cancel;
        break;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: BoxDecoration(
          color: selected ? AppTokens.brandOrange.withValues(alpha: 0.10) : AppTokens.surfaceElevated,
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          border: Border.all(color: selected ? AppTokens.brandOrange : AppTokens.onSurfaceDisabled, width: selected ? 2 : 1),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppTokens.radiusLg),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  '#${order.id.substring(order.id.length - 4)}',
                                  style: const TextStyle(fontSize: AppTokens.textH2, fontWeight: FontWeight.w800, color: AppTokens.onSurface),
                                ),
                                const SizedBox(width: 8),
                                if (order.late)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(color: AppTokens.statusLate.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(6)),
                                    child: Text(
                                      s.late,
                                      style: const TextStyle(color: AppTokens.statusLate, fontSize: 10, fontWeight: FontWeight.w800),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Text(
                                  order.channelName,
                                  style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaption, fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${minutes} ${s.min}',
                                  style: TextStyle(color: AppTokens.onSurfaceLow, fontSize: AppTokens.textCaption),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          StatusPill(label: _statusLabel(s, order.status), color: statusColor, icon: statusIcon),
                          const SizedBox(height: 6),
                          Text(
                            '${order.total.toStringAsFixed(2)} €',
                            style: const TextStyle(fontSize: AppTokens.textH2, fontWeight: FontWeight.w800, color: AppTokens.onSurface),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              order.customerName,
                              style: TextStyle(fontSize: AppTokens.textBody, fontWeight: FontWeight.w700, color: AppTokens.onSurfaceHigh),
                            ),
                            Text(
                              order.type == OrderType.livraison ? s.delivery : s.pickup,
                              style: TextStyle(color: AppTokens.onSurfaceLow, fontSize: AppTokens.textCaption, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                      if (order.autoAccepted)
                        StatusPill(label: s.autoAccepted, color: AppTokens.statusReady, icon: Icons.auto_awesome, compact: true),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _statusLabel(AppStrings s, OrderStatus status) {
    switch (status) {
      case OrderStatus.nouvelle:
        return s.statusNew;
      case OrderStatus.preparation:
        return s.statusPreparing;
      case OrderStatus.prete:
        return s.statusReady;
      case OrderStatus.terminee:
        return s.statusDone;
      case OrderStatus.rejetee:
        return s.statusRejected;
    }
  }
}
