import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme.dart';
import '../../data/alert_service.dart';
import '../../data/background_service.dart';
import '../../data/printer_service.dart';
import '../../data/providers.dart';
import '../../data/recap_pin.dart';
import '../../domain/order.dart';
import '../print_flow.dart';
import '../widgets/device_session_widgets.dart';
import '../widgets/provider_badge.dart';

/// Sections of the settings hub (avatar menu + bottom sub-tabs).
enum SettingsSection { etablissement, marques, integrations, horaires, imprimantes, sons, commandes, apparence, utilisateurs, aide, parametres }

extension SettingsSectionX on SettingsSection {
  String get label => switch (this) {
        SettingsSection.etablissement => 'Mon établissement',
        SettingsSection.marques => 'Marques et établissements',
        SettingsSection.integrations => 'Plateformes connectées',
        SettingsSection.horaires => 'Horaires',
        SettingsSection.imprimantes => 'Imprimantes',
        SettingsSection.sons => 'Sons et notifications',
        SettingsSection.commandes => 'Gestion des commandes',
        SettingsSection.apparence => 'Affichage',
        SettingsSection.utilisateurs => 'Utilisateurs et permissions',
        SettingsSection.aide => 'Aide et assistance',
        SettingsSection.parametres => 'Général',
      };

  IconData get icon => switch (this) {
        SettingsSection.etablissement => Icons.storefront_outlined,
        SettingsSection.marques => Icons.layers_outlined,
        SettingsSection.integrations => Icons.hub_outlined,
        SettingsSection.horaires => Icons.schedule_outlined,
        SettingsSection.imprimantes => Icons.print_outlined,
        SettingsSection.sons => Icons.notifications_outlined,
        SettingsSection.commandes => Icons.receipt_long_outlined,
        SettingsSection.apparence => Icons.palette_outlined,
        SettingsSection.utilisateurs => Icons.people_outline,
        SettingsSection.aide => Icons.help_outline,
        SettingsSection.parametres => Icons.settings_outlined,
      };
}

/// Settings hub: Intégrations / Horaires / Imprimantes / Paramètres
/// with a bottom sub-tab bar (RusHour pattern).
class SettingsScreen extends StatefulWidget {
  SettingsScreen({super.key, this.section = SettingsSection.parametres});

  final SettingsSection section;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late SettingsSection _section = widget.section == SettingsSection.parametres ? SettingsSection.etablissement : widget.section;
  @override Widget build(BuildContext context) {
    return Scaffold(backgroundColor: DirectoColors.bg, body: Row(children: [
      Material(color: DirectoColors.card, child: SizedBox(width: 292,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: EdgeInsets.fromLTRB(20, 20, 20, 16), child: Row(children: [
            IconButton(tooltip: 'Retour', onPressed: () => Navigator.of(context).pop(),
              icon: Icon(Icons.arrow_back, color: DirectoColors.ink)),
            SizedBox(width: 8),
            Text('Réglages', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: DirectoColors.ink)),
          ])),
          Expanded(child: ListView(padding: EdgeInsets.symmetric(horizontal: 12), children: [
            for (final section in SettingsSection.values.where((s) => s != SettingsSection.parametres))
              Padding(padding: EdgeInsets.only(bottom: 2), child: Material(
                color: section == _section ? DirectoColors.panel : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(onTap: () => setState(() => _section = section),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(height: 52, padding: EdgeInsets.symmetric(horizontal: 14),
                    child: Row(children: [
                      Icon(section.icon, size: 22, color: section == _section ? DirectoColors.terracotta : DirectoColors.secondary),
                      SizedBox(width: 14),
                      Expanded(child: Text(section.label, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, fontWeight: section == _section ? FontWeight.w700 : FontWeight.w500,
                          color: section == _section ? DirectoColors.ink : DirectoColors.secondary))),
                    ]))))),
          ])),
          Divider(height: 1, color: DirectoColors.border),
          Consumer(builder: (context, ref, _) {
            final settings = ref.watch(settingsProvider);
            return ListTile(leading: Icon(Icons.logout, color: DirectoColors.red),
              title: Text('Déconnexion', style: TextStyle(color: DirectoColors.red, fontWeight: FontWeight.w600)),
              onTap: () async {
                if (settings.demoMode) { showSnack(context, 'Déconnexion désactivée en mode démo.'); return; }
                final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
                  title: Text('Se déconnecter ?'),
                  content: Text('Vous devrez vous reconnecter avec l\'e-mail et le mot de passe du restaurant.'),
                  actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: Text('Annuler')),
                    FilledButton(onPressed: () => Navigator.pop(context, true), child: Text('Se déconnecter'))]));
                if (ok == true) { await ref.read(authServiceProvider).signOut();
                  if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst); }
              });
          }),
          Padding(padding: EdgeInsets.all(16),
            child: Text('Directo · Version 2.3.0', style: TextStyle(fontSize: 12.5, color: DirectoColors.faint))),
        ]))),
      VerticalDivider(width: 1, color: DirectoColors.border),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: EdgeInsets.fromLTRB(28, 24, 28, 8),
          child: Text(_section.label, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: DirectoColors.ink))),
        Expanded(child: switch (_section) {
          SettingsSection.integrations || SettingsSection.marques => _IntegrationsSection(),
          SettingsSection.horaires => _HorairesSection(),
          SettingsSection.imprimantes => _ImprimantesSection(),
          SettingsSection.apparence => _ApparenceSection(),
          SettingsSection.aide => _AideSection(),
          SettingsSection.utilisateurs => ListView(padding: EdgeInsets.all(28), children: [_RecapPinCard()]),
          SettingsSection.sons => _SonsSection(),
          SettingsSection.commandes => _CommandesSection(),
          _ => _ParametresSection(),
        }),
      ])),
    ]));
  }
}

class _ApparenceSection extends ConsumerWidget {
  @override Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    Widget row(String title, String subtitle, Widget trailing) => Container(
      padding: EdgeInsets.all(20), margin: EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: DirectoColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DirectoColors.border)),
      child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          Text(title, style: TextStyle(fontSize: 16.5,
            fontWeight: FontWeight.w600, color: DirectoColors.ink)),
          SizedBox(height: 4),
          Text(subtitle, style: TextStyle(fontSize: 14,
            color: DirectoColors.secondary))])),
        trailing]));
    return ListView(padding: EdgeInsets.all(28), children: [
      row('Affichage des commandes',
        'Cartes lisibles de loin, ou liste compacte pour les gros volumes.',
        SegmentedButton<String>(segments: [
          ButtonSegment(value: 'cards', label: Text('Cartes'),
            icon: Icon(Icons.grid_view_rounded)),
          ButtonSegment(value: 'list', label: Text('Liste'),
            icon: Icon(Icons.view_list_rounded))],
          selected: {settings.ordersLayout}, showSelectedIcon: false,
          onSelectionChanged: (v) => notifier.setOrdersLayout(v.first))),
      row('Densité des cartes',
        'Confortable pour la lisibilité, Compact pour voir plus de commandes.',
        SegmentedButton<String>(segments: [
          ButtonSegment(value: 'comfortable', label: Text('Confortable'),
            icon: Icon(Icons.view_agenda_outlined)),
          ButtonSegment(value: 'compact', label: Text('Compact'),
            icon: Icon(Icons.density_small))],
          selected: {settings.ordersDensity}, showSelectedIcon: false,
          onSelectionChanged: (v) => notifier.setOrdersDensity(v.first))),
      row('Mode cuisine',
        'Plein écran commandes : navigation masquée, articles agrandis, chiffres masqués.',
        Switch(value: settings.kitchenMode,
          onChanged: notifier.setKitchenMode)),
    ]);
  }
}

