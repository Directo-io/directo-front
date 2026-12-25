/// Looping new-order alert sound.
///
/// A kitchen that misses an order loses money, so the alert loops
/// until staff act. Every call is wrapped in try/catch: a missing
/// asset, a muted tablet, or an audio-focus fight must never crash
/// the order board — silence is bad, a crash is worse.
library;

import 'package:audioplayers/audioplayers.dart';

class AlertService {
  AlertService([AudioPlayer? player]) : _player = player ?? AudioPlayer();

  final AudioPlayer _player;

  /// True between [newOrderAlert] and [stopAlert]. Makes repeated
  /// calls (state listener + notifier both firing) harmless.
  bool _alerting = false;

  bool get isAlerting => _alerting;

  /// Start (or keep) the looping two-tone beep from
  /// assets/sounds/alert.wav. No-op if already alerting.
  Future<void> newOrderAlert() async {
    if (_alerting) return;
    _alerting = true;
    try {
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.play(AssetSource('sounds/alert.wav'));
    } catch (_) {
      // Missing asset / no audio output: stay silent, never crash.
      _alerting = false;
    }
  }

  /// Stop the alert. Safe to call when nothing is playing.
  Future<void> stopAlert() async {
    _alerting = false;
    try {
      await _player.stop();
    } catch (_) {
      // Already stopped or player gone — nothing to do.
    }
  }

  void dispose() {
    _alerting = false;
    // Fire-and-forget: dispose is synchronous by contract.
    _player.dispose().catchError((_) {});
  }
}
