import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

/// A loud repeating sound + pulsing card alert until the order is handled.
class NewOrderAlert extends StatefulWidget {
  const NewOrderAlert({super.key, required this.onHandled});
  final VoidCallback onHandled;

  @override
  State<NewOrderAlert> createState() => _NewOrderAlertState();
}

class _NewOrderAlertState extends State<NewOrderAlert> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  late final AudioPlayer _audio;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat(reverse: true);
    _audio = AudioPlayer();
    _playSound();
  }

  void _playSound() async {
    try {
      await _audio.play(AssetSource('sounds/alert.wav'), mode: PlayerMode.lowLatency);
    } catch (_) {}
  }

  @override
  void dispose() {
    _pulse.dispose();
    _audio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return ScaleTransition(
      scale: Tween(begin: 0.95, end: 1.05).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut)),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [AppTokens.statusNew, AppTokens.brandRed]),
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        ),
        child: Row(
          children: [
            const Icon(Icons.notifications_active, color: AppTokens.inkDark, size: 32),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.newOrderAlert, style: const TextStyle(fontSize: AppTokens.textH2, fontWeight: FontWeight.w800, color: AppTokens.inkDark)),
                  const SizedBox(height: 4),
                  Text(s.newOrderDetail, style: TextStyle(color: AppTokens.inkDark.withValues(alpha: 0.85), fontSize: AppTokens.textBodySmall)),
                ],
              ),
            ),
            ElevatedButton(
              onPressed: () {
                _audio.stop();
                widget.onHandled();
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTokens.inkDark),
              child: const Text('TRAITÉE', style: TextStyle(color: AppTokens.onSurface, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }
}