class _SonsSection extends ConsumerWidget {
  @override Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    return ListView(padding: EdgeInsets.all(28), children: [
      _SwitchRow(icon: Icons.notifications_active_outlined,
        title: 'Son des nouvelles commandes',
        subtitle: 'Sonnerie à chaque commande Uber Eats ou Deliveroo',
        value: settings.soundOn, onChanged: notifier.setSoundOn),
      SizedBox(height: 14),
      _SwitchRow(icon: Icons.volume_up_outlined,
        title: 'Escalade sonore',
        subtitle: 'Répéter l’alerte toutes les 30 s jusqu’à acceptation ou refus',
        value: settings.soundEscalation,
        onChanged: notifier.setSoundEscalation),
      SizedBox(height: 14),
      _SwitchRow(icon: Icons.delivery_dining,
        title: 'Alerte livreur en retard',
        subtitle: 'Son si une commande prête attend son livreur plus de 10 minutes',
        value: settings.courierLateSound,
        onChanged: notifier.setCourierLateSound),
      Divider(height: 40, color: DirectoColors.border),
      _BrandTonesSection(),
    ]);
  }
}

class _CommandesSection extends ConsumerWidget {
  @override Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    return ListView(padding: EdgeInsets.all(28), children: [
      _SwitchRow(icon: Icons.bolt_outlined,
        title: 'Acceptation automatique',
        subtitle: 'Accepter chaque nouvelle commande sans toucher',
        value: settings.autoAccept, onChanged: notifier.setAutoAccept),
      SizedBox(height: 18),
      Row(children: [
        Icon(Icons.timer_outlined, color: DirectoColors.secondary, size: 24),
        SizedBox(width: 14),
        Expanded(child: Text('Temps de préparation par défaut',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700,
            color: DirectoColors.ink))),
        IconButton(
          onPressed: () => notifier.setPrepMinutes(settings.prepMinutes - 5),
          icon: Icon(Icons.remove_circle_outline),
          color: DirectoColors.charcoal, iconSize: 30),
        SizedBox(width: 76, child: Text('${settings.prepMinutes} min',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800,
            color: DirectoColors.ink))),
        IconButton(
          onPressed: () => notifier.setPrepMinutes(settings.prepMinutes + 5),
          icon: Icon(Icons.add_circle_outline),
          color: DirectoColors.charcoal, iconSize: 30),
      ]),
      Divider(height: 40, color: DirectoColors.border),
      _SupplierSection(),
    ]);
  }
}

class _AideSection extends StatelessWidget {
  @override Widget build(BuildContext context) => ListView(padding: EdgeInsets.all(28), children: [
    for (final (icon, title, body) in [
      (Icons.receipt_long_outlined, 'Une commande n\'arrive pas',
       'Vérifiez l\'indicateur de connexion en haut de l\'écran, puis Plateformes connectées : la marque doit être ouverte sur Uber Eats et Deliveroo.'),
      (Icons.print_outlined, 'Imprimer un ticket',
       'Ouvrez la commande puis touchez Imprimer. Directo n\'imprime jamais automatiquement.'),
      (Icons.pause_circle_outline, 'Mettre en pause',
       'Bouton Pause en haut de l\'écran : suspendez une marque ou toutes, puis rouvrez quand la cuisine est prête.'),
      (Icons.support_agent_outlined, 'Contacter Directo',
       'Écrivez à l\'équipe Directo depuis l\'adresse du restaurant en précisant la marque et le numéro de commande.'),
    ]) Container(padding: EdgeInsets.all(20), margin: EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: DirectoColors.card, borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DirectoColors.border)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 26, color: DirectoColors.terracotta), SizedBox(width: 16),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: DirectoColors.ink)),
          SizedBox(height: 6), Text(body, style: TextStyle(fontSize: 14.5, height: 1.45, color: DirectoColors.secondary))]))])),
  ]);
}

// =====================================================================
// Intégrations
// =====================================================================

class _IntegrationsSection extends ConsumerStatefulWidget {
  _IntegrationsSection();

  @override
  ConsumerState<_IntegrationsSection> createState() =>
      _IntegrationsSectionState();
}

class _IntegrationsSectionState extends ConsumerState<_IntegrationsSection> {
  String? _brandId;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final brands = ref.watch(brandsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return ListView(
      padding: EdgeInsets.fromLTRB(28, 22, 28, 28),
      children: <Widget>[
        Wrap(
          spacing: 36,
          runSpacing: 16,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            _LabeledDropdown(
              label: 'RESTAURANT',
              child: DropdownButton<String>(
                value: settings.restaurantName,
                underline: SizedBox.shrink(),
                style: _dropdownStyle,
                items: <DropdownMenuItem<String>>[
                  DropdownMenuItem<String>(
                    value: settings.restaurantName,
                    child: Text(settings.restaurantName),
                  ),
                ],
                onChanged: (_) {},
              ),
            ),
            _LabeledDropdown(
              label: 'MARQUE',
              child: DropdownButton<String?>(
                value: _brandId,
                underline: SizedBox.shrink(),
                style: _dropdownStyle,
                items: <DropdownMenuItem<String?>>[
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Toutes les marques'),
                  ),
                  for (final brand in brands)
                    DropdownMenuItem<String?>(
                      value: brand.id,
                      child: Text(brand.name),
                    ),
                ],
                onChanged: (value) => setState(() => _brandId = value),
              ),
            ),
          ],
        ),
        SizedBox(height: 26),
        Text(
          'PLATEFORMES CONNECTÉES',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
            color: DirectoColors.faint,
          ),
        ),
        SizedBox(height: 8),
        for (final provider in Provider.values)
          Container(
            padding: EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: DirectoColors.border)),
            ),
            child: Row(
              children: <Widget>[
                ProviderBadge(
                  provider: provider,
                  dimmed: !settings.isOpen(provider),
                ),
                SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        provider.label,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: DirectoColors.ink,
                        ),
                      ),
                      Text(
                        settings.demoMode
                            ? 'Connecté (démo) · commandes simulées'
                            : 'Connecté',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: DirectoColors.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: settings.isOpen(provider)
                        ? DirectoColors.statusPreteBg
                        : DirectoColors.statusPreparationBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    settings.isOpen(provider) ? 'Ouvert' : 'En pause',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: settings.isOpen(provider)
                          ? DirectoColors.statusPreteText
                          : DirectoColors.statusPreparationText,
                    ),
                  ),
                ),
                SizedBox(width: 12),
                Switch(
                  value: settings.isOpen(provider),
                  onChanged: (open) => notifier.setProviderOpen(provider, open),
                ),
              ],
            ),
          ),
        SizedBox(height: 26),
        Text(
          'MAGASINS PAR MARQUE',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
            color: DirectoColors.faint,
          ),
        ),
        SizedBox(height: 4),
        for (final brand in brands)
          if (_brandId == null || _brandId == brand.id) ...<Widget>[
            Padding(
              padding: EdgeInsets.only(top: 14, bottom: 2),
              child: Row(
                children: <Widget>[
                  BrandChip(label: brand.shortName, brandId: brand.id),
                  SizedBox(width: 10),
                  Text(
                    brand.open ? 'Marque ouverte' : 'Marque en pause',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: brand.open
                          ? DirectoColors.statusPreteText
                          : Color(0xFFB45309),
                    ),
                  ),
                ],
              ),
            ),
            if (brand.stores.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  'Aucun magasin lié pour cette marque.',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: DirectoColors.faint,
                  ),
                ),
              ),
            for (final store in brand.stores)
              Container(
                padding: EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  border:
                      Border(bottom: BorderSide(color: DirectoColors.border)),
                ),
                child: Row(
                  children: <Widget>[
                    ProviderBadge(
                        provider: store.provider, dimmed: !store.open),
                    SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        brand.shortName,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: DirectoColors.ink,
                        ),
                      ),
                    ),
                    Text(
                      store.open ? 'Ouvert' : 'En pause',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: store.open
                            ? DirectoColors.statusPreteText
                            : Color(0xFFB45309),
                      ),
                    ),
                    SizedBox(width: 8),
                    Switch(
                      value: store.open,
                      onChanged: (open) async {
                        final error = await ref
                            .read(brandsProvider.notifier)
                            .setStoreOpen(brand.id, store.storeId, open);
                        if (error != null && context.mounted) {
                          showSnack(context, error);
                        }
                      },
                    ),
                  ],
                ),
              ),
          ],
        SizedBox(height: 18),
        Text(
          'La pause par marque se règle depuis le bouton PAUSE. '
          'Ici, chaque magasin (marque × plateforme) se coupe '
          'individuellement, sans toucher aux autres.',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            height: 1.45,
            color: DirectoColors.secondary,
          ),
        ),
      ],
    );
  }

  static TextStyle _dropdownStyle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: DirectoColors.ink,
  );
}

