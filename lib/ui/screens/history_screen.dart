import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../data/api_client.dart';
import '../../data/background_service.dart';
import '../../data/providers.dart';
import '../print_flow.dart';
import '../../domain/order.dart';
import '../format.dart';
import '../widgets/order_detail.dart';
import '../widgets/provider_badge.dart';

/// Historique: "N commandes, X €" header, provider / date / brand
/// filters + search, clean table rows. Tap a row → drawer.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  Provider? _provider;
  String? _brandId;
  DateTime? _day; // null = all days
  String _query = '';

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
                '${done.length} commande${done.length > 1 ? 's' : ''}',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: DirectoColors.ink,
                ),
              ),
              const SizedBox(width: 14),
              Text(
                formatCents(revenueCents),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: DirectoColors.terracotta,
                ),
              ),
              const Spacer(),
              OutlinedButton.icon(
                onPressed: () => _showRecap(context, done),
                icon: const Icon(Icons.summarize_outlined, size: 19),
                label: const Text('Récap du jour'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: DirectoColors.ink,
                  side:
                      const BorderSide(color: DirectoColors.border, width: 1.5),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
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
                  side:
                      const BorderSide(color: DirectoColors.border, width: 1.5),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                    prefixIcon: Icon(Icons.search, color: DirectoColors.faint),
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
        _PayoutAndDisputes(orders: done),
        Expanded(
          child: done.isEmpty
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

void _showRecap(BuildContext context, List<KitchenOrder> orders) {
  // Restaurant name via a Consumer wrapper below.
  showDialog<void>(
    context: context,
    builder: (context) => Consumer(
      builder: (context, ref, _) {
        final name = ref.watch(settingsProvider).restaurantName;
        final text = buildRecapText(orders, name);
        return AlertDialog(
          title: const Text('Récap du jour'),
          content: SizedBox(
            width: 440,
            child: Text(
              text,
              style: const TextStyle(fontSize: 15.5, height: 1.5),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Fermer'),
            ),
            FilledButton.icon(
              onPressed: () async {
                final ok = await BackgroundService.shareText(text);
                if (!context.mounted) return;
                if (!ok) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Partage non disponible ici.'),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.share_outlined, size: 19),
              label: const Text('Partager'),
            ),
          ],
        );
      },
    ),
  );
}

/// Payout recap (par plateforme, frais estimés) + refund/dispute
/// section. Fees are estimates until backend payout data lands
/// (assumed: GET /payouts, POST /orders/:id/dispute); demo dispute
/// rows are badged DÉMO.
class _PayoutAndDisputes extends ConsumerWidget {
  const _PayoutAndDisputes({required this.orders});

  final List<KitchenOrder> orders;

  // Estimated platform commission rates (labelled as estimates).
  static const Map<Provider, double> _feeRate = {
    Provider.uberEats: 0.30,
    Provider.deliveroo: 0.25,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demo = ref.watch(settingsProvider).demoMode;
    final done =
        orders.where((o) => o.status == OrderStatus.terminee).toList();
    final refused =
        orders.where((o) => o.status == OrderStatus.refusee).toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(28, 14, 28, 14),
      decoration: const BoxDecoration(
        color: DirectoColors.panel,
        border: Border(bottom: BorderSide(color: DirectoColors.border)),
      ),
      child: Wrap(
        spacing: 36,
        runSpacing: 14,
        crossAxisAlignment: WrapCrossAlignment.start,
        children: <Widget>[
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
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
              const SizedBox(height: 8),
              for (final provider in Provider.values)
                Builder(builder: (context) {
                  final list =
                      done.where((o) => o.provider == provider).toList();
                  final gross =
                      list.fold<int>(0, (sum, o) => sum + o.totalCents);
                  final fees = (gross * (_feeRate[provider] ?? 0)).round();
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Text(
                      '${provider.label} : ${list.length} cmd · '
                      'brut ${formatCents(gross)} · '
                      'frais est. -${formatCents(fees)} · '
                      'net est. ${formatCents(gross - fees)}',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: DirectoColors.ink,
                      ),
                    ),
                  );
                }),
              const Text(
                'Estimation — versements réels via DirectoBack.',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: DirectoColors.faint,
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Text(
                    'REMBOURSEMENTS / LITIGES',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.9,
                      color: DirectoColors.faint,
                    ),
                  ),
                  if (demo) ...<Widget>[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: DirectoColors.terracotta,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'DÉMO',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              if (refused.isEmpty && !demo)
                const Text(
                  'Aucun litige sur la période.',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: DirectoColors.secondary,
                  ),
                ),
              for (final order in refused.take(3))
                _DisputeRow(
                  label:
                      '${order.displayNumber} · ${order.provider.label} · '
                      '${formatCents(order.totalCents)} · refusée',
                  onContest: () => _contest(context, ref, order),
                ),
              if (demo) ...<Widget>[
                _DisputeRow(
                  label: '#DEMO1 · Uber Eats · 18,90 € · '
                      'remboursement client (article manquant ?)',
                  onContest: () => showSnack(
                    context,
                    'Litige démo contesté — en production, Directo '
                    'envoie la contestation à la plateforme.',
                  ),
                ),
                _DisputeRow(
                  label: '#DEMO2 · Deliveroo · 12,50 € · '
                      'en cours d\'examen par la plateforme',
                  onContest: null,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _contest(
    BuildContext context,
    WidgetRef ref,
    KitchenOrder order,
  ) async {
    if (ref.read(settingsProvider).demoMode) {
      showSnack(context, 'Litige démo contesté pour ${order.displayNumber}.');
      return;
    }
    try {
      await ref
          .read(apiClientProvider)
          .disputeOrder(order.id, 'Contestation depuis la tablette');
      if (context.mounted) {
        showSnack(context, 'Contestation envoyée pour ${order.displayNumber}.');
      }
    } catch (e) {
      if (context.mounted) {
        showSnack(
          context,
          'Échec de la contestation : '
          '${e is ApiException ? e.message : 'erreur réseau'}',
        );
      }
    }
  }
}

class _DisputeRow extends StatelessWidget {
  const _DisputeRow({required this.label, required this.onContest});

  final String label;
  final VoidCallback? onContest;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: DirectoColors.ink,
              ),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            height: 44,
            child: OutlinedButton(
              onPressed: onContest,
              child: Text(onContest == null ? 'En cours' : 'Contester'),
            ),
          ),
        ],
      ),
    );
  }
}
