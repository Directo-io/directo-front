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
          color: isUber ? DirectoColors.uberText : DirectoColors.deliverooText,
        ),
      ),
    );
    return dimmed ? Opacity(opacity: 0.45, child: badge) : badge;
  }
}

/// Status pill. "Prête" is solid green with a check (RusHour
/// pattern) so ready orders pop from across the kitchen.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (status) {
      OrderStatus.nouvelle => (
          DirectoColors.statusNouvelleBg,
          DirectoColors.statusNouvelleText,
          null,
        ),
      OrderStatus.preparation => (
          DirectoColors.statusPreparationBg,
          DirectoColors.statusPreparationText,
          null,
        ),
      OrderStatus.prete => (
          const Color(0xFF1F9D55),
          Colors.white,
          Icons.check,
        ),
      OrderStatus.terminee => (
          DirectoColors.statusPreteBg,
          DirectoColors.statusPreteText,
          Icons.check,
        ),
      OrderStatus.refusee => (
          DirectoColors.etaRedBg,
          DirectoColors.etaRedText,
          Icons.close,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 15, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            status.label,
            style:
                TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: fg),
          ),
        ],
      ),
    );
  }
}

/// Stable dot color per brand id/name.
Color brandDotColor(String key) {
  const palette = BrandChip._palette;
  var hash = 0;
  for (final unit in key.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return palette[hash % palette.length];
}

/// Brand tag: colored dot (stable per brand) + short brand name.
/// Staff must know WHICH storefront an order belongs to at a
/// glance — multi-brand kitchens cook different menus per brand.
class BrandChip extends StatelessWidget {
  const BrandChip({super.key, required this.label, this.brandId});

  /// Short brand name (already stripped of location suffix).
  final String label;
  final String? brandId;

  static const List<Color> _palette = [
    Color(0xFFFF5027),
    Color(0xFF7C3AED),
    Color(0xFF0E7490),
    Color(0xFFB45309),
    Color(0xFF15803D),
    Color(0xFFBE185D),
  ];

  Color get _dot => brandDotColor(brandId ?? label);

  @override
  Widget build(BuildContext context) {
    if (label.trim().isEmpty) return const SizedBox.shrink();
    return Container(
      constraints: const BoxConstraints(maxWidth: 128),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: DirectoColors.panel,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: DirectoColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(shape: BoxShape.circle, color: _dot),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: DirectoColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
