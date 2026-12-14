import 'package:directo/core/di/app_providers.dart';
import 'package:directo/core/di/di_container.dart';
import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:directo/domain/models/brand.dart';
import 'package:directo/ui/core/widgets/empty_state.dart';
import 'package:directo/ui/core/widgets/order_status.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AutoAcceptView extends ConsumerWidget {
  const AutoAcceptView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final brands = ref.watch(brandsProvider).value;
    if (brands == null) return const LoadingState();

    Future<void> set(Brand brand, String? channelId, bool enabled) async {
      try {
        await ref.read(brandRepositoryProvider).setAutoAccept(brand.id, channelId, enabled);
      } catch (_) {
        if (context.mounted) showMessage(context, s.actionFailed, error: true);
      }
    }

    return Column(
      children: [
        Container(
          width: double.infinity,
          color: AppTokens.surfaceDark,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.navAutoAccept, style: const TextStyle(fontSize: AppTokens.textH1, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
              const SizedBox(height: 8),
              const Text(
                'Les commandes sont acceptées automatiquement par marque et par canal. Jamais pendant une pause.',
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
            itemBuilder: (context, i) {
              final brand = brands[i];
              return Container(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                decoration: BoxDecoration(
                  color: AppTokens.surfaceElevated,
                  borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                  border: Border.all(color: AppTokens.onSurfaceDisabled),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(brand.name, style: const TextStyle(fontSize: AppTokens.textH2, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
                      subtitle: brand.isPaused
                          ? Text(s.paused, style: const TextStyle(color: AppTokens.statusPaused, fontWeight: FontWeight.w700))
                          : null,
                      value: brand.autoAcceptEnabled,
                      activeThumbColor: Colors.white,
                      activeTrackColor: AppTokens.statusReady,
                      onChanged: (v) => set(brand, null, v),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final c in brand.channels)
                          FilterChip(
                            selected: c.autoAcceptEnabled,
                            showCheckmark: false,
                            avatar: Icon(
                              c.autoAcceptEnabled ? Icons.auto_awesome : Icons.do_not_disturb_on_outlined,
                              size: 16,
                              color: c.autoAcceptEnabled ? AppTokens.statusReady : AppTokens.onSurfaceLow,
                            ),
                            label: Text(c.name),
                            labelStyle: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: c.autoAcceptEnabled ? AppTokens.statusReady : AppTokens.onSurfaceMid,
                            ),
                            selectedColor: AppTokens.statusReady.withValues(alpha: 0.12),
                            backgroundColor: AppTokens.surfaceBright,
                            side: BorderSide.none,
                            shape: const StadiumBorder(),
                            onSelected: (v) => set(brand, c.id, v),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        // Not in the repository yet
                        for (final label in [s.schedule, s.maxOrderValue])
                          ActionChip(
                            avatar: const Icon(Icons.lock_clock_outlined, size: 16, color: AppTokens.onSurfaceLow),
                            label: Text('$label · ${s.comingSoon}'),
                            labelStyle: const TextStyle(color: AppTokens.onSurfaceLow, fontSize: AppTokens.textCaption),
                            backgroundColor: Colors.transparent,
                            side: const BorderSide(color: AppTokens.onSurfaceDisabled),
                            shape: const StadiumBorder(),
                            onPressed: () => showComingSoon(context),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