class _LabeledDropdown extends StatelessWidget {
  _LabeledDropdown({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
            color: DirectoColors.faint,
          ),
        ),
        child,
      ],
    );
  }
}

// =====================================================================
// Horaires
// =====================================================================

class _DayHours {
  _DayHours({required this.open, required this.from, required this.to});

  bool open;
  TimeOfDay from;
  TimeOfDay to;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'open': open,
        'from': from.hour * 60 + from.minute,
        'to': to.hour * 60 + to.minute,
      };

  static _DayHours fromJson(Map<String, dynamic> json) {
    TimeOfDay decode(Object? value, TimeOfDay fallback) {
      final minutes = value is int ? value : null;
      if (minutes == null) return fallback;
      return TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
    }

    return _DayHours(
      open: json['open'] as bool? ?? true,
      from: decode(json['from'], TimeOfDay(hour: 11, minute: 0)),
      to: decode(json['to'], TimeOfDay(hour: 23, minute: 0)),
    );
  }
}

class _HorairesSection extends StatefulWidget {
  _HorairesSection();

  @override
  State<_HorairesSection> createState() => _HorairesSectionState();
}

class _HorairesSectionState extends State<_HorairesSection> {
  static const List<String> _days = <String>[
    'Lundi',
    'Mardi',
    'Mercredi',
    'Jeudi',
    'Vendredi',
    'Samedi',
    'Dimanche',
  ];
  static const String _prefsKey = 'directo.horaires';

  late List<_DayHours> _hours;

