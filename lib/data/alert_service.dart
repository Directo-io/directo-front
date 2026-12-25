/// New-order alert sounds with per-brand tones and escalation.
///
/// Tones are pitch variants of the built-in beep (playback rate):
/// 0 = Grave, 1 = Classique, 2 = Aigu. Escalation replays the
/// alert louder/faster every 30s until staff act (driven by
/// OrdersNotifier). Every call is try/catch: silence is bad,
/// a crash is worse.
library;

import 'package:audioplayers/audioplayers.dart';

class AlertService {
  AlertService([AudioPlayer? player]) : _player = player ?? AudioPlayer();

  final AudioPlayer _player;
  bool _alerting = false;

  bool get isAlerting => _alerting;

  static const List<String> toneLabels = <String>[
    'Grave',
    'Classique',
    'Aigu',
  ];

  static double rateForTone(int tone) => switch (tone) {
        0 => 0.8,
        2 => 1.3,
        _ => 1.0,
      };

  /// Looping alert at [tone] pitch. No-op if already alerting
  /// (unless [force], used by escalation to raise urgency).
  Future<void> newOrderAlert({
    int tone = 1,
    double volume = 1.0,
    bool force = false,
  }) async {
    if (_alerting && !force) return;
    _alerting = true;
    try {
      await _player.stop();
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.setPlaybackRate(rateForTone(tone));
      await _player.setVolume(volume.clamp(0.0, 1.0));
      await _player.play(AssetSource('sounds/alert.wav'));
    } catch (_) {
      _alerting = false;
    }
  }

  /// One-shot burst (courier-late warning, tone preview).
  Future<void> playBurst({int tone = 1, double volume = 0.9}) async {
    try {
      await _player.stop();
      await _player.setReleaseMode(ReleaseMode.stop);
      await _player.setPlaybackRate(rateForTone(tone));
      await _player.setVolume(volume.clamp(0.0, 1.0));
      await _player.play(AssetSource('sounds/alert.wav'));
      _alerting = false;
    } catch (_) {
      // Silent failure.
    }
  }

  Future<void> stopAlert() async {
    _alerting = false;
    try {
      await _player.stop();
    } catch (_) {
      // Already stopped.
    }
  }

  void dispose() {
    _alerting = false;
    _player.dispose().catchError((_) {});
  }
}
