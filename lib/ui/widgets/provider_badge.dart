import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../domain/order.dart';

/// Provider logo mark (RusHour row pattern): a circular badge
/// instead of a text pill, so staff recognise the platform by
/// colour/shape at a glance. Drawn with Flutter widgets/painters
/// (no downloaded trademark assets): green Uber Eats disc with
/// white micro-wordmark, teal Deliveroo disc with a white
/// kangaroo-ish glyph. The provider name stays available to
/// screen readers via [Semantics].
class ProviderBadge extends StatelessWidget {
  const ProviderBadge({
    super.key,
    required this.provider,
    this.dimmed = false,
    this.size = 40,
  });

  final Provider provider;
  final bool dimmed;

  /// Disc diameter. Rows use 40, the drawer a touch larger.
  final double size;

  @override
  Widget build(BuildContext context) {
    final isUber = provider == Provider.uberEats;
    final badge = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isUber ? const Color(0xFF06C167) : DirectoColors.deliverooBg,
      ),
      alignment: Alignment.center,
      child: isUber
          ? _UberEatsMark(size: size)
          : CustomPaint(
              size: Size.square(size * 0.72),
              painter: const _DeliverooMarkPainter(),
            ),
    );
    return Semantics(
      container: true,
      label: provider.label,
      image: true,
      child: ExcludeSemantics(
        child: dimmed ? Opacity(opacity: 0.45, child: badge) : badge,
      ),
    );
  }
}

/// White "Uber / Eats" micro-wordmark stacked inside the green
/// disc, echoing the round app-icon treatment.
class _UberEatsMark extends StatelessWidget {
  const _UberEatsMark({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final fontSize = size * 0.24;
    final style = TextStyle(
      fontSize: fontSize,
      height: 0.95,
      fontWeight: FontWeight.w900,
      letterSpacing: -0.4,
      color: Colors.white,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text('Uber', style: style),
        Text('Eats', style: style),
      ],
    );
  }
}

/// Simplified white kangaroo glyph for the teal disc: ears, head,
/// leaning body, big foot and tail, drawn as filled paths.
class _DeliverooMarkPainter extends CustomPainter {
  const _DeliverooMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white;
    Offset o(double x, double y) => Offset(x * size.width, y * size.height);
    Path quad(List<(double, double)> pts) {
      final path = Path()
        ..moveTo(o(pts[0].$1, pts[0].$2).dx, o(pts[0].$1, pts[0].$2).dy);
      for (var i = 1; i + 1 < pts.length; i += 2) {
        final c = o(pts[i].$1, pts[i].$2);
        final e = o(pts[i + 1].$1, pts[i + 1].$2);
        path.quadraticBezierTo(c.dx, c.dy, e.dx, e.dy);
      }
      return path..close();
    }

    // Ears.
    canvas.drawPath(
      quad([
        (0.34, 0.22),
        (0.31, 0.02),
        (0.41, 0.05),
        (0.45, 0.14),
        (0.43, 0.24)
      ]),
      paint,
    );
    canvas.drawPath(
      quad([
        (0.50, 0.20),
        (0.49, 0.00),
        (0.58, 0.04),
        (0.60, 0.13),
        (0.57, 0.22)
      ]),
      paint,
    );
    // Head + snout.
    canvas.drawOval(Rect.fromPoints(o(0.30, 0.16), o(0.62, 0.42)), paint);
    canvas.drawPath(
      quad([
        (0.52, 0.28),
        (0.78, 0.30),
        (0.76, 0.40),
        (0.66, 0.47),
        (0.52, 0.43)
      ]),
      paint,
    );
    // Body leaning forward to the big foot.
    final body = Path()
      ..moveTo(o(0.34, 0.36).dx, o(0.34, 0.36).dy)
      ..quadraticBezierTo(o(0.58, 0.42).dx, o(0.58, 0.42).dy, o(0.56, 0.66).dx,
          o(0.56, 0.66).dy)
      ..quadraticBezierTo(o(0.56, 0.82).dx, o(0.56, 0.82).dy, o(0.72, 0.86).dx,
          o(0.72, 0.86).dy)
      ..lineTo(o(0.74, 0.96).dx, o(0.74, 0.96).dy)
      ..lineTo(o(0.34, 0.96).dx, o(0.34, 0.96).dy)
      ..quadraticBezierTo(o(0.24, 0.70).dx, o(0.24, 0.70).dy, o(0.34, 0.36).dx,
          o(0.34, 0.36).dy)
      ..close();
    canvas.drawPath(body, paint);
    // Tail sweeping back from the hip.
    canvas.drawPath(
      quad([
        (0.30, 0.68),
        (0.08, 0.82),
        (0.04, 0.96),
        (0.13, 0.97),
        (0.22, 0.96),
        (0.28, 0.84),
        (0.38, 0.78)
      ]),
      paint,
    );
    // Eye cut-out in disc teal.
    canvas.drawCircle(
      o(0.50, 0.29),
      size.width * 0.045,
      Paint()..color = DirectoColors.deliverooBg,
    );
  }

  @override
  bool shouldRepaint(_DeliverooMarkPainter oldDelegate) => false;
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
