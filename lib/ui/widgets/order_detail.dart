import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;

import '../../core/theme.dart';
import '../../data/api_client.dart';
import '../../data/providers.dart';
import '../../domain/order.dart';
import '../format.dart';
import '../print_flow.dart';
import 'provider_badge.dart';

const List<int> _prepChoices = <int>[10, 15, 20, 30];
const List<String> _rejectReasons = <String>[
  'Restaurant fermé',
  'Trop de commandes',
  'Produit en rupture',
  'Autre raison',
];

/// Open the order detail as a right-side drawer (~58% width, list
/// stays visible on the left, dimmed) — RusHour pattern.
Future<void> showOrderDrawer(BuildContext context, String orderId) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fermer le détail',
    barrierColor: const Color(0x66000000),
    transitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (context, animation, secondaryAnimation) {
      final screenWidth = MediaQuery.sizeOf(context).width;
      final width = screenWidth < 760
          ? screenWidth * 0.92
          : (screenWidth * 0.58).clamp(460.0, 780.0);
      return Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: Colors.white,
          elevation: 24,
          child: SizedBox(
            width: width,
            height: double.infinity,
            child: OrderDrawer(orderId: orderId),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final offset = Tween<Offset>(
        begin: const Offset(1, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut));
      return SlideTransition(position: offset, child: child);
    },
  );
}

/// Drawer content. Watches the orders provider so status changes
/// (accept → préparation → prête) update in place.
class OrderDrawer extends ConsumerStatefulWidget {
  const OrderDrawer({super.key, required this.orderId});

  final String orderId;

  @override
  ConsumerState<OrderDrawer> createState() => _OrderDrawerState();
}

class _OrderDrawerState extends ConsumerState<OrderDrawer> {
  int? _selectedPrep;
  bool _showRejectReasons = false;

