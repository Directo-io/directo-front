import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:directo/data/mock/mock_data.dart';
import 'package:directo/domain/models/brand.dart';
import 'package:directo/ui/core/widgets/status_pill.dart';
import 'package:flutter/material.dart';

class AutoAcceptView extends StatefulWidget {
  const AutoAcceptView({super.key});

  @override
  State<AutoAcceptView> createState() => _AutoAcceptViewState();
}

class _AutoAcceptViewState extends State<AutoAcceptView> {

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final brands = MockData.brands;

    return Column(
      children: [
        Container(
          color: AppTokens.surfaceDark,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.navAutoAccept, style: const TextStyle(fontSize: AppTokens.textH1, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
              const SizedBox(height: 8),
              Text(
                'L’acceptation automatique s’applique par marque et par canal, avec un planning optionnel et une valeur maximale de commande. Elle est désactivée si la marque ou le canal est en pause.',
                style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaption),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: brands.length,
            itemBuilder: (context, i) => BrandRow(brand: brands[i], s: s),
          ),
        ),
      ],
    );
  }
}

class BrandRow extends StatelessWidget {
  const BrandRow({super.key, required this.brand, required this.s});
  final Brand brand;
  final AppStrings s;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppTokens.surfaceElevated,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppTokens.onSurfaceDisabled, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(brand.name, style: const TextStyle(fontSize: AppTokens.textH2, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
                const Spacer(),
                StatusPill(
                  label: brand.autoAcceptEnabled ? s.autoAccepted : 'Désactivé',
                  color: brand.autoAcceptEnabled ? AppTokens.statusReady : AppTokens.statusRejected,
                  icon: brand.autoAcceptEnabled ? Icons.auto_awesome : Icons.block,
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: brand.channels.map((c) {
                  final enabled = c.autoAcceptEnabled;
                  return Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: ChoiceChip(
                      selected: enabled,
                      label: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(c.name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppTokens.textCaption, color: enabled ? AppTokens.onSurface : AppTokens.onSurfaceMid)),
                        const SizedBox(width: 6),
                        Dot(color: enabled ? AppTokens.statusReady : AppTokens.statusOpen, size: 8),
                      ]),
                      onSelected: (_) {},
                      backgroundColor: AppTokens.surfaceBright,
                      selectedColor: AppTokens.statusReady.withValues(alpha: 0.15),
                      shape: const StadiumBorder(side: BorderSide(color: AppTokens.onSurfaceDisabled, width: 1)),
                      showCheckmark: false,
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                _toggle(s.schedule, false),
                _toggle(s.maxOrderValue, false),
                _toggle(s.neverWhenPaused, true),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _toggle(String label, bool value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Switch(value: value, onChanged: (_) {}),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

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

class Schedule extends StatelessWidget {
  const Schedule({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
