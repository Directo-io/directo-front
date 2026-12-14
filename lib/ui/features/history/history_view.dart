import 'package:directo/core/di/app_providers.dart';
import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:directo/domain/models/order.dart';
import 'package:directo/ui/core/widgets/empty_state.dart';
import 'package:directo/ui/core/widgets/order_status.dart';
import 'package:directo/ui/core/widgets/status_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class HistoryView extends ConsumerStatefulWidget {
  const HistoryView({super.key});

  @override
  ConsumerState<HistoryView> createState() => _HistoryViewState();
}

class _HistoryViewState extends ConsumerState<HistoryView> {
  String _query = '';
  String? _brandFilter;
  String? _channelFilter;

  List<Order> _filter(List<Order> all) {
    final q = _query.trim().toLowerCase();
    return all.where((o) {
      if (_brandFilter != null && o.brandId != _brandFilter) return false;
      if (_channelFilter != null && o.channelId != _channelFilter) return false;
      if (q.isNotEmpty && !o.customerName.toLowerCase().contains(q) && !o.shortNumber.contains(q)) return false;
      return true;
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final history = ref.watch(historyProvider);
    final all = history.value ?? const <Order>[];
    final results = _filter(all);
    final brands = {for (final o in all) o.brandId: o.brandName};
    final channels = {for (final o in all) o.channelId: o.channelName};

    // Rejected orders bring in no money
    final counted = results.where((o) => o.status != OrderStatus.rejetee);
    final revenue = counted.fold<double>(0, (sum, o) => sum + o.total);
    final perBrand = <String, double>{};
    for (final o in counted) {
      perBrand[o.brandName] = (perBrand[o.brandName] ?? 0) + o.total;
    }

    return Column(
      children: [
        Container(
          color: AppTokens.surfaceDark,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.navHistory, style: const TextStyle(fontSize: AppTokens.textH1, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
              const SizedBox(height: 12),
              TextField(
                decoration: InputDecoration(hintText: s.search, prefixIcon: const Icon(Icons.search)),
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: _filterDropdown(label: s.brand, value: _brandFilter, items: brands, onChanged: (v) => setState(() => _brandFilter = v))),
                  const SizedBox(width: 8),
                  Expanded(child: _filterDropdown(label: s.channel, value: _channelFilter, items: channels, onChanged: (v) => setState(() => _channelFilter = v))),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${results.length} ${s.ordersCount}',
                      style: const TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall, fontWeight: FontWeight.w600),
                    ),
                  ),
                  Text('${s.revenue}  ', style: const TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall)),
                  Text('${revenue.toStringAsFixed(2)} €', style: const TextStyle(color: AppTokens.statusReady, fontSize: AppTokens.textH3, fontWeight: FontWeight.w800)),
                ],
              ),
              if (perBrand.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final e in perBrand.entries)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: AppTokens.surfaceBright, borderRadius: BorderRadius.circular(AppTokens.radiusFull)),
                        child: Text.rich(TextSpan(children: [
                          TextSpan(text: '${e.key}  ', style: const TextStyle(color: AppTokens.onSurfaceMid)),
                          TextSpan(text: '${e.value.toStringAsFixed(2)} €', style: const TextStyle(color: AppTokens.onSurface, fontWeight: FontWeight.w800)),
                        ]), style: const TextStyle(fontSize: AppTokens.textCaption)),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: history.isLoading && all.isEmpty
              ? const LoadingState()
              : results.isEmpty
                  ? EmptyState(title: s.noResults, hint: s.noResultsHint, icon: Icons.search_off)
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: results.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, i) => _HistoryRow(order: results[i]),
                    ),
        ),
      ],
    );
  }

  Widget _filterDropdown({
    required String label,
    required String? value,
    required Map<String, String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: AppTokens.surfaceBright, borderRadius: BorderRadius.circular(AppTokens.radiusMd)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: value,
          isExpanded: true,
          style: const TextStyle(color: AppTokens.onSurfaceHigh, fontSize: AppTokens.textBodySmall, fontWeight: FontWeight.w600),
          items: [
            DropdownMenuItem(value: null, child: Text('$label : tous')),
            for (final e in items.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final status = order.status;
    final time = '${order.createdAt.hour.toString().padLeft(2, '0')}:${order.createdAt.minute.toString().padLeft(2, '0')}';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTokens.surfaceElevated,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: AppTokens.onSurfaceDisabled),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${order.shortNumber} · ${order.customerName}',
                  style: const TextStyle(color: AppTokens.onSurface, fontWeight: FontWeight.w700, fontSize: AppTokens.textBody),
                ),
                const SizedBox(height: 2),
                Text(
                  '$time · ${order.brandName} · ${order.channelName}',
                  style: const TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaption),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${order.total.toStringAsFixed(2)} €',
                style: TextStyle(
                  color: status == OrderStatus.rejetee ? AppTokens.onSurfaceLow : AppTokens.onSurface,
                  fontWeight: FontWeight.w800,
                  fontSize: AppTokens.textBody,
                  decoration: status == OrderStatus.rejetee ? TextDecoration.lineThrough : null,
                ),
              ),
              const SizedBox(height: 4),
              StatusPill(label: status.label(s), color: status.color, icon: status.icon, dense: true),
            ],
          ),
        ],
      ),
    );
  }
}