  @override
  void initState() {
    super.initState();
    _hours = [
      for (var i = 0; i < 7; i++)
        _DayHours(
          open: i != 6,
          from: TimeOfDay(hour: 11, minute: 0),
          to: TimeOfDay(hour: i >= 4 ? 23 : 22, minute: 30),
        ),
    ];
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || !mounted) return;
      final decoded = jsonDecode(raw);
      if (decoded is List && decoded.length == 7) {
        setState(() {
          _hours = [
            for (final entry in decoded)
              _DayHours.fromJson(
                Map<String, dynamic>.from(entry as Map),
              ),
          ];
        });
      }
    } catch (_) {
      // Defaults stand.
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode([for (final day in _hours) day.toJson()]),
      );
    } catch (_) {
      // Best-effort.
    }
  }

  String _fmt(TimeOfDay time) => '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  Future<void> _pickTime(int index, {required bool from}) async {
    final day = _hours[index];
    final picked = await showTimePicker(
      context: context,
      initialTime: from ? day.from : day.to,
      helpText: from ? 'Heure d\'ouverture' : 'Heure de fermeture',
    );
    if (picked == null) return;
    setState(() {
      if (from) {
        day.from = picked;
      } else {
        day.to = picked;
      }
    });
    await _persist();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(28, 22, 28, 28),
      children: <Widget>[
        Text(
          'Horaires d\'ouverture',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: DirectoColors.ink,
          ),
        ),
        SizedBox(height: 4),
        Text(
          'Touchez une heure pour la modifier. En dehors de ces '
          'horaires, les plateformes ne doivent plus envoyer de commandes.',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            height: 1.45,
            color: DirectoColors.secondary,
          ),
        ),
        SizedBox(height: 18),
        for (var i = 0; i < 7; i++)
          Container(
            padding: EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: DirectoColors.border)),
            ),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 130,
                  child: Text(
                    _days[i],
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: DirectoColors.ink,
                    ),
                  ),
                ),
                if (_hours[i].open) ...<Widget>[
                  _TimeButton(
                    label: _fmt(_hours[i].from),
                    onTap: () => _pickTime(i, from: true),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      '→',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: DirectoColors.faint,
                      ),
                    ),
                  ),
                  _TimeButton(
                    label: _fmt(_hours[i].to),
                    onTap: () => _pickTime(i, from: false),
                  ),
                ] else
                  Text(
                    'Fermé',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: DirectoColors.red,
                    ),
                  ),
                Spacer(),
                Switch(
                  value: _hours[i].open,
                  onChanged: (open) {
                    setState(() => _hours[i].open = open);
                    _persist();
                  },
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TimeButton extends StatelessWidget {
  _TimeButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: DirectoColors.panel,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: DirectoColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================================================
// Imprimantes (autoscan Wi-Fi + Bluetooth)
// =====================================================================

class _ImprimantesSection extends ConsumerStatefulWidget {
  _ImprimantesSection();

  @override
  ConsumerState<_ImprimantesSection> createState() =>
      _ImprimantesSectionState();
}

class _ImprimantesSectionState extends ConsumerState<_ImprimantesSection> {
  late final TextEditingController _ipController;
  late final TextEditingController _portController;
  bool _scanning = false;
  String _scanStatus = '';
  List<DiscoveredPrinter> _found = [];
  final List<String> _scanNotes = [];

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider);
    _ipController = TextEditingController(text: settings.printerIp);
    _portController =
        TextEditingController(text: settings.printerPort.toString());
  }

  @override
  void dispose() {
    _ipController.dispose();
    _portController.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    setState(() {
      _scanning = true;
      _found = [];
      _scanNotes.clear();
      _scanStatus = 'Recherche sur le réseau Wi-Fi…';
    });
    const printer = PrinterService();
    final found = <DiscoveredPrinter>[];

    // Bluetooth first: instant, and triggers the permission prompt.
    try {
      final paired = await printer.listPairedBluetooth();
      found.addAll(paired);
      if (paired.isEmpty) {
        _scanNotes.add(
          'Bluetooth : aucun appareil appairé. Appairez d\'abord '
          'l\'imprimante dans les réglages Android.',
        );
      }
    } on PrinterException catch (e) {
      _scanNotes.add('Bluetooth : ${e.message}');
    }

    try {
      final wifi = await printer.scanWifiPrinters(
        onProgress: (probed, total, foundCount) {
          if (!mounted) return;
          setState(() {
            _scanStatus = 'Recherche Wi-Fi… $probed/$total adresses'
                '${foundCount > 0 ? ' · $foundCount trouvée(s)' : ''}';
          });
        },
      );
      found.addAll(wifi);
      if (wifi.isEmpty) {
        _scanNotes.add(
          'Wi-Fi : aucune imprimante trouvée sur le port 9100. '
          'Vérifiez qu\'elle est allumée et sur le même réseau.',
        );
      }
    } on PrinterException catch (e) {
      _scanNotes.add('Wi-Fi : ${e.message}');
    }

    if (!mounted) return;
    setState(() {
      _scanning = false;
      _found = found;
      _scanStatus = found.isEmpty
          ? 'Aucune imprimante trouvée.'
          : '${found.length} imprimante(s) trouvée(s) — touchez pour sélectionner.';
    });
  }

  void _select(DiscoveredPrinter printer) {
    ref.read(settingsProvider.notifier).setPrinter(
          kind: printer.kind,
          name: printer.name,
          ip: printer.ip,
          port: printer.port,
          address: printer.address,
        );
    if (printer.kind == PrinterKind.wifi) {
      _ipController.text = printer.ip;
      _portController.text = printer.port.toString();
    }
    showSnack(context, 'Imprimante sélectionnée : ${printer.name}');
  }

  Future<void> _testPrint() async {
    final settings = ref.read(settingsProvider);
    if (!settings.hasPrinter) {
      showSnack(context, 'Sélectionnez d\'abord une imprimante.');
      return;
    }
    const printer = PrinterService();
    try {
      switch (settings.printerKind) {
        case PrinterKind.wifi:
          await printer.printTestWifi(
            host: settings.printerIp,
            port: settings.printerPort,
            restaurantName: settings.restaurantName,
            demoMode: settings.demoMode,
          );
        case PrinterKind.bluetooth:
          await printer.printBluetoothBytes(
            settings.printerAddress,
            printer.buildTestBytes(
              restaurantName: settings.restaurantName,
              demoMode: settings.demoMode,
            ),
          );
        case PrinterKind.none:
          return;
      }
      ref.read(printerStatusProvider.notifier).recordPrintResult(true);
      ref.read(deviceSessionProvider.notifier).heartbeatNow();
      if (!mounted) return;
      showSnack(context, 'Ticket de test envoyé à ${settings.printerLabel}');
    } on PrinterException catch (e) {
      ref.read(printerStatusProvider.notifier).recordPrintResult(false);
      ref.read(deviceSessionProvider.notifier).heartbeatNow();
      if (!mounted) return;
      showSnack(context, e.message);
    } catch (_) {
      ref.read(printerStatusProvider.notifier).recordPrintResult(false);
      ref.read(deviceSessionProvider.notifier).heartbeatNow();
      if (!mounted) return;
      showSnack(context, 'Échec du ticket de test.');
    }
  }

  bool _isSelected(DiscoveredPrinter printer, AppSettings settings) {
    return switch (printer.kind) {
      PrinterKind.wifi => settings.printerKind == PrinterKind.wifi &&
          settings.printerIp == printer.ip &&
          settings.printerPort == printer.port,
      PrinterKind.bluetooth => settings.printerKind == PrinterKind.bluetooth &&
          settings.printerAddress == printer.address,
      PrinterKind.none => false,
    };
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final printerStatus = ref.watch(printerStatusProvider);

    return ListView(
      padding: EdgeInsets.fromLTRB(28, 22, 28, 28),
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(Icons.print_outlined,
                size: 30, color: DirectoColors.secondary),
            SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    settings.printerLabel,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: DirectoColors.ink,
                    ),
                  ),
                  Text(
                    settings.hasPrinter
                        ? settings.printerKind == PrinterKind.bluetooth
                            ? 'Bluetooth · ${settings.printerAddress}'
                            : 'Wi-Fi · ${settings.printerIp}:${settings.printerPort}'
                        : 'Impression uniquement au tap sur Imprimer, '
                            'jamais automatique. Fonctionne en démo.',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: DirectoColors.secondary,
                    ),
                  ),
                ],
              ),
            ),
            if (settings.hasPrinter)
              OutlinedButton.icon(
                onPressed: _testPrint,
                icon: Icon(Icons.receipt_long_outlined, size: 19),
                label: Text('Ticket de test'),
                style: _outlineStyle,
              ),
          ],
        ),
        if (settings.hasPrinter) ...[
          SizedBox(height: 16),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: printerStatus.status == PrinterStatus.offline
                  ? Color(0xFFFEE2E2)
                  : printerStatus.status == PrinterStatus.online
                      ? DirectoColors.statusPreteBg
                      : DirectoColors.warnBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: printerStatus.status == PrinterStatus.offline
                    ? DirectoColors.red
                    : printerStatus.status == PrinterStatus.online
                        ? DirectoColors.green
                        : DirectoColors.warnBorder,
              ),
            ),
            child: Row(children: [
              Icon(
                printerStatus.status == PrinterStatus.offline
                    ? Icons.print_disabled_outlined
                    : Icons.print_outlined,
                color: printerStatus.status == PrinterStatus.offline
                    ? DirectoColors.red
                    : printerStatus.status == PrinterStatus.online
                        ? DirectoColors.green
                        : DirectoColors.warnText,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  printerStatus.status == PrinterStatus.offline
                      ? 'Imprimante hors ligne — vérifiez qu\'elle est '
                          'allumée et sur le même réseau Wi-Fi.'
                      : printerStatus.status.label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: DirectoColors.ink,
                  ),
                ),
              ),
              if (settings.printerKind == PrinterKind.wifi)
                OutlinedButton(
                  onPressed: printerStatus.probing
                      ? null
                      : () => ref
                          .read(printerStatusProvider.notifier)
                          .probeNow(),
                  child: Text(printerStatus.probing
                      ? 'Vérification…'
                      : 'Revérifier'),
                ),
            ]),
          ),
        ],
        SizedBox(height: 24),
        SizedBox(
          height: 60,
          child: FilledButton.icon(
            onPressed: _scanning ? null : _scan,
            icon: _scanning
                ? SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: DirectoColors.card,
                    ),
                  )
                : Icon(Icons.radar, size: 24),
            label: Text(
              _scanning
                  ? 'Recherche en cours…'
                  : 'Rechercher une imprimante (Wi-Fi + Bluetooth)',
            ),
            style: FilledButton.styleFrom(
              backgroundColor: DirectoColors.terracotta,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        if (_scanStatus.isNotEmpty) ...<Widget>[
          SizedBox(height: 14),
          Text(
            _scanStatus,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: DirectoColors.secondary,
            ),
          ),
        ],
        for (final note in _scanNotes)
          Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              note,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                height: 1.4,
                color: DirectoColors.faint,
              ),
            ),
          ),
        SizedBox(height: 10),
        for (final printer in _found)
          Container(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: DirectoColors.border)),
            ),
            child: ListTile(
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              leading: Icon(
                printer.kind == PrinterKind.bluetooth
                    ? Icons.bluetooth
                    : Icons.wifi,
                size: 28,
                color: DirectoColors.secondary,
              ),
              title: Text(
                printer.name,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: DirectoColors.ink,
                ),
              ),
              subtitle: Text(
                printer.subtitle,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: DirectoColors.secondary,
                ),
              ),
              trailing: _isSelected(printer, settings)
                  ? Icon(Icons.check_circle,
                      color: Color(0xFF1F9D55), size: 28)
                  : Icon(Icons.chevron_right, color: DirectoColors.faint),
              onTap: () => _select(printer),
            ),
          ),
        SizedBox(height: 28),
        Text(
          'ADRESSE MANUELLE (WI-FI)',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
            color: DirectoColors.faint,
          ),
        ),
        SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              flex: 3,
              child: TextField(
                controller: _ipController,
                keyboardType: TextInputType.number,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: 'Adresse IP de l\'imprimante',
                  hintText: '192.168.1.50',
                  prefixIcon:
                      Icon(Icons.print_outlined, color: DirectoColors.faint),
                ),
                style: _fieldStyle,
              ),
            ),
            SizedBox(width: 14),
            Expanded(
              child: TextField(
                controller: _portController,
                keyboardType: TextInputType.number,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: 'Port',
                  hintText: '9100',
                ),
                style: _fieldStyle,
              ),
            ),
            SizedBox(width: 14),
            SizedBox(
              height: 56,
              child: OutlinedButton(
                onPressed: () {
                  final ip = _ipController.text.trim();
                  if (ip.isEmpty) {
                    showSnack(context, 'Renseignez une adresse IP.');
                    return;
                  }
                  _select(DiscoveredPrinter(
                    kind: PrinterKind.wifi,
                    name: 'Imprimante $ip',
                    ip: ip,
                    port: int.tryParse(_portController.text.trim()) ?? 9100,
                  ));
                },
                style: _outlineStyle,
                child: Text('Utiliser'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  static TextStyle _fieldStyle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: DirectoColors.ink,
  );

  static final ButtonStyle _outlineStyle = OutlinedButton.styleFrom(
    foregroundColor: DirectoColors.ink,
    side: BorderSide(color: DirectoColors.border, width: 1.5),
    padding: EdgeInsets.symmetric(horizontal: 20, vertical: 14),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    textStyle: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
  );
}

// =====================================================================
// Paramètres
// =====================================================================

class _ParametresSection extends ConsumerStatefulWidget {
  _ParametresSection();

  @override
  ConsumerState<_ParametresSection> createState() => _ParametresSectionState();
}

class _ParametresSectionState extends ConsumerState<_ParametresSection> {
  late final TextEditingController _nameController;
  late final TextEditingController _baseUrlController;
  late final TextEditingController _accountController;
  late bool _demoMode; bool _devUnlocked = false; int _versionTaps = 0;
  late bool _soundOn;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider);
    _nameController = TextEditingController(text: settings.restaurantName);
    _baseUrlController = TextEditingController(text: settings.baseUrl);
    _accountController = TextEditingController(text: settings.accountId);
    _demoMode = settings.demoMode;
    _soundOn = settings.soundOn;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _baseUrlController.dispose();
    _accountController.dispose();
    super.dispose();
  }

  void _save() {
    ref.read(settingsProvider.notifier).save(
          // Internal fields only apply when unlocked/visible;
          // otherwise a stale controller would stomp the account
          // selected from /me memberships.
          baseUrl: _devUnlocked ? _baseUrlController.text.trim() : null,
          accountId: _devUnlocked ? _accountController.text.trim() : null,
          restaurantName: _nameController.text.trim(),
          demoMode: _demoMode,
          soundOn: _soundOn,
        );
    showSnack(context, 'Réglages enregistrés');
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return ListView(
      padding: EdgeInsets.fromLTRB(28, 22, 28, 28),
      children: <Widget>[
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _AccountSection(),
                Divider(height: 40, color: DirectoColors.border),
                TextField(
                  controller: _nameController,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: 'Nom du restaurant',
                    hintText: 'Tacos & Co — Lyon 7e',
                    prefixIcon: Icon(
                      Icons.storefront_outlined,
                      color: DirectoColors.faint,
                    ),
                  ),
                  style: _fieldStyle,
                ),
                SizedBox(height: 16),
                if (_devUnlocked) ...[
                TextField(
                  controller: _baseUrlController,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: 'URL du serveur (interne)',
                    hintText: 'https://…',
                    helperText:
                        'Configuration interne Directo.',
                    prefixIcon: Icon(Icons.link, color: DirectoColors.faint),
                  ),
                  style: _fieldStyle,
                ),
                SizedBox(height: 16),
                TextField(
                  controller: _accountController,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: 'Identifiant du compte (interne)',
                    hintText: 'Fourni par Directo',
                    helperText:
                        'Configuration interne Directo.',
                    prefixIcon:
                        Icon(Icons.badge_outlined, color: DirectoColors.faint),
                  ),
                  style: _fieldStyle,
                ),
                ],
                Divider(height: 40, color: DirectoColors.border),
                _SwitchRow(
                  icon: Icons.science_outlined,
                  title: 'Mode démo',
                  subtitle: 'Commandes simulées, sans connexion au serveur. '
                      'Désactivez pour passer en production. Appliqué immédiatement.',
                  value: settings.demoMode,
                  onChanged: (value) {
                    setState(() => _demoMode = value);
                    notifier.setDemoMode(value); // instant autosave
                    showSnack(context,
                        value ? 'Mode démo activé' : 'Mode live activé');
                  },
                ),
                SizedBox(height: 14),
                _SwitchRow(
                  icon: Icons.notifications_active_outlined,
                  title: 'Son des nouvelles commandes',
                  subtitle: 'Sonnerie à chaque commande Uber Eats ou Deliveroo',
                  value: settings.soundOn,
                  onChanged: (value) {
                    setState(() => _soundOn = value);
                    notifier.setSoundOn(value);
                  },
                ),
                SizedBox(height: 14),
                _SwitchRow(
                  icon: Icons.bolt_outlined,
                  title: 'Acceptation automatique',
                  subtitle: 'Accepter chaque nouvelle commande sans toucher',
                  value: settings.autoAccept,
                  onChanged: notifier.setAutoAccept,
                ),
                SizedBox(height: 14),
                _SwitchRow(
                  icon: Icons.volume_up_outlined,
                  title: 'Escalade sonore',
                  subtitle:
                      'Répéter l\'alerte toutes les 30 s, de plus en plus '
                      'fort, jusqu\'à acceptation ou refus',
                  value: settings.soundEscalation,
                  onChanged: notifier.setSoundEscalation,
                ),
                SizedBox(height: 14),
                _SwitchRow(
                  icon: Icons.delivery_dining,
                  title: 'Alerte livreur en retard',
                  subtitle: 'Son si une commande prête attend son livreur '
                      'plus de 10 minutes',
                  value: settings.courierLateSound,
                  onChanged: notifier.setCourierLateSound,
                ),
                SizedBox(height: 18),
                Row(
                  children: <Widget>[
                    Icon(Icons.timer_outlined,
                        color: DirectoColors.secondary, size: 24),
                    SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        'Temps de préparation par défaut',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: DirectoColors.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () =>
                          notifier.setPrepMinutes(settings.prepMinutes - 5),
                      icon: Icon(Icons.remove_circle_outline),
                      color: DirectoColors.terracotta,
                      iconSize: 30,
                    ),
                    SizedBox(
                      width: 76,
                      child: Text(
                        '${settings.prepMinutes} min',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: DirectoColors.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () =>
                          notifier.setPrepMinutes(settings.prepMinutes + 5),
                      icon: Icon(Icons.add_circle_outline),
                      color: DirectoColors.terracotta,
                      iconSize: 30,
                    ),
                  ],
                ),
                if (settings.demoMode) ...<Widget>[
                  SizedBox(height: 18),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: <Widget>[
                      OutlinedButton.icon(
                        onPressed: () =>
                            ref.read(ordersProvider.notifier).addDemoOrder(),
                        icon: Icon(Icons.add, size: 18),
                        label: Text('Nouvelle commande démo'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          ref
                              .read(brandsProvider.notifier)
                              .simulateStoreOffline();
                          showSnack(
                            context,
                            'Démo : magasin hors ligne simulé — '
                            'voir la bannière en haut.',
                          );
                        },
                        icon: Icon(Icons.cloud_off_outlined, size: 18),
                        label: Text('Simuler magasin hors ligne'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            notifier.setRushMode(!settings.rushMode),
                        icon: Icon(Icons.whatshot_outlined, size: 18),
                        label: Text(
                          settings.rushMode
                              ? 'Rush vendredi : activé'
                              : 'Rush vendredi',
                        ),
                      ),
                    ],
                  ),
                ],
                Divider(height: 40, color: DirectoColors.border),
                _BrandTonesSection(),
                Divider(height: 40, color: DirectoColors.border),
                _StorefrontSection(),
                Divider(height: 40, color: DirectoColors.border),
                _BackgroundSection(),
                Divider(height: 40, color: DirectoColors.border),
                _SupplierSection(),
                Divider(height: 40, color: DirectoColors.border),
                _BientotSection(),
                Divider(height: 40, color: DirectoColors.border),
                Row(
                  children: <Widget>[
                    Icon(Icons.language,
                        color: DirectoColors.secondary, size: 24),
                    SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        'Langue',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: DirectoColors.ink,
                        ),
                      ),
                    ),
                    DropdownButton<String>(
                      value: settings.language,
                      underline: SizedBox.shrink(),
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: DirectoColors.ink,
                      ),
                      items: const <DropdownMenuItem<String>>[
                        DropdownMenuItem<String>(
                          value: 'fr',
                          child: Text('Français'),
                        ),
                        DropdownMenuItem<String>(
                          value: 'ar',
                          child: Text('العربية (navigation)'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) notifier.setLanguage(value);
                      },
                    ),
                  ],
                ),
                SizedBox(height: 26),
                SizedBox(
                  height: 62,
                  child: FilledButton.icon(
                    onPressed: _save,
                    icon: Icon(Icons.save_outlined, size: 24),
                    label: Text('Enregistrer les réglages'),
                    style: FilledButton.styleFrom(
                      backgroundColor: DirectoColors.charcoal,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 28),
                Center(
                  child: GestureDetector(
                    onTap: () { _versionTaps++; if (_versionTaps >= 5 && !_devUnlocked) {
                      setState(() => _devUnlocked = true);
                      showSnack(context, 'Configuration interne déverrouillée.'); } },
                    child: Text(
                    'Directo · Version 2.3.0'
                    '${settings.demoMode ? ' · Mode démo' : ''}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: DirectoColors.faint,
                    ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static TextStyle _fieldStyle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: DirectoColors.ink,
  );
}

class _SwitchRow extends StatelessWidget {
  _SwitchRow({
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
        SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: DirectoColors.ink,
                ),
              ),
              SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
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

/// Background listening status: foreground service, notification
/// permission, battery-optimization exemption (anti-RusHour).
class _BackgroundSection extends StatefulWidget {
  _BackgroundSection();

  @override
  State<_BackgroundSection> createState() => _BackgroundSectionState();
}

class _BackgroundSectionState extends State<_BackgroundSection> {
  bool? _notifications;
  bool? _batteryExempt;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final notifications = await BackgroundService.notificationsGranted();
    final battery = await BackgroundService.isIgnoringBatteryOptimizations();
    if (!mounted) return;
    setState(() {
      _notifications = notifications;
      _batteryExempt = battery;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(Icons.headset_mic_outlined,
                color: DirectoColors.secondary, size: 24),
            SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Écoute en arrière-plan',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: DirectoColors.ink,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Directo continue de recevoir les commandes '
                    'en arrière-plan et écran éteint, avec alerte sonore.',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                      color: DirectoColors.secondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 16),
        _StatusRow(
          label: 'Service d\'écoute',
          ok: true,
          okText: 'Actif',
          koText: 'Inactif',
          actionLabel: 'Redémarrer',
          onAction: () async {
            await BackgroundService.start();
            if (context.mounted) {
              showSnack(context, 'Service d\'écoute redémarré');
            }
          },
        ),
        _StatusRow(
          label: 'Notifications',
          ok: _notifications ?? false,
          okText: 'Autorisées',
          koText: 'Non autorisées',
          actionLabel: 'Autoriser',
          onAction: () async {
            await BackgroundService.requestNotificationPermission();
            await _refresh();
          },
        ),
        _StatusRow(
          label: 'Batterie',
          ok: _batteryExempt ?? false,
          okText: 'Exemptée de l\'optimisation',
          koText: 'Optimisation active (risque de retard)',
          actionLabel: 'Exempter',
          onAction: () async {
            await BackgroundService.requestIgnoreBatteryOptimizations();
            await _refresh();
          },
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _refresh,
            icon: Icon(Icons.refresh, size: 18),
            label: Text('Vérifier à nouveau'),
          ),
        ),
      ],
    );
  }
}

class _StatusRow extends StatelessWidget {
  _StatusRow({
    required this.label,
    required this.ok,
    required this.okText,
    required this.koText,
    required this.actionLabel,
    required this.onAction,
  });

  final String label;
  final bool ok;
  final String okText;
  final String koText;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: <Widget>[
          Icon(
            ok ? Icons.check_circle : Icons.warning_amber,
            size: 23,
            color: ok ? Color(0xFF1F9D55) : Color(0xFFB45309),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: DirectoColors.ink,
                  ),
                ),
                Text(
                  ok ? okText : koText,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: DirectoColors.secondary,
                  ),
                ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: onAction,
            style: OutlinedButton.styleFrom(
              foregroundColor: DirectoColors.ink,
              side: BorderSide(color: DirectoColors.border, width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
              textStyle: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}

/// Per-brand alert tone selection with preview.
class _BrandTonesSection extends ConsumerWidget {
  _BrandTonesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brands = ref.watch(brandsProvider);
    final notifier = ref.read(brandsProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(Icons.music_note_outlined,
                color: DirectoColors.secondary, size: 24),
            SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Son d\'alerte par marque',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: DirectoColors.ink,
                    ),
                  ),
                  Text(
                    'Reconnaître la marque à l\'oreille pendant le rush.',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: DirectoColors.secondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 12),
        for (final brand in brands)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    brand.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: DirectoColors.ink,
                    ),
                  ),
                ),
                for (var tone = 0; tone < 3; tone++) ...<Widget>[
                  ChoiceChip(
                    label: Text(AlertService.toneLabels[tone]),
                    selected: brand.tone == tone,
                    onSelected: (_) {
                      notifier.setTone(brand.id, tone);
                      ref.read(alertServiceProvider).playBurst(tone: tone);
                    },
                  ),
                  SizedBox(width: 8),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Direct-ordering storefront URL printed as QR on receipts.
class _StorefrontSection extends ConsumerStatefulWidget {
  _StorefrontSection();

  @override
  ConsumerState<_StorefrontSection> createState() => _StorefrontSectionState();
}

class _StorefrontSectionState extends ConsumerState<_StorefrontSection> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: ref.read(settingsProvider).storefrontUrl,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(Icons.qr_code_2_outlined,
                color: DirectoColors.secondary, size: 24),
            SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Commande directe (QR sur le ticket)',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: DirectoColors.ink,
                    ),
                  ),
                  Text(
                    'URL de votre site de commande directe. Imprimée '
                    'en QR code sur le ticket avec « -10% en direct ».',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                      color: DirectoColors.secondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 14),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                controller: _controller,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: 'URL du site de commande directe',
                  hintText: 'https://commander.monrestaurant.fr',
                  prefixIcon: Icon(Icons.link, color: DirectoColors.faint),
                ),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: DirectoColors.ink,
                ),
              ),
            ),
            SizedBox(width: 14),
            SizedBox(
              height: 56,
              child: OutlinedButton(
                onPressed: () {
                  ref
                      .read(settingsProvider.notifier)
                      .setStorefrontUrl(_controller.text);
                  showSnack(context, 'URL enregistrée');
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: DirectoColors.ink,
                  side:
                      BorderSide(color: DirectoColors.border, width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                child: Text('Enregistrer'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Backend-dependent features, marked "bientôt" (not wired yet).
class _BientotSection extends StatelessWidget {
  _BientotSection();

  static const List<(IconData, String, String)> _features = [
    (
      Icons.star_outline,
      'Alerte mauvais avis',
      'Être prévenu dès qu\'un avis négatif tombe sur une plateforme',
    ),
    (
      Icons.price_check_outlined,
      'Parité des prix',
      'Vérifier que vos prix sont cohérents entre plateformes',
    ),
    (
      Icons.timer_outlined,
      'Préparation automatique',
      'Temps de préparation ajusté selon l\'affluence en cuisine',
    ),
    (
      Icons.sync_outlined,
      'Rupture synchronisée en 1 tap',
      'Propager une rupture à toutes les plateformes d\'un geste',
    ),
    (
      Icons.support_agent_outlined,
      'Aide à distance',
      'Un technicien Directo peut voir votre tablette avec votre accord',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'BIENTÔT',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
            color: DirectoColors.faint,
          ),
        ),
        SizedBox(height: 8),
        for (final (icon, title, subtitle) in _features)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 9),
            child: Row(
              children: <Widget>[
                Icon(icon, color: DirectoColors.faint, size: 24),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: DirectoColors.secondary,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: DirectoColors.faint,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: DirectoColors.panel,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Bientôt',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: DirectoColors.faint,
                    ),
                  ),
                ),
                SizedBox(width: 8),
                Switch(value: false, onChanged: null),
              ],
            ),
          ),
      ],
    );
  }
}

