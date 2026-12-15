import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:directo/core/di/di_container.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SettingsView extends ConsumerStatefulWidget {
  const SettingsView({super.key});

  @override
  ConsumerState<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends ConsumerState<SettingsView> {
  String _lang = 'fr';
  bool _sound = true;
  double _volume = 0.7;
  bool _pinLock = false;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Column(
      children: [
        Container(
          color: AppTokens.surfaceDark,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.navSettings, style: const TextStyle(fontSize: AppTokens.textH1, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(s.language, style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 12),
                  _langChip(s.french, 'fr'),
                  const SizedBox(width: 8),
                  _langChip(s.english, 'en'),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.sound, style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(Icons.volume_up, color: AppTokens.onSurfaceMid, size: 16),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Slider(
                                value: _volume,
                                onChanged: (v) => setState(() => _volume = v),
                                min: 0,
                                max: 1,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: _playTestSound,
                    icon: const Icon(Icons.music_note),
                    label: Text(s.playSound),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ListTileTheme(
                contentPadding: EdgeInsets.zero,
                child: Column(
                  children: [
                    SwitchListTile(
                      value: _sound,
                      title: Text('Activer le son des nouvelles commandes'),
                      secondary: const Icon(Icons.notifications_active),
                      onChanged: (v) => setState(() => _sound = v),
                      activeColor: AppTokens.brandOrange,
                      dense: true,
                    ),
                    SwitchListTile(
                      value: _pinLock,
                      title: Text(s.pinLockOwner),
                      subtitle: Text(s.pinLockOwnerDesc),
                      secondary: const Icon(Icons.lock),
                      onChanged: (v) => setState(() => _pinLock = v),
                      activeColor: AppTokens.brandOrange,
                      dense: true,
                    ),
                  ],
                ),
              ),
              const Spacer(),
              _logoutRow(s),
            ],
          ),
        ),
      ],
    );
  }

  Widget _langChip(String label, String code) {
    final selected = _lang == code;
    return ChoiceChip(
      selected: selected,
      label: Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppTokens.textBodySmall, color: selected ? AppTokens.onSurface : AppTokens.onSurfaceMid)),
      onSelected: (v) => setState(() => _lang = code),
      backgroundColor: AppTokens.surfaceBright,
      selectedColor: AppTokens.brandOrange,
      shape: const StadiumBorder(side: BorderSide(color: AppTokens.onSurfaceDisabled, width: 1)),
      showCheckmark: false,
    );
  }

  final _player = AudioPlayer();

  /// Plays the same alert staff hear when a new order arrives, at the chosen volume.
  Future<void> _playTestSound() async {
    try {
      await _player.setVolume(_volume);
      await _player.play(AssetSource('sounds/alert.wav'));
    } catch (_) {
      // Browsers may block audio until the page has been interacted with
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Widget _logoutRow(AppStrings s) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(20),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          // The router sends the user back to /login once signed out
          onPressed: () => ref.read(authRepositoryProvider).logout(),
          icon: const Icon(Icons.logout),
          label: Text(s.logout),
          style: OutlinedButton.styleFrom(foregroundColor: AppTokens.brandRed, side: const BorderSide(color: AppTokens.brandRed, width: 1.5)),
        ),
      ),
    );
  }
}