  @override
  Widget build(BuildContext context) {
    final orders = ref.watch(ordersProvider).orders;
    KitchenOrder? order;
    for (final candidate in orders) {
      if (candidate.id == widget.orderId) {
        order = candidate;
        break;
      }
    }
    if (order == null) {
      return Column(
        children: <Widget>[
          _topRow(null),
          const Expanded(
            child: Center(
              child: Text(
                'Cette commande n\'est plus dans la liste.',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: DirectoColors.secondary,
                ),
              ),
            ),
          ),
        ],
      );
    }
    _selectedPrep ??= order.prepMinutes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _topRow(order),
        Expanded(child: _scrollContent(order)),
        _actions(order),
      ],
    );
  }

  /// Courier + ETA left; print / phone / close right.
  Widget _topRow(KitchenOrder? order) {
    final courier = order?.courierName;
    final eta = order?.courierEtaMinutes;
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 18, 16, 0),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.delivery_dining,
            size: 26,
            color: DirectoColors.secondary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  courier == null
                      ? 'Livreur en attente d\'attribution'
                      : eta == null
                          ? courier
                          : '$courier · arrivée ~$eta min',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: DirectoColors.ink,
                  ),
                ),
                if (order?.courierStatusLabel != null) ...<Widget>[
                  const SizedBox(height: 4),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: DirectoColors.warnBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      order!.courierStatusLabel!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: DirectoColors.warnText,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (order != null) ...<Widget>[
            IconButton(
              tooltip: 'Imprimer le ticket',
              onPressed: () => printOrderFlow(context, ref, order),
              icon: const Icon(Icons.print_outlined,
                  color: DirectoColors.secondary),
            ),
            IconButton(
              tooltip: 'Téléphone du client',
              onPressed: () => _showPhone(order),
              icon: const Icon(Icons.phone_outlined,
                  color: DirectoColors.secondary),
            ),
          ],
          IconButton(
            tooltip: 'Fermer',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close, color: DirectoColors.secondary),
          ),
        ],
      ),
    );
  }

  void _showPhone(KitchenOrder order) {
    final phone = order.customerPhone?.trim();
    if (phone == null || phone.isEmpty) {
      showSnack(
        context,
        'Numéro du client non fourni par ${order.provider.label}.',
      );
      return;
    }
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(order.customerName),
        content: Text(
          phone,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
        ),
        actions: <Widget>[
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  Widget _scrollContent(KitchenOrder order) {
    final note = order.note?.trim();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 14, 28, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            order.customerName,
            style: const TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: DirectoColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: <Widget>[
              ProviderBadge(provider: order.provider, size: 44),
              if (order.brandLabel.isNotEmpty)
                BrandChip(label: order.brandLabel, brandId: order.brandId),
              Text(
                order.displayNumber,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: DirectoColors.ink,
                ),
              ),
              StatusPill(status: order.status),
              if (order.isScheduled)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                  decoration: BoxDecoration(
                    color: DirectoColors.warnBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Programmée ${formatTime(order.scheduledFor!)}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: DirectoColors.warnText,
                    ),
                  ),
                ),
              Text(
                'Reçue à ${formatTime(order.receivedAt)}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: DirectoColors.secondary,
                ),
              ),
            ],
          ),
          if ((order.customerPhone?.trim().isNotEmpty ?? false) ||
              (order.deliveryPin?.trim().isNotEmpty ?? false)) ...<Widget>[
            const SizedBox(height: 16),
            Wrap(
              spacing: 28,
              runSpacing: 10,
              children: <Widget>[
                if (order.customerPhone?.trim().isNotEmpty ?? false)
                  _DetailField(
                    label: 'TÉLÉPHONE',
                    value: order.customerPhone!.trim(),
                  ),
                if (order.deliveryPin?.trim().isNotEmpty ?? false)
                  _DetailField(
                    label: 'CODE DE REMISE',
                    value: order.deliveryPin!.trim(),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _Chip(formatCents(order.totalCents)),
              _Chip(
                '${order.itemCount} article${order.itemCount > 1 ? 's' : ''}',
              ),
              if (order.customerOrderCount != null)
                _Chip(
                  order.customerOrderCount == 0
                      ? 'Premier client'
                      : '${order.customerOrderCount} commande'
                          '${order.customerOrderCount! > 1 ? 's' : ''} avant',
                ),
              const _Chip('Payée en ligne'),
            ],
          ),
          if (order.courierLate) ...<Widget>[
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                color: DirectoColors.etaRedBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: DirectoColors.red, width: 1.5),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.delivery_dining,
                      color: DirectoColors.red, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Livreur en retard — commande prête depuis '
                      '${order.readyWaitMinutes} min, toujours pas récupérée.',
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: DirectoColors.red,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (order.hasWarnings) ...<Widget>[
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                color: DirectoColors.warnBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: DirectoColors.warnBorder, width: 1.5),
              ),
              child: const Row(
                children: <Widget>[
                  Icon(Icons.warning_amber,
                      color: DirectoColors.warnText, size: 23),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Allergie signalée — vérifiez la préparation '
                      'avant de fermer le sac.',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: DirectoColors.warnText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (note != null && note.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            Text(
              'NOTE DU CLIENT',
              style: _labelStyle,
            ),
            const SizedBox(height: 4),
            Text(
              note,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
                height: 1.4,
                color: DirectoColors.ink,
              ),
            ),
          ],
          const SizedBox(height: 26),
          Text('ARTICLES', style: _labelStyle),
          const SizedBox(height: 6),
          for (final item in order.items) _ItemLines(item: item),
          const Divider(height: 36, color: DirectoColors.border),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              const Text(
                'Total',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: DirectoColors.secondary,
                ),
              ),
              const SizedBox(width: 18),
              Text(
                formatCents(order.totalCents),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: DirectoColors.ink,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static const TextStyle _labelStyle = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.9,
    color: DirectoColors.faint,
  );

  Widget _actions(KitchenOrder order) {
    final notifier = ref.read(ordersProvider.notifier);
    return Container(
      padding: const EdgeInsets.fromLTRB(28, 16, 28, 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: DirectoColors.border)),
      ),
      child: switch (order.status) {
        OrderStatus.nouvelle => _newActions(order),
        OrderStatus.preparation => _preparationActions(order),
        OrderStatus.prete => _PrimaryButton(
            label: 'Remise au livreur',
            icon: Icons.delivery_dining,
            color: DirectoColors.ink,
            onTap: () async {
              notifier.markHandoff(order.id);
              final navigator = Navigator.of(context);
              final messengerContext = context;
              navigator.pop();
              showSnack(
                messengerContext,
                'Commande ${order.displayNumber} remise au livreur.',
              );
              await _reviewPrompt(messengerContext, ref, order);
            },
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

  /// Review flywheel: satisfied -> Google review request,
  /// unhappy -> owner alert instead of a public 1-star.
  /// Demo: snackbar. Live: POST /orders/:id/review-request
  /// (assumed endpoint, see DirectoApiClient.requestReview).
  Future<void> _reviewPrompt(
    BuildContext context,
    WidgetRef ref,
    KitchenOrder order,
  ) async {
    if (!context.mounted) return;
    final satisfied = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Le client semblait satisfait ?'),
        content: Text(
          'Commande ${order.displayNumber} terminée. '
          'Client content : on lui demande un avis Google. '
          'Souci : vous êtes alerté avant l\'avis public.',
          style: const TextStyle(fontSize: 15.5, height: 1.45),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Plus tard'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Il y a eu un souci'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Client satisfait'),
          ),
        ],
      ),
    );
    if (satisfied == null || !context.mounted) return;
    if (ref.read(settingsProvider).demoMode) {
      showSnack(
        context,
        satisfied
            ? 'Démo : demande d\'avis Google envoyée au client.'
            : 'Démo : alerte envoyée au patron, pas d\'avis public.',
      );
      return;
    }
    try {
      await ref.read(apiClientProvider).requestReview(order.id, satisfied);
      if (context.mounted) {
        showSnack(
          context,
          satisfied
              ? 'Demande d\'avis envoyée au client.'
              : 'Alerte envoyée au patron.',
        );
      }
    } catch (e) {
      if (context.mounted) {
        showSnack(
          context,
          'Échec de l\'envoi : '
          '${e is ApiException ? e.message : 'erreur réseau'}',
        );
      }
    }
  }

  /// Accepted/preparing: Deliveroo prep-stage selector, big
  /// Prête button, then Actualiser (sync-status) + Annuler.
  Widget _preparationActions(KitchenOrder order) {
    final notifier = ref.read(ordersProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (order.provider == Provider.deliveroo) ...<Widget>[
          Row(
            children: <Widget>[
              const Text(
                'Étape Deliveroo',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: DirectoColors.secondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final stage in PrepStage.values)
                      _PrepStageChip(
                        stage: stage,
                        selected:
                            (order.prepStage ?? PrepStage.enPreparation) ==
                                stage,
                        onTap: () async {
                          await notifier.setPrepStage(order.id, stage);
                          if (mounted) {
                            showSnack(
                              context,
                              'Étape « ${stage.label} » envoyée à Deliveroo.',
                            );
                          }
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
        ],
        _PrimaryButton(
          label: 'Commande prête',
          icon: Icons.check_circle_outline,
          color: DirectoColors.terracotta,
          onTap: () {
            notifier.markReady(order.id);
            showSnack(
              context,
              'Commande ${order.displayNumber} prête — '
              'le livreur est prévenu.',
            );
          },
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    try {
                      await notifier.syncOrder(order.id);
                      if (mounted) {
                        showSnack(
                          context,
                          'Statut actualisé depuis ${order.provider.label}.',
                        );
                      }
                    } catch (_) {
                      if (mounted) {
                        showSnack(
                          context,
                          'Actualisation impossible, réessayez.',
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.refresh, size: 20),
                  label: const Text('Actualiser'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: DirectoColors.ink,
                    side: const BorderSide(
                        color: DirectoColors.border, width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () => _cancelFlow(order),
                  icon: const Icon(Icons.cancel_outlined, size: 20),
                  label: const Text('Annuler la commande'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: DirectoColors.red,
                    side: const BorderSide(color: DirectoColors.red),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Cancel after accept: reason picker + explicit confirm.
  Future<void> _cancelFlow(KitchenOrder order) async {
    const reasons = <String>[
      'Produit en rupture',
      'Erreur de préparation',
      'Restaurant fermé',
      'Trop de commandes',
      'Autre raison',
    ];
    String? selected;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text('Annuler ${order.displayNumber} ?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'La commande est déjà acceptée. Choisissez un motif, '
                'la plateforme et le client seront prévenus.',
                style: TextStyle(fontSize: 15, height: 1.45),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final reason in reasons)
                    ChoiceChip(
                      label: Text(reason),
                      selected: selected == reason,
                      onSelected: (_) => setLocal(() => selected = reason),
                    ),
                ],
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Retour'),
            ),
            FilledButton(
              onPressed: selected == null
                  ? null
                  : () => Navigator.of(context).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: DirectoColors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text("Confirmer l'annulation"),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || selected == null || !mounted) return;
    await ref.read(ordersProvider.notifier).cancelAccepted(order.id, selected!);
    if (!mounted) return;
    Navigator.of(context).pop();
    showSnack(
      context,
      'Commande ${order.displayNumber} annulée — $selected.',
    );
  }

  Widget _newActions(KitchenOrder order) {
    final notifier = ref.read(ordersProvider.notifier);
    final prep = _selectedPrep ?? order.prepMinutes;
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
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final minutes in _prepChoices)
                    _PrepChip(
                      minutes: minutes,
                      selected: minutes == prep,
                      onTap: () => setState(() => _selectedPrep = minutes),
                    ),
                ],
              ),
            ),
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
                    Navigator.of(context).pop();
                    showSnack(
                      context,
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
              height: 72,
              child: OutlinedButton(
                onPressed: () =>
                    setState(() => _showRejectReasons = !_showRejectReasons),
                style: OutlinedButton.styleFrom(
                  foregroundColor: DirectoColors.red,
                  side:
                      const BorderSide(color: DirectoColors.border, width: 1.5),
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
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
            Expanded(
              child: _PrimaryButton(
                label: 'Accepter la commande',
                icon: Icons.check,
                color: DirectoColors.green,
                onTap: () {
                  notifier.accept(order.id, prep);
                  showSnack(
                    context,
                    'Commande ${order.displayNumber} acceptée — '
                    'prête dans $prep min.',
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

class _DetailField extends StatelessWidget {
  const _DetailField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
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
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: DirectoColors.ink,
          ),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        color: DirectoColors.panel,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: DirectoColors.ink,
        ),
      ),
    );
  }
}

/// Item line with options indented underneath, prices right-aligned.
class _ItemLines extends StatelessWidget {
  const _ItemLines({required this.item});

  final OrderItem item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  '${item.quantity}×  ${item.name}',
                  style: const TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                    color: DirectoColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Text(
                formatCents(item.lineTotalCents),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: DirectoColors.ink,
                ),
              ),
            ],
          ),
          for (final mod in item.modifiers)
            Padding(
              padding: const EdgeInsets.only(left: 34, top: 3),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      mod.isWarning ? '!! ${mod.name}' : mod.name,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight:
                            mod.isWarning ? FontWeight.w800 : FontWeight.w500,
                        color: mod.isWarning
                            ? const Color(0xFFB45309)
                            : DirectoColors.secondary,
                      ),
                    ),
                  ),
                  if (mod.priceCents != 0)
                    Text(
                      formatCents(mod.totalCents),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: DirectoColors.secondary,
                      ),
                    ),
                ],
              ),
            ),
          if (item.instructions?.trim().isNotEmpty ?? false)
            Padding(
              padding: const EdgeInsets.only(left: 34, top: 3),
              child: Text(
                '« ${item.instructions!.trim()} »',
                style: const TextStyle(
                  fontSize: 14.5,
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.w600,
                  color: DirectoColors.secondary,
                ),
              ),
            ),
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
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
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
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: selected ? Colors.white : const Color(0xFF4B4D55),
            ),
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
      height: 72,
      child: FilledButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 26),
        label: Text(label),
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: const TextStyle(
            fontSize: 21,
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
      height: 72,
      decoration: BoxDecoration(
        color: DirectoColors.statusPreteBg,
        borderRadius: BorderRadius.circular(18),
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
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: DirectoColors.statusPreteText,
            ),
          ),
        ],
      ),
    );
  }
}

class _PrepStageChip extends StatelessWidget {
  const _PrepStageChip({
    required this.stage,
    required this.selected,
    required this.onTap,
  });

  final PrepStage stage;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFF00CCBC) : Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? const Color(0xFF00CCBC) : DirectoColors.border,
              width: 2,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                stage == PrepStage.enPreparation
                    ? Icons.soup_kitchen_outlined
                    : Icons.inventory_2_outlined,
                size: 18,
                color: selected ? Colors.white : DirectoColors.secondary,
              ),
              const SizedBox(width: 7),
              Text(
                stage.label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : const Color(0xFF4B4D55),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