/// Compte: tenant/restaurant, locations, brands (rename in demo).
/// Structure is multi-location ready even with one demo location.

/// Owner PIN management for Récap/analytics.
class _RecapPinCard extends ConsumerStatefulWidget {
  @override ConsumerState<_RecapPinCard> createState() => _RecapPinCardState();
}
class _RecapPinCardState extends ConsumerState<_RecapPinCard> {
  bool? _hasPin;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final has = await RecapPin.hasPin();
    if (mounted) setState(() => _hasPin = has);
  }
  Future<String?> _askPin(String title, String hint) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(context: context, builder: (_) =>
      AlertDialog(title: Text(title), content: TextField(
        controller: controller, obscureText: true,
        keyboardType: TextInputType.number, maxLength: 6,
        decoration: InputDecoration(hintText: hint, counterText: '')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: Text('Valider'))]));
    return result;
  }
  Future<void> _setOrChange() async {
    if (_hasPin == true) {
      final current = await _askPin('Code actuel', 'Code propriétaire actuel');
      if (current == null || !mounted) return;
      if (!await RecapPin.verify(current)) {
        if (mounted) showSnack(context, 'Code actuel incorrect.');
        return;
      }
    }
    final next = await _askPin(_hasPin == true ? 'Nouveau code' : 'Créer le code',
        '4 à 6 chiffres');
    if (next == null || !mounted) return;
    if (!RecapPin.isValidFormat(next)) {
      showSnack(context, 'Le code doit contenir 4 à 6 chiffres.'); return;
    }
    final confirm = await _askPin('Confirmer le code', 'Répétez le code');
    if (confirm != next) {
      if (mounted) showSnack(context, 'Les codes ne correspondent pas.');
      return;
    }
    await RecapPin.setPin(next);
    await _load();
    if (mounted) showSnack(context, 'Code propriétaire enregistré.');
  }
  Future<void> _remove() async {
    final current = await _askPin('Code actuel', 'Code propriétaire actuel');
    if (current == null || !mounted) return;
    if (!await RecapPin.verify(current)) {
      if (mounted) showSnack(context, 'Code actuel incorrect.');
      return;
    }
    await RecapPin.clear();
    await _load();
    if (mounted) showSnack(context,
      'Code supprimé. Le récap demandera d’en créer un à la prochaine ouverture en service réel.');
  }
  @override Widget build(BuildContext context) {
    final demo = ref.watch(settingsProvider.select((s) => s.demoMode));
    return Container(padding: EdgeInsets.all(20),
      decoration: BoxDecoration(color: DirectoColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DirectoColors.border)),
      child: Row(children: [
        Icon(Icons.lock_outline, size: 28, color: DirectoColors.terracotta),
        SizedBox(width: 16),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Code propriétaire du récap',
            style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: DirectoColors.ink)),
          SizedBox(height: 4),
          Text(_hasPin == null ? 'Chargement…'
            : _hasPin! ? 'Activé : le récap et les chiffres demandent le code, verrouillage en quittant l’onglet et après 2 minutes.'
            : 'Non défini : il sera demandé à la première ouverture du récap en service réel.',
            style: TextStyle(fontSize: 14, color: DirectoColors.secondary)),
          if (demo) Text('Mode démo : récap visible sans code.',
            style: TextStyle(fontSize: 13, color: DirectoColors.warnText, fontWeight: FontWeight.w600)),
        ])),
        SizedBox(width: 12),
        if (_hasPin == true) OutlinedButton(onPressed: _remove, child: Text('Supprimer')),
        SizedBox(width: 8),
        FilledButton(onPressed: _hasPin == null ? null : _setOrChange,
          child: Text(_hasPin == true ? 'Changer' : 'Définir')),
      ]));
  }
}

