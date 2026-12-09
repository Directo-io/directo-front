import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:directo/data/mock/mock_data.dart';
import 'package:directo/domain/models/order.dart';
import 'package:directo/ui/core/widgets/empty_state.dart';
import 'package:directo/ui/core/widgets/status_pill.dart';
import 'package:flutter/material.dart';

class HistoryView extends StatefulWidget {
  const HistoryView({super.key});

  @override
  State<HistoryView> createState() => _HistoryViewState();
}

class _HistoryViewState extends State<HistoryView> {
  String? _query;
  String? _brandFilter;
  String? _channelFilter;
  OrderStatus? _statusFilter;

  List<Order> get _results {
    var list = MockData.mockOrders.where((o) {
      if (_brandFilter != null && o.brandId != _brandFilter) return false;
      if (_channelFilter != null && o.channelId != _channelFilter) return false;
      if (_statusFilter != null && o.status != _statusFilter) return false;
      if (_query != null && _query!.isNotEmpty) {
        final q = _query!.toLowerCase();
        if (!o.customerName.toLowerCase().contains(q) && !o.id.toLowerCase().contains(q)) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final results = _results;

    // Day summary
    final totalRevenue = MockData.mockOrders.fold<double>(0, (sum, o) => sum + o.total);
    final perBrand = <String, double>{};
    for (final o in MockData.mockOrders) {
      perBrand[o.brandName] = (perBrand[o.brandName] ?? 0) + o.total;
    }

    return Column(
      children: [
        Container(
          color: AppTokens.surfaceDark,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.navHistory, style: const TextStyle(fontSize: AppTokens.textH1, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: s.search,
                        prefixIcon: const Icon(Icons.search),
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                  ),
                  const SizedBox(width: 12),
                  _filterDropdown(
                    label: s.brand,
                    value: _brandFilter,
                    items: MockData.brands.map((b) => (value: b.id, label: b.name)).toList(),
                    onChanged: (v) => setState(() => _brandFilter = v),
                  ),
                  const SizedBox(width: 8),
                  _filterDropdown(
                    label: s.channel,
                    value: _channelFilter,
                    items: const [
                      (value: 'ch_directo', label: 'Site Directo'),
                      (value: 'ch_uber', label: 'Uber Eats'),
                      (value: 'ch_deliveroo', label: 'Deliveroo'),
                    ],
                    onChanged: (v) => setState(() => _channelFilter = v),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.today, size: 16, color: AppTokens.onSurfaceMid),
                  const SizedBox(width: 6),
                  Text('Aujourd’hui · ${MockData.mockOrders.length} ${s.ordersCount}', style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall)),
                  const Spacer(),
                  Text('${s.revenue} : ', style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall)),
                  Text('${totalRevenue.toStringAsFixed(2)} €', style: const TextStyle(color: AppTokens.statusReady, fontSize: AppTokens.textH3, fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    ...perBrand.entries.map((e) => Container(
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(color: AppTokens.surfaceElevated, borderRadius: BorderRadius.circular(AppTokens.radiusMd)),
                          child: Row(
                            children: [
                              Text(e.key, style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaption)),
                              const SizedBox(width: 8),
                              Text('${e.value.toStringAsFixed(2)} €', style: const TextStyle(color: AppTokens.onSurface, fontSize: AppTokens.textCaption, fontWeight: FontWeight.w800)),
                            ],
                          ),
                        )),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: results.isEmpty
              ? EmptyState(title: s.noResults, hint: s.noResultsHint, icon: Icons.search_off)
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: results.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => _HistoryRow(order: results[i], s: s),
                ),
        ),
      ],
    );
  }

  Widget _filterDropdown({
    required String label,
    required String? value,
    required List<({String value, String label})> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(color: AppTokens.surfaceBright, borderRadius: BorderRadius.circular(AppTokens.radiusMd), border: Border.all(color: AppTokens.onSurfaceDisabled)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          hint: Text(label, style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall)),
          dropdownColor: AppTokens.surfaceElevated,
          style: TextStyle(color: AppTokens.onSurfaceHigh, fontSize: AppTokens.textBodySmall),
          items: [
            DropdownMenuItem(value: null, child: Text('$label : tous')),
            ...items.map((it) => DropdownMenuItem(value: it.value, child: Text(it.label))),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.order, required this.s});
  final Order order;
  final AppStrings s;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(order.status);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTokens.surfaceElevated,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: AppTokens.onSurfaceDisabled),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
            child: Text('#${order.id.substring(order.id.length - 4)}', style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: AppTokens.textCaption)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(order.customerName, style: const TextStyle(color: AppTokens.onSurfaceHigh, fontWeight: FontWeight.w700, fontSize: AppTokens.textBodySmall)),
                Text(
                  '${order.brandName} · ${order.channelName} · ${order.createdAt.hour.toString().padLeft(2, '0')}:${order.createdAt.minute.toString().padLeft(2, '0')}',
                  style: TextStyle(color: AppTokens.onSurfaceLow, fontSize: AppTokens.textCaption),
                ),
              ],
            ),
          ),
          StatusPill(label: _statusLabel(order.status), color: color, icon: Icons.circle, dense: true),
          const SizedBox(width: 16),
          Text('${order.total.toStringAsFixed(2)} €', style: const TextStyle(color: AppTokens.onSurface, fontWeight: FontWeight.w800, fontSize: AppTokens.textBodySmall)),
        ],
      ),
    );
  }

  Color _statusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.nouvelle:
        return AppTokens.statusNew;
      case OrderStatus.preparation:
        return AppTokens.statusPreparing;
      case OrderStatus.prete:
        return AppTokens.statusReady;
      case OrderStatus.terminee:
        return AppTokens.statusDone;
      case OrderStatus.rejetee:
        return AppTokens.statusRejected;
    }
  }

  String _statusLabel(OrderStatus status) {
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
