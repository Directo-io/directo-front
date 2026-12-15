import 'package:directo/core/di/app_providers.dart';
import 'package:directo/core/di/di_container.dart';
import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/theme/app_theme.dart';
// Locations have no repository yet; the list comes from the mock data
import 'package:directo/data/mock/mock_data.dart';
import 'package:directo/domain/models/brand.dart';
import 'package:directo/ui/core/widgets/empty_state.dart';
import 'package:directo/ui/core/widgets/order_status.dart';
import 'package:directo/ui/core/widgets/status_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class BrandsView extends ConsumerStatefulWidget {
  const BrandsView({super.key});

  @override
  ConsumerState<BrandsView> createState() => _BrandsViewState();
}

class _BrandsViewState extends ConsumerState<BrandsView> {
  /// Menu value for "every location" (a null value would read as "dismissed").
  static const _allLocations = '';
  String _locationId = _allLocations;

  /// Asks how long to pause, then pauses the brand (or one of its channels).
  Future<void> _pause(AppStrings s, Brand brand, {Channel? channel}) async {
    final now = DateTime.now();
    final options = <(String, Duration)>[
      (s.pause15, const Duration(minutes: 15)),
      (s.pause30, const Duration(minutes: 30)),
      (s.pause60, const Duration(minutes: 60)),
      (s.untilEndService, DateTime(now.year, now.month, now.day, 23, 59).difference(now)),
    ];
    final picked = await showDialog<(String, Duration)>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(channel == null ? '${s.pause} · ${brand.name}' : '${s.pause} · ${brand.name} · ${channel.name}'),
        children: [
          for (final o in options)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, o),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              child: Text(o.$1, style: const TextStyle(fontSize: AppTokens.textBody)),
            ),
        ],
      ),
    );
    if (picked == null) return;
    try {
      await ref.read(brandRepositoryProvider).setPause(brand.id, channel?.id, picked.$2, picked.$1);
      if (mounted) showMessage(context, '${brand.name} · ${s.paused}');
    } catch (_) {
      if (mounted) showMessage(context, s.actionFailed, error: true);
    }
  }

  Future<void> _setPrepOffset(AppStrings s, Brand brand, int minutes) async {
    try {
      await ref.read(brandRepositoryProvider).setPrepTime(brand.id, null, minutes);
    } catch (_) {
      if (mounted) showMessage(context, s.actionFailed, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final all = ref.watch(brandsProvider).value;
    if (all == null) return const LoadingState();
    final brands = all.where((b) => _locationId == _allLocations || b.locationId == _locationId).toList();

    return Column(
      children: [
        Container(
          width: double.infinity,
          color: AppTokens.surfaceDark,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.navBrands, style: const TextStyle(fontSize: AppTokens.textH1, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
              const SizedBox(height: 8),
              DropdownButton<String>(
                value: _locationId,
                isExpanded: true,
                underline: const SizedBox.shrink(),
                style: const TextStyle(fontSize: AppTokens.textBody, fontWeight: FontWeight.w700, color: AppTokens.onSurface),
                items: [
                  const DropdownMenuItem(value: _allLocations, child: Text('Tous les établissements')),
                  for (final l in MockData.locations) DropdownMenuItem(value: l.id, child: Text(l.name, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _locationId = v ?? _allLocations),
              ),
              const Text(
                'Touchez un canal pour le mettre en pause. La reprise est automatique à la fin de la durée choisie.',
                style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaption),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: brands.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, i) => _BrandCard(
              brand: brands[i],
              onPause: () => _pause(s, brands[i]),
              onPauseChannel: (c) => _pause(s, brands[i], channel: c),
              onPrepOffset: (m) => _setPrepOffset(s, brands[i], m),
            ),
          ),
        ),
      ],
    );
  }
}

class _BrandCard extends StatelessWidget {
  const _BrandCard({required this.brand, required this.onPause, required this.onPauseChannel, required this.onPrepOffset});
  final Brand brand;
  final VoidCallback onPause;
  final ValueChanged<Channel> onPauseChannel;
  final ValueChanged<int> onPrepOffset;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final paused = brand.isPaused;
    final statusColor = paused ? AppTokens.statusPaused : AppTokens.statusOpen;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTokens.surfaceElevated,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: paused ? AppTokens.statusPaused : AppTokens.onSurfaceDisabled, width: paused ? 2 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(brand.name, style: const TextStyle(fontSize: AppTokens.textH2, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
              ),
              StatusPill(
                label: paused ? s.paused : s.open,
                color: statusColor,
                icon: paused ? Icons.pause_circle : Icons.check_circle,
                dense: true,
              ),
            ],
          ),
          if (brand.prepTimeOffsetMinutes > 0) ...[
            const SizedBox(height: 4),
            Text('${s.busyMode} · +${brand.prepTimeOffsetMinutes} ${s.min}',
                style: const TextStyle(color: AppTokens.statusPreparing, fontSize: AppTokens.textCaption, fontWeight: FontWeight.w700)),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in brand.channels)
                ActionChip(
                  avatar: Dot(color: c.isPaused ? AppTokens.statusPaused : AppTokens.statusOpen, size: 8),
                  label: Text(c.name),
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: c.isPaused ? AppTokens.statusPaused : AppTokens.onSurfaceHigh,
                  ),
                  backgroundColor: c.isPaused ? AppTokens.statusPaused.withValues(alpha: 0.12) : AppTokens.surfaceBright,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  onPressed: c.isPaused ? null : () => onPauseChannel(c),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.pause_circle_outline),
                  label: Text(paused ? s.paused : s.pause),
                  onPressed: paused ? null : onPause,
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<int>(
                tooltip: s.busyMode,
                onSelected: onPrepOffset,
                itemBuilder: (_) => [
                  PopupMenuItem(value: 0, child: Text(s.prepNormal)),
                  PopupMenuItem(value: 10, child: Text(s.prepAdd10)),
                  PopupMenuItem(value: 20, child: Text(s.prepAdd20)),
                ],
                child: Container(
                  height: AppTokens.touchMin,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                    border: Border.all(color: AppTokens.onSurfaceDisabled, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.local_fire_department_outlined, color: AppTokens.onSurfaceHigh),
                      const SizedBox(width: 6),
                      Text(s.busyMode, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTokens.onSurfaceHigh)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