class _AccountSection extends ConsumerWidget {
  _AccountSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final brands = ref.watch(brandsProvider);
    final notifier = ref.read(brandsProvider.notifier);
    final locations = notifier.locations;
    final session = ref.watch(deviceSessionProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(Icons.account_circle_outlined,
                color: DirectoColors.secondary, size: 24),
            SizedBox(width: 14),
            Expanded(
              child: Text(
                'Établissement',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: DirectoColors.ink,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 10),
        _AccountRow(
          label: 'Restaurant',
          value: settings.restaurantName,
        ),
        _AccountRow(
          label: 'Mode',
          value: settings.demoMode ? 'Démo (données simulées)' : 'Production',
        ),
        if (!settings.demoMode && session.me != null)
          _AccountRow(
            label: 'Rôle',
            value: session.isStaff
                ? 'Équipe (établissement assigné)'
                : 'Propriétaire (tout le compte)',
          ),
        if (!settings.demoMode &&
            session.phase == DeviceSessionPhase.legacy)
          _AccountRow(
            label: 'Session',
            value: 'Serveur sans /me — compte manuel (interne)',
          ),
        if (session.canSwitchAccount) ...[
          SizedBox(height: 14),
          Text(
            'COMPTE',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
              color: DirectoColors.faint,
            ),
          ),
          SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: AccountSelector(
              candidates: session.candidates,
              selectedAccountId: session.selectedAccountId,
              switching: session.switching,
              onSelected: (accountId) async {
                final error = await ref
                    .read(deviceSessionProvider.notifier)
                    .switchAccount(accountId);
                if (error != null && context.mounted) {
                  showSnack(context, error);
                }
              },
            ),
          ),
        ],
        if (!settings.demoMode && session.locations.isNotEmpty) ...[
          SizedBox(height: 14),
          Text(
            session.locationLocked
                ? 'ÉTABLISSEMENT ASSIGNÉ'
                : 'ÉTABLISSEMENT DE CETTE TABLETTE',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
              color: DirectoColors.faint,
            ),
          ),
          for (final location in session.locations)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                location.id == session.selectedLocation?.id
                    ? Icons.check_circle
                    : Icons.location_on_outlined,
                color: location.id == session.selectedLocation?.id
                    ? DirectoColors.green
                    : DirectoColors.terracotta,
              ),
              title: Text(
                location.name,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: DirectoColors.ink,
                ),
              ),
              subtitle: session.locationLocked
                  ? Text(
                      'Assigné à ce compte — non modifiable',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: DirectoColors.secondary,
                      ),
                    )
                  : null,
              trailing: session.locationLocked
                  ? Icon(Icons.lock_outline,
                      size: 19, color: DirectoColors.faint)
                  : null,
              onTap: session.locationLocked
                  ? null
                  : () => ref
                      .read(deviceSessionProvider.notifier)
                      .selectLocation(location),
            ),
        ],
        if (session.error != null && !settings.demoMode)
          Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text(
              session.error!,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: DirectoColors.red,
              ),
            ),
          ),
        _AccountRow(
          label: 'Marques',
          value: '${brands.length} marque${brands.length > 1 ? 's' : ''} · '
              '${brands.fold<int>(0, (sum, b) => sum + b.stores.length)} magasins',
        ),
        SizedBox(height: 14),
        Text(
          'EMPLACEMENTS',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
            color: DirectoColors.faint,
          ),
        ),
        for (final location in locations)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.location_on_outlined,
                color: DirectoColors.terracotta),
            title: Text(
              location.name,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: DirectoColors.ink,
              ),
            ),
            subtitle: Text(
              '${brands.where((b) => b.locationId == location.id).length} '
              '${brands.where((b) => b.locationId == location.id).length > 1 ? 'marques' : 'marque'} sur cet emplacement',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: DirectoColors.secondary,
              ),
            ),
          ),
        SizedBox(height: 8),
        Text(
          'MARQUES',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
            color: DirectoColors.faint,
          ),
        ),
        for (final brand in brands)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              brand.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: DirectoColors.ink,
              ),
            ),
            subtitle: Text(
              '${brand.stores.map((s) => s.provider.label).join(' · ')}'
              '${brand.open ? '' : ' · en pause'}',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: DirectoColors.secondary,
              ),
            ),
            trailing: settings.demoMode
                ? IconButton(
                    tooltip: 'Renommer la marque (démo)',
                    icon: Icon(Icons.edit_outlined,
                        color: DirectoColors.secondary),
                    onPressed: () => _renameBrand(context, ref, brand),
                  )
                : null,
          ),
        if (!settings.demoMode)
          Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'En production, les marques viennent du serveur '
              'et se renomment depuis votre espace Directo.',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                height: 1.45,
                color: DirectoColors.secondary,
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _renameBrand(
    BuildContext context,
    WidgetRef ref,
    Brand brand,
  ) async {
    final controller = TextEditingController(text: brand.name);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Renommer la marque'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: 'Nom de la marque'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: Text('Enregistrer'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name != null && name.isNotEmpty) {
      ref.read(brandsProvider.notifier).rename(brand.id, name);
      if (context.mounted) showSnack(context, 'Marque renommée : $name');
    }
  }
}

