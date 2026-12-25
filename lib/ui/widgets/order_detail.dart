import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../domain/order.dart';
import '../format.dart';
import 'order_row.dart';
import 'provider_badge.dart';

const List<int> _prepChoices = <int>[10, 15, 20, 30];
const List<String> _rejectReasons = <String>[
  'Restaurant fermé',
  'Trop de commandes',
  'Produit en rupture',
  'Autre raison',
];

/// Detail panel. Give it a ValueKey(order.id) from the parent so the
/// local prep selection resets when the selected order changes.
class OrderDetail extends ConsumerStatefulWidget {
  const OrderDetail({super.key, required this.order});

  final KitchenOrder? order;

  @override
  ConsumerState<OrderDetail> createState() => _OrderDetailState();
}

class _OrderDetailState extends ConsumerState<OrderDetail> {
  late int _selectedPrep;
  bool _showRejectReasons = false;

  @override
  void initState() {
    super.initState();
    _selectedPrep = widget.order?.prepMinutes ??
        ref.read(settingsProvider).prepMinutes;
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    return Container(
      decoration: BoxDecoration(
        color: DirectoColors.card,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: DirectoColors.shadow,
            blurRadius: 24,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: order == null
          ? const _EmptyDetail()
          : Column(
              children: <Widget>[
                Expanded(child: _scrollContent(order)),
                _actions(order),
              ],
            ),
    );
  }

  Widget _scrollContent(KitchenOrder order) {
    final note = order.note;
    final tvaCents =
        order.totalCents - (order.totalCents / 1.1).round();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(30, 26, 30, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            'Commande ${order.displayNumber}',
                            style: const TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                              height: 1,
                              color: DirectoColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        ProviderBadge(provider: order.provider),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: <Widget>[
                        Text(
                          'Reçue à ${formatTime(order.receivedAt)} · '
                          '${order.itemCount} '
                          'article${order.itemCount > 1 ? 's' : ''}',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: DirectoColors.secondary,
                          ),
                        ),
                        EtaTag(order: order),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    formatCents(order.totalCents),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: DirectoColors.ink,
                    ),
                  ),
                  const Text(
                    'Total client',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: DirectoColors.secondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: <Widget>[
              Expanded(
                child: _PersonCard(
                  label: 'Client',
                  name: order.customerName,
                  meta: 'Commande déjà payée en ligne',
                  avatarColor: DirectoColors.terracotta,
                  initials: initialsOf(order.customerName),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _PersonCard(
                  label: 'Livreur',
                  name: order.courierName ?? "En attente d'attribution",
                  meta: order.courierName == null
                      ? 'Un livreur sera assigné par la plateforme'
                      : order.courierEtaMinutes == null
                          ? 'En route vers le restaurant'
                          : 'Arrivée estimée dans '
                              '~${order.courierEtaMinutes} min',
                  avatarColor: DirectoColors.green,
                  initials: initialsOf(order.courierName),
                ),
              ),
            ],
          ),
          if (order.hasWarnings) ...<Widget>[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: DirectoColors.warnBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: DirectoColors.warnBorder, width: 1.5),
              ),
              child: const Row(
                children: <Widget>[
                  Icon(
                    Icons.warning_amber,
                    color: DirectoColors.warnText,
                    size: 24,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Attention — allergie signalée — vérifiez la '
                      'préparation avant de fermer le sac.',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: DirectoColors.warnText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (note != null && note.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: DirectoColors.panel,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: DirectoColors.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(
                    Icons.sticky_note_2_outlined,
                    color: DirectoColors.secondary,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      note,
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
          ],
          const SizedBox(height: 24),
          const Text(
            'ARTICLES À PRÉPARER',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
              color: DirectoColors.faint,
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < order.items.length; i++) ...<Widget>[
            _ItemRow(item: order.items[i]),
            if (i != order.items.length - 1)
              const Divider(height: 1, color: DirectoColors.border),
          ],
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
            decoration: BoxDecoration(
              color: DirectoColors.panel,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: <Widget>[
                _TotalLine(
                  label: 'Sous-total',
                  value: formatCents(order.totalCents),
                ),
                _TotalLine(
                  label: 'dont TVA (10 %)',
                  value: formatCents(tvaCents),
                ),
                const Divider(height: 17, color: DirectoColors.border),
                _TotalLine(
                  label: 'Total',
                  value: formatCents(order.totalCents),
                  bold: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _actions(KitchenOrder order) {
    final notifier = ref.read(ordersProvider.notifier);
    return Container(
      padding: const EdgeInsets.fromLTRB(30, 16, 30, 24),
      decoration: const BoxDecoration(
        color: DirectoColors.card,
        border: Border(top: BorderSide(color: Color(0xFFF0F0F2))),
      ),
      child: switch (order.status) {
        OrderStatus.nouvelle => _newActions(order),
        OrderStatus.preparation => Row(
            children: <Widget>[
              _PrintButton(onTap: () => _print(order)),
              const SizedBox(width: 12),
              Expanded(
                child: _PrimaryButton(
                  label: 'Commande prête',
                  icon: Icons.check_circle_outline,
                  color: DirectoColors.terracotta,
                  onTap: () {
                    notifier.markReady(order.id);
                    _snack(
                      'Commande ${order.displayNumber} prête — '
                      'le livreur est prévenu.',
                    );
                  },
                ),
              ),
            ],
          ),
        OrderStatus.prete => Row(
            children: <Widget>[
              _PrintButton(onTap: () => _print(order)),
              const SizedBox(width: 12),
              Expanded(
                child: _PrimaryButton(
                  label: 'Remise au livreur',
                  icon: Icons.delivery_dining,
                  color: DirectoColors.ink,
                  onTap: () {
                    notifier.markHandoff(order.id);
                    _snack(
                      'Commande ${order.displayNumber} remise au livreur.',
                    );
                  },
                ),
              ),
            ],
          ),
        OrderStatus.terminee => const _DoneBanner(
            icon: Icons.check_circle,
            text: 'Commande terminée — bon service !',
          ),
        OrderStatus.refusee => const _DoneBanner(
            icon: Icons.cancel_outlined,
            text: 'Commande refusée',
          ),
      },
    );
  }

  void _print(KitchenOrder order) {
    _snack(
      'Ticket ${order.displayNumber} envoyé à l\'imprimante cuisine',
    );
  }

  Widget _newActions(KitchenOrder order) {
    final notifier = ref.read(ordersProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Text(
              'Prête dans',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: DirectoColors.secondary,
              ),
            ),
            const SizedBox(width: 12),
            for (final minutes in _prepChoices) ...<Widget>[
              _PrepChip(
                minutes: minutes,
                selected: minutes == _selectedPrep,
                onTap: () => setState(() => _selectedPrep = minutes),
              ),
              const SizedBox(width: 8),
            ],
          ],
        ),
        if (_showRejectReasons) ...<Widget>[
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final reason in _rejectReasons)
                OutlinedButton(
                  onPressed: () {
                    notifier.reject(order.id, reason);
                    _snack(
                      'Commande ${order.displayNumber} refusée — $reason.',
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: DirectoColors.red,
                    side: const BorderSide(color: DirectoColors.red),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(reason),
                ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            SizedBox(
              height: 76,
              child: OutlinedButton(
                onPressed: () =>
                    setState(() => _showRejectReasons = !_showRejectReasons),
                style: OutlinedButton.styleFrom(
                  foregroundColor: DirectoColors.red,
                  side: const BorderSide(color: DirectoColors.border, width: 1.5),
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                child: const Text('Refuser'),
              ),
            ),
            const SizedBox(width: 12),
            _PrintButton(onTap: () => _print(order)),
            const SizedBox(width: 12),
            Expanded(
              child: _PrimaryButton(
                label: 'Accepter la commande',
                icon: Icons.check,
                color: DirectoColors.green,
                onTap: () {
                  notifier.accept(order.id, _selectedPrep);
                  _snack(
                    'Commande ${order.displayNumber} acceptée — '
                    'prête dans $_selectedPrep min.',
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _EmptyDetail extends StatelessWidget {
  const _EmptyDetail();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.receipt_long_outlined,
              size: 56,
              color: DirectoColors.faint,
            ),
            SizedBox(height: 16),
            Text(
              'Aucune commande sélectionnée',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: DirectoColors.secondary,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Touchez une commande dans la liste pour voir le détail.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: DirectoColors.faint),
            ),
          ],
        ),
      ),
    );
  }
}

class _PersonCard extends StatelessWidget {
  const _PersonCard({
    required this.label,
    required this.name,
    required this.meta,
    required this.avatarColor,
    required this.initials,
  });

  final String label;
  final String name;
  final String meta;
  final Color avatarColor;
  final String initials;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: DirectoColors.panel,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: avatarColor,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: DirectoColors.faint,
                  ),
                ),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                    color: DirectoColors.ink,
                  ),
                ),
                Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: DirectoColors.secondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item});

  final OrderItem item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            constraints: const BoxConstraints(minWidth: 38),
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: DirectoColors.ink,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Text(
              '${item.quantity}×',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  item.name,
                  style: const TextStyle(
                    fontSize: 18.5,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                    color: DirectoColors.ink,
                  ),
                ),
                if (item.modifiers.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 3),
                  Text.rich(
                    TextSpan(
                      children: <InlineSpan>[
                        for (var i = 0; i < item.modifiers.length; i++) ...<InlineSpan>[
                          if (i > 0) const TextSpan(text: ' · '),
                          TextSpan(
                            text: item.modifiers[i].name,
                            style: item.modifiers[i].isWarning
                                ? const TextStyle(
                                    color: Color(0xFFB45309),
                                    fontWeight: FontWeight.w800,
                                  )
                                : null,
                          ),
                        ],
                      ],
                    ),
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      height: 1.45,
                      color: DirectoColors.secondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 14),
          Text(
            formatCents(item.lineTotalCents),
            style: const TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: DirectoColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _TotalLine extends StatelessWidget {
  const _TotalLine({
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: bold ? 18 : 15,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
      color: bold ? DirectoColors.ink : const Color(0xFF4B4D55),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(label, style: style),
          Text(value, style: style),
        ],
      ),
    );
  }
}

class _PrepChip extends StatelessWidget {
  const _PrepChip({
    required this.minutes,
    required this.selected,
    required this.onTap,
  });

  final int minutes;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? DirectoColors.ink : Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? DirectoColors.ink : DirectoColors.border,
              width: 2,
            ),
          ),
          child: Text(
            '$minutes min',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: selected ? Colors.white : const Color(0xFF4B4D55),
            ),
          ),
        ),
      ),
    );
  }
}

class _PrintButton extends StatelessWidget {
  const _PrintButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 76,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: const Icon(Icons.print_outlined, size: 22),
        label: const Text('Imprimer'),
        style: OutlinedButton.styleFrom(
          foregroundColor: DirectoColors.ink,
          side: const BorderSide(color: DirectoColors.border, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          textStyle: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 76,
      child: FilledButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 26),
        label: Text(label),
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          textStyle: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _DoneBanner extends StatelessWidget {
  const _DoneBanner({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 76,
      decoration: BoxDecoration(
        color: DirectoColors.statusPreteBg,
        borderRadius: BorderRadius.circular(20),
      ),
      alignment: Alignment.center,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(icon, size: 26, color: DirectoColors.statusPreteText),
          const SizedBox(width: 10),
          Text(
            text,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: DirectoColors.statusPreteText,
            ),
          ),
        ],
      ),
    );
  }
}
