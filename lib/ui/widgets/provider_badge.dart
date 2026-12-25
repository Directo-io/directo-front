import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../domain/order.dart';

/// Provider pill: Uber Eats = black/white, Deliveroo = teal/dark.
class ProviderBadge extends StatelessWidget {
  const ProviderBadge({
    super.key,
    required this.provider,
    this.dimmed = false,
  });

  final Provider provider;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final isUber = provider == Provider.uberEats;
    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: isUber ? DirectoColors.uberBg : DirectoColors.deliverooBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        provider.label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
          color:
              isUber ? DirectoColors.uberText : DirectoColors.deliverooText,
        ),
      ),
    );
    return dimmed ? Opacity(opacity: 0.45, child: badge) : badge;
  }
}

/// Status pill (Nouvelle / En préparation / Prête / Terminée / Refusée).
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      OrderStatus.nouvelle => (
          DirectoColors.statusNouvelleBg,
          DirectoColors.statusNouvelleText,
        ),
      OrderStatus.preparation => (
          DirectoColors.statusPreparationBg,
          DirectoColors.statusPreparationText,
        ),
      OrderStatus.prete => (
          DirectoColors.statusPreteBg,
          DirectoColors.statusPreteText,
        ),
      OrderStatus.terminee || OrderStatus.refusee => (
          DirectoColors.statusTermineeBg,
          DirectoColors.statusTermineeText,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.label,
        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: fg),
      ),
    );
  }
}
