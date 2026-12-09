import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:directo/data/mock/mock_data.dart';
import 'package:directo/domain/models/brand.dart';
import 'package:flutter/material.dart';

class BrandsView extends StatefulWidget {
  const BrandsView({super.key});

  @override
  State<BrandsView> createState() => _BrandsViewState();
}

class _BrandsViewState extends State<BrandsView> {
  String? _restaurantId;
  Duration _duration = const Duration(minutes: 30);

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final brands = MockData.brands.where((b) => _restaurantId == null || b.locationId == _restaurantId).toList();

    return Column(
      children: [
        Container(
          color: AppTokens.surfaceDark,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(s.navBrands, style: const TextStyle(fontSize: AppTokens.textH1, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
                  const Spacer(),
                  DropdownButton<String>(
                    value: _restaurantId,
                    items: MockData.locations.map((l) => DropdownMenuItem(value: l.id, child: Text(l.name))).toList()
                      ..insert(0, const DropdownMenuItem<String>(value: null, child: Text('Tous les établissements'))),
                    onChanged: (v) => setState(() => _restaurantId = v),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Mettez en pause une marque, un canal, ou le restaurant entier. La reprise est automatique.\nDurées : 15 / 30 / 60 min, fin de service, ou jusqu’à reprise manuelle.',
                style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaption),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: brands.length,
            itemBuilder: (context, i) => BrandCard(brand: brands[i], s: s),
          ),
        ),
        _buildPauseControls(s),
      ],
    );
  }

  Widget _buildPauseControls(AppStrings s) {
    return Container(
      color: AppTokens.surfaceDark,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.pauseDuration, style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaption, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _durationChip(s.pause15, const Duration(minutes: 15)),
                        const SizedBox(width: 8),
                        _durationChip(s.pause30, const Duration(minutes: 30)),
                        const SizedBox(width: 8),
                        _durationChip(s.pause60, const Duration(minutes: 60)),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(s.busyMode, style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaption, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _prepChip(s.prepAdd10, 10),
                      const SizedBox(width: 8),
                      _prepChip(s.prepAdd20, 20),
                    ],
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () {},
                  style: ElevatedButton.styleFrom(backgroundColor: AppTokens.statusPaused),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.pause_circle, size: 20),
                      const SizedBox(width: 8),
                      Text(s.pause),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {},
                  style: ElevatedButton.styleFrom(backgroundColor: AppTokens.statusReady),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.play_circle, size: 20),
                      const SizedBox(width: 8),
                      Text(s.resume),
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

  Widget _durationChip(String label, Duration d) {
    final selected = _duration == d;
    return ChoiceChip(
      selected: selected,
      label: Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppTokens.textBodySmall, color: selected ? AppTokens.onSurface : AppTokens.onSurfaceMid)),
      onSelected: (v) => setState(() => _duration = d),
      backgroundColor: AppTokens.surfaceBright,
      selectedColor: AppTokens.statusPaused,
      shape: const StadiumBorder(side: BorderSide(color: AppTokens.onSurfaceDisabled, width: 1)),
      showCheckmark: false,
    );
  }

  Widget _prepChip(String label, int minutes) {
    final selected = _prepMinutes == minutes;
    return ChoiceChip(
      selected: selected,
      label: Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppTokens.textBodySmall, color: selected ? AppTokens.onSurface : AppTokens.onSurfaceMid)),
      onSelected: (v) => setState(() => _prepMinutes = minutes),
      backgroundColor: AppTokens.surfaceBright,
      selectedColor: AppTokens.statusPreparing,
      shape: const StadiumBorder(side: BorderSide(color: AppTokens.onSurfaceDisabled, width: 1)),
      showCheckmark: false,
    );
  }

  int _prepMinutes = 0;
}

class BrandCard extends StatelessWidget {
  const BrandCard({super.key, required this.brand, required this.s});
  final Brand brand;
  final AppStrings s;

  @override
  Widget build(BuildContext context) {
    final paused = brand.isPaused;
    final pausedChannels = brand.channels.where((c) => c.isPaused).toList();
    final allPaused = paused || pausedChannels.length == brand.channels.length;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppTokens.surfaceElevated,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(
          color: paused ? AppTokens.statusPaused.withValues(alpha: 0.6) : AppTokens.onSurfaceDisabled,
          width: paused ? 2 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: paused ? AppTokens.statusPaused : AppTokens.statusOpen,
                              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                            ),
                            child: Icon(
                              paused ? Icons.pause_circle : Icons.check_circle,
                              size: 18,
                              color: AppTokens.inkDark,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            brand.name,
                            style: TextStyle(
                              fontSize: AppTokens.textH2,
                              fontWeight: FontWeight.w800,
                              color: paused ? AppTokens.statusPaused : AppTokens.onSurface,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Dot(color: paused ? AppTokens.statusPaused : AppTokens.statusOpen, size: 10),
                          const SizedBox(width: 6),
                          Text(
                            paused ? s.paused : s.open,
                            style: TextStyle(
                              color: paused ? AppTokens.statusPaused : AppTokens.statusOpen,
                              fontSize: AppTokens.textCaption,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '${brand.channels.length} canaux',
                            style: TextStyle(color: AppTokens.onSurfaceLow, fontSize: AppTokens.textCaptionSmall),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (paused || allPaused)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: AppTokens.statusPaused.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
                    child: Text(s.paused, style: const TextStyle(color: AppTokens.statusPaused, fontWeight: FontWeight.w800, fontSize: AppTokens.textCaption)),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: brand.channels.map((c) => ChannelChip(channel: c, brandId: brand.id)).toList(),
              ),
            ),
            if (pausedChannels.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '${pausedChannels.map((c) => c.name).join(', ')} en pause',
                style: const TextStyle(color: AppTokens.statusPaused, fontSize: AppTokens.textCaptionSmall, fontWeight: FontWeight.w700),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ChannelChip extends StatelessWidget {
  const ChannelChip({super.key, required this.channel, required this.brandId});
  final Channel channel;
  final String brandId;

  @override
  Widget build(BuildContext context) {
    final paused = channel.isPaused;
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: ChoiceChip(
        selected: paused,
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(channel.name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppTokens.textCaption, color: paused ? AppTokens.statusPaused : AppTokens.onSurface)),
            const SizedBox(width: 6),
            Dot(color: paused ? AppTokens.statusPaused : AppTokens.statusOpen, size: 8),
          ],
        ),
        onSelected: (_) {},
        backgroundColor: AppTokens.surfaceBright,
        selectedColor: AppTokens.statusPaused.withValues(alpha: 0.15),
        shape: const StadiumBorder(side: BorderSide(color: AppTokens.onSurfaceDisabled, width: 1)),
        showCheckmark: false,
      ),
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