class _AccountRow extends StatelessWidget {
  _AccountRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 190,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: DirectoColors.secondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: DirectoColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Supplier order cut-off reminder: banner 60 min before cut-off.
class _SupplierSection extends ConsumerStatefulWidget {
  _SupplierSection();

  @override
  ConsumerState<_SupplierSection> createState() => _SupplierSectionState();
}

class _SupplierSectionState extends ConsumerState<_SupplierSection> {
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    _nameController =
        TextEditingController(text: ref.read(settingsProvider).supplierName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _SwitchRow(
          icon: Icons.local_shipping_outlined,
          title: 'Rappel commande fournisseur',
          subtitle: 'Bannière 1 h avant l\'heure de clôture des commandes '
              '(ex. viande, légumes) pour ne jamais rater le créneau.',
          value: settings.supplierReminder,
          onChanged: notifier.setSupplierReminder,
        ),
        if (settings.supplierReminder) ...<Widget>[
          SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: 'Fournisseur',
                    hintText: 'Ex. Boucherie Martin',
                  ),
                  onSubmitted: (value) => notifier.setSupplier(name: value),
                ),
              ),
              SizedBox(width: 14),
              SizedBox(
                height: 56,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    notifier.setSupplier(name: _nameController.text);
                    final parts = settings.supplierCutoff.split(':');
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay(
                        hour: int.tryParse(parts.first) ?? 16,
                        minute:
                            parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
                      ),
                    );
                    if (picked != null) {
                      notifier.setSupplier(
                        cutoff: '${picked.hour.toString().padLeft(2, '0')}:'
                            '${picked.minute.toString().padLeft(2, '0')}',
                      );
                    }
                  },
                  icon: Icon(Icons.schedule_outlined),
                  label: Text('Clôture ${settings.supplierCutoff}'),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
