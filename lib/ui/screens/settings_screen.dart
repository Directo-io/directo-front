import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../data/providers.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _baseUrlController;
  late final TextEditingController _tokenController;
  late bool _demoMode;
  late bool _soundOn;
  bool _tokenVisible = false;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider);
    _nameController = TextEditingController(text: settings.restaurantName);
    _baseUrlController = TextEditingController(text: settings.baseUrl);
    _tokenController = TextEditingController(text: settings.token ?? '');
    _demoMode = settings.demoMode;
    _soundOn = settings.soundOn;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _baseUrlController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  void _save() {
    final token = _tokenController.text.trim();
    ref.read(settingsProvider.notifier).save(
          baseUrl: _baseUrlController.text.trim(),
          token: token.isEmpty ? null : token,
          clearToken: token.isEmpty,
          restaurantName: _nameController.text.trim(),
          demoMode: _demoMode,
          soundOn: _soundOn,
        );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Réglages enregistrés')),
      );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(26, 22, 26, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Réglages',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: DirectoColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Connexion au serveur Directo et préférences de la tablette',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: DirectoColors.secondary,
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: DirectoColors.card,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: DirectoColors.border),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: DirectoColors.shadow,
                      blurRadius: 16,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    TextField(
                      controller: _nameController,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Nom du restaurant',
                        hintText: 'Tacos & Co — Lyon 7e',
                        prefixIcon: Icon(
                          Icons.storefront_outlined,
                          color: DirectoColors.faint,
                        ),
                      ),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: DirectoColors.ink,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _baseUrlController,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'URL du serveur DirectoBack',
                        hintText: 'https://api.directo.example',
                        prefixIcon: Icon(
                          Icons.link,
                          color: DirectoColors.faint,
                        ),
                      ),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: DirectoColors.ink,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _tokenController,
                      obscureText: !_tokenVisible,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: InputDecoration(
                        labelText: "Jeton d'accès (Firebase)",
                        hintText: 'Collez le jeton Firebase ID',
                        prefixIcon: const Icon(
                          Icons.key_outlined,
                          color: DirectoColors.faint,
                        ),
                        suffixIcon: IconButton(
                          tooltip: _tokenVisible ? 'Masquer' : 'Afficher',
                          onPressed: () =>
                              setState(() => _tokenVisible = !_tokenVisible),
                          icon: Icon(
                            _tokenVisible
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            color: DirectoColors.secondary,
                          ),
                        ),
                      ),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: DirectoColors.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Divider(height: 32, color: DirectoColors.border),
                    _SwitchRow(
                      icon: Icons.science_outlined,
                      title: 'Mode démo',
                      subtitle:
                          'Commandes simulées, sans connexion au serveur',
                      value: _demoMode,
                      onChanged: (value) =>
                          setState(() => _demoMode = value),
                    ),
                    const SizedBox(height: 8),
                    _SwitchRow(
                      icon: Icons.notifications_active_outlined,
                      title: 'Son des nouvelles commandes',
                      subtitle:
                          'Sonnerie à chaque commande Uber Eats ou Deliveroo',
                      value: _soundOn,
                      onChanged: (value) =>
                          setState(() => _soundOn = value),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 64,
                      child: FilledButton.icon(
                        onPressed: _save,
                        icon: const Icon(Icons.save_outlined, size: 24),
                        label: const Text('Enregistrer les réglages'),
                        style: FilledButton.styleFrom(
                          backgroundColor: DirectoColors.terracotta,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: DirectoColors.panel,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.info_outline,
                      color: DirectoColors.secondary,
                      size: 22,
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'En mode démo, Directo simule des commandes '
                        'Uber Eats et Deliveroo pour tester la tablette '
                        'sans serveur. En mode réel, renseignez l\'URL du '
                        'serveur DirectoBack et un jeton Firebase ID '
                        'valide. Les endpoints de menu et de pause des '
                        'plateformes sont supposés — voir le README pour '
                        'le détail des hypothèses.',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          height: 1.5,
                          color: DirectoColors.secondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, color: DirectoColors.secondary, size: 24),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: DirectoColors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: DirectoColors.secondary,
                ),
              ),
            ],
          ),
        ),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }
}
