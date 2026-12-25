import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme.dart';
import '../../data/alert_service.dart';
import '../../data/background_service.dart';
import '../../data/printer_service.dart';
import '../../data/providers.dart';
import '../../domain/order.dart';
import '../print_flow.dart';
import '../widgets/provider_badge.dart';

/// Sections of the settings hub (avatar menu + bottom sub-tabs).
enum SettingsSection { integrations, horaires, imprimantes, parametres }

extension SettingsSectionX on SettingsSection {
  String get label => switch (this) {
        SettingsSection.integrations => 'Intégrations',
        SettingsSection.horaires => 'Horaires',
        SettingsSection.imprimantes => 'Imprimantes',
        SettingsSection.parametres => 'Paramètres',
      };

  IconData get icon => switch (this) {
        SettingsSection.integrations => Icons.hub_outlined,
        SettingsSection.horaires => Icons.schedule_outlined,
        SettingsSection.imprimantes => Icons.print_outlined,
        SettingsSection.parametres => Icons.settings_outlined,
      };
}

/// Settings hub: Intégrations / Horaires / Imprimantes / Paramètres
/// with a bottom sub-tab bar (RusHour pattern).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.section = SettingsSection.parametres});

  final SettingsSection section;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late SettingsSection _section = widget.section;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: DirectoColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          _section.label,
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            color: DirectoColors.ink,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: DirectoColors.border),
        ),
      ),
      body: switch (_section) {
        SettingsSection.integrations => const _IntegrationsSection(),
        SettingsSection.horaires => const _HorairesSection(),
        SettingsSection.imprimantes => const _ImprimantesSection(),
        SettingsSection.parametres => const _ParametresSection(),
      },
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: DirectoColors.border)),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: <Widget>[
              for (final section in SettingsSection.values)
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _section = section),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            section.icon,
                            size: 24,
                            color: section == _section
                                ? DirectoColors.terracotta
                                : DirectoColors.secondary,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            section.label,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: section == _section
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: section == _section
                                  ? DirectoColors.terracotta
                                  : DirectoColors.secondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// =====================================================================
// Intégrations
// =====================================================================

class _IntegrationsSection extends ConsumerStatefulWidget {
  const _IntegrationsSection();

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
      padding: const EdgeInsets.fromLTRB(28, 22, 28, 28),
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
                underline: const SizedBox.shrink(),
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
                underline: const SizedBox.shrink(),
                style: _dropdownStyle,
                items: <DropdownMenuItem<String?>>[
                  const DropdownMenuItem<String?>(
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
        const SizedBox(height: 26),
        const Text(
          'PLATEFORMES CONNECTÉES',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
            color: DirectoColors.faint,
          ),
        ),
        const SizedBox(height: 8),
        for (final provider in Provider.values)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: DirectoColors.border)),
            ),
            child: Row(
              children: <Widget>[
                ProviderBadge(
                  provider: provider,
                  dimmed: !settings.isOpen(provider),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        provider.label,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: DirectoColors.ink,
                        ),
                      ),
                      Text(
                        settings.demoMode
                            ? 'Connecté (démo) · commandes simulées'
                            : 'Connecté · DirectoBack',
                        style: const TextStyle(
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
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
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
                const SizedBox(width: 12),
                Switch(
                  value: settings.isOpen(provider),
                  onChanged: (open) => notifier.setProviderOpen(provider, open),
                ),
              ],
            ),
          ),
        const SizedBox(height: 26),
        const Text(
          'MAGASINS PAR MARQUE',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
            color: DirectoColors.faint,
          ),
        ),
        const SizedBox(height: 4),
        for (final brand in brands)
          if (_brandId == null || _brandId == brand.id) ...<Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 2),
              child: Row(
                children: <Widget>[
                  BrandChip(label: brand.shortName, brandId: brand.id),
                  const SizedBox(width: 10),
                  Text(
                    brand.open ? 'Marque ouverte' : 'Marque en pause',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: brand.open
                          ? DirectoColors.statusPreteText
                          : const Color(0xFFB45309),
                    ),
                  ),
                ],
              ),
            ),
            if (brand.stores.isEmpty)
              const Padding(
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
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: const BoxDecoration(
                  border:
                      Border(bottom: BorderSide(color: DirectoColors.border)),
                ),
                child: Row(
                  children: <Widget>[
                    ProviderBadge(
                        provider: store.provider, dimmed: !store.open),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        brand.shortName,
                        style: const TextStyle(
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
                            : const Color(0xFFB45309),
                      ),
                    ),
                    const SizedBox(width: 8),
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
        const SizedBox(height: 18),
        const Text(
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

  static const TextStyle _dropdownStyle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: DirectoColors.ink,
  );
}

class _LabeledDropdown extends StatelessWidget {
  const _LabeledDropdown({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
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
      from: decode(json['from'], const TimeOfDay(hour: 11, minute: 0)),
      to: decode(json['to'], const TimeOfDay(hour: 23, minute: 0)),
    );
  }
}

class _HorairesSection extends StatefulWidget {
  const _HorairesSection();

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
          from: const TimeOfDay(hour: 11, minute: 0),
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
      padding: const EdgeInsets.fromLTRB(28, 22, 28, 28),
      children: <Widget>[
        const Text(
          'Horaires d\'ouverture',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: DirectoColors.ink,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Touchez une heure pour la modifier. En dehors de ces '
          'horaires, les plateformes ne doivent plus envoyer de commandes.',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            height: 1.45,
            color: DirectoColors.secondary,
          ),
        ),
        const SizedBox(height: 18),
        for (var i = 0; i < 7; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: DirectoColors.border)),
            ),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 130,
                  child: Text(
                    _days[i],
                    style: const TextStyle(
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
                  const Padding(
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
                  const Text(
                    'Fermé',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: DirectoColors.red,
                    ),
                  ),
                const Spacer(),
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
  const _TimeButton({required this.label, required this.onTap});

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
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Text(
            label,
            style: const TextStyle(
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
  const _ImprimantesSection();

  @override
  ConsumerState<_ImprimantesSection> createState() =>
      _ImprimantesSectionState();
}

class _ImprimantesSectionState extends ConsumerState<_ImprimantesSection> {
  late final TextEditingController _ipController;
  late final TextEditingController _portController;
  bool _scanning = false;
  String _scanStatus = '';
  List<DiscoveredPrinter> _found = const [];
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
      _found = const [];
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
      if (!mounted) return;
      showSnack(context, 'Ticket de test envoyé à ${settings.printerLabel}');
    } on PrinterException catch (e) {
      if (!mounted) return;
      showSnack(context, e.message);
    } catch (_) {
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(28, 22, 28, 28),
      children: <Widget>[
        Row(
          children: <Widget>[
            const Icon(Icons.print_outlined,
                size: 30, color: DirectoColors.secondary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    settings.printerLabel,
                    style: const TextStyle(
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
                    style: const TextStyle(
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
                icon: const Icon(Icons.receipt_long_outlined, size: 19),
                label: const Text('Ticket de test'),
                style: _outlineStyle,
              ),
          ],
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 60,
          child: FilledButton.icon(
            onPressed: _scanning ? null : _scan,
            icon: _scanning
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.radar, size: 24),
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
              textStyle: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        if (_scanStatus.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          Text(
            _scanStatus,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: DirectoColors.secondary,
            ),
          ),
        ],
        for (final note in _scanNotes)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              note,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                height: 1.4,
                color: DirectoColors.faint,
              ),
            ),
          ),
        const SizedBox(height: 10),
        for (final printer in _found)
          Container(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: DirectoColors.border)),
            ),
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              leading: Icon(
                printer.kind == PrinterKind.bluetooth
                    ? Icons.bluetooth
                    : Icons.wifi,
                size: 28,
                color: DirectoColors.secondary,
              ),
              title: Text(
                printer.name,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: DirectoColors.ink,
                ),
              ),
              subtitle: Text(
                printer.subtitle,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: DirectoColors.secondary,
                ),
              ),
              trailing: _isSelected(printer, settings)
                  ? const Icon(Icons.check_circle,
                      color: Color(0xFF1F9D55), size: 28)
                  : const Icon(Icons.chevron_right, color: DirectoColors.faint),
              onTap: () => _select(printer),
            ),
          ),
        const SizedBox(height: 28),
        const Text(
          'ADRESSE MANUELLE (WI-FI)',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
            color: DirectoColors.faint,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              flex: 3,
              child: TextField(
                controller: _ipController,
                keyboardType: TextInputType.number,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Adresse IP de l\'imprimante',
                  hintText: '192.168.1.50',
                  prefixIcon:
                      Icon(Icons.print_outlined, color: DirectoColors.faint),
                ),
                style: _fieldStyle,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: TextField(
                controller: _portController,
                keyboardType: TextInputType.number,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Port',
                  hintText: '9100',
                ),
                style: _fieldStyle,
              ),
            ),
            const SizedBox(width: 14),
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
                child: const Text('Utiliser'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  static const TextStyle _fieldStyle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: DirectoColors.ink,
  );

  static final ButtonStyle _outlineStyle = OutlinedButton.styleFrom(
    foregroundColor: DirectoColors.ink,
    side: const BorderSide(color: DirectoColors.border, width: 1.5),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    textStyle: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
  );
}

// =====================================================================
// Paramètres
// =====================================================================

class _ParametresSection extends ConsumerStatefulWidget {
  const _ParametresSection();

  @override
  ConsumerState<_ParametresSection> createState() => _ParametresSectionState();
}

class _ParametresSectionState extends ConsumerState<_ParametresSection> {
  late final TextEditingController _nameController;
  late final TextEditingController _baseUrlController;
  late final TextEditingController _tokenController;
  late final TextEditingController _accountController;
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
    _accountController = TextEditingController(text: settings.accountId);
    _demoMode = settings.demoMode;
    _soundOn = settings.soundOn;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _baseUrlController.dispose();
    _tokenController.dispose();
    _accountController.dispose();
    super.dispose();
  }

  void _save() {
    final token = _tokenController.text.trim();
    ref.read(settingsProvider.notifier).save(
          baseUrl: _baseUrlController.text.trim(),
          token: token.isEmpty ? null : token,
          clearToken: token.isEmpty,
          accountId: _accountController.text.trim(),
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
      padding: const EdgeInsets.fromLTRB(28, 22, 28, 28),
      children: <Widget>[
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const _AccountSection(),
                const Divider(height: 40, color: DirectoColors.border),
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
                  style: _fieldStyle,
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
                    prefixIcon: Icon(Icons.link, color: DirectoColors.faint),
                  ),
                  style: _fieldStyle,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _tokenController,
                  obscureText: !_tokenVisible,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: 'Jeton d\'accès (Firebase)',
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
                  style: _fieldStyle,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _accountController,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(
                    labelText: 'Identifiant du compte Directo (accountId)',
                    hintText: 'Fourni par Directo — marques et magasins',
                    prefixIcon: Icon(Icons.badge_outlined,
                        color: DirectoColors.faint),
                  ),
                  style: _fieldStyle,
                ),
                const Divider(height: 40, color: DirectoColors.border),
                _SwitchRow(
                  icon: Icons.science_outlined,
                  title: 'Mode démo',
                  subtitle: 'Commandes simulées, sans connexion au serveur. '
                      'Désactivez pour passer en production.',
                  value: _demoMode,
                  onChanged: (value) => setState(() => _demoMode = value),
                ),
                const SizedBox(height: 14),
                _SwitchRow(
                  icon: Icons.notifications_active_outlined,
                  title: 'Son des nouvelles commandes',
                  subtitle: 'Sonnerie à chaque commande Uber Eats ou Deliveroo',
                  value: _soundOn,
                  onChanged: (value) => setState(() => _soundOn = value),
                ),
                const SizedBox(height: 14),
                _SwitchRow(
                  icon: Icons.bolt_outlined,
                  title: 'Acceptation automatique',
                  subtitle: 'Accepter chaque nouvelle commande sans toucher',
                  value: settings.autoAccept,
                  onChanged: notifier.setAutoAccept,
                ),
                const SizedBox(height: 14),
                _SwitchRow(
                  icon: Icons.volume_up_outlined,
                  title: 'Escalade sonore',
                  subtitle:
                      'Répéter l\'alerte toutes les 30 s, de plus en plus '
                      'fort, jusqu\'à acceptation ou refus',
                  value: settings.soundEscalation,
                  onChanged: notifier.setSoundEscalation,
                ),
                const SizedBox(height: 14),
                _SwitchRow(
                  icon: Icons.delivery_dining,
                  title: 'Alerte livreur en retard',
                  subtitle: 'Son si une commande prête attend son livreur '
                      'plus de 10 minutes',
                  value: settings.courierLateSound,
                  onChanged: notifier.setCourierLateSound,
                ),
                const SizedBox(height: 18),
                Row(
                  children: <Widget>[
                    const Icon(Icons.timer_outlined,
                        color: DirectoColors.secondary, size: 24),
                    const SizedBox(width: 14),
                    const Expanded(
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
                      icon: const Icon(Icons.remove_circle_outline),
                      color: DirectoColors.terracotta,
                      iconSize: 30,
                    ),
                    SizedBox(
                      width: 76,
                      child: Text(
                        '${settings.prepMinutes} min',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: DirectoColors.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () =>
                          notifier.setPrepMinutes(settings.prepMinutes + 5),
                      icon: const Icon(Icons.add_circle_outline),
                      color: DirectoColors.terracotta,
                      iconSize: 30,
                    ),
                  ],
                ),
                if (settings.demoMode) ...<Widget>[
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: <Widget>[
                      OutlinedButton.icon(
                        onPressed: () =>
                            ref.read(ordersProvider.notifier).addDemoOrder(),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Nouvelle commande démo'),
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
                        icon: const Icon(Icons.cloud_off_outlined, size: 18),
                        label: const Text('Simuler magasin hors ligne'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            notifier.setRushMode(!settings.rushMode),
                        icon: const Icon(Icons.whatshot_outlined, size: 18),
                        label: Text(
                          settings.rushMode
                              ? 'Rush vendredi : activé'
                              : 'Rush vendredi',
                        ),
                      ),
                    ],
                  ),
                ],
                const Divider(height: 40, color: DirectoColors.border),
                const _BrandTonesSection(),
                const Divider(height: 40, color: DirectoColors.border),
                const _StorefrontSection(),
                const Divider(height: 40, color: DirectoColors.border),
                const _BackgroundSection(),
                const Divider(height: 40, color: DirectoColors.border),
                const _SupplierSection(),
                const Divider(height: 40, color: DirectoColors.border),
                const _BientotSection(),
                const Divider(height: 40, color: DirectoColors.border),
                Row(
                  children: <Widget>[
                    const Icon(Icons.language,
                        color: DirectoColors.secondary, size: 24),
                    const SizedBox(width: 14),
                    const Expanded(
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
                      underline: const SizedBox.shrink(),
                      style: const TextStyle(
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
                const SizedBox(height: 26),
                SizedBox(
                  height: 62,
                  child: FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.save_outlined, size: 24),
                    label: const Text('Enregistrer les réglages'),
                    style: FilledButton.styleFrom(
                      backgroundColor: DirectoColors.terracotta,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                Center(
                  child: Text(
                    'Directo · Version 1.3.3'
                    '${settings.demoMode ? ' · Mode démo' : ''}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: DirectoColors.faint,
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

  static const TextStyle _fieldStyle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: DirectoColors.ink,
  );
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
  const _BackgroundSection();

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
        const Row(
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
        const SizedBox(height: 16),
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
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Vérifier à nouveau'),
          ),
        ),
      ],
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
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
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: <Widget>[
          Icon(
            ok ? Icons.check_circle : Icons.warning_amber,
            size: 23,
            color: ok ? const Color(0xFF1F9D55) : const Color(0xFFB45309),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: DirectoColors.ink,
                  ),
                ),
                Text(
                  ok ? okText : koText,
                  style: const TextStyle(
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
              side: const BorderSide(color: DirectoColors.border, width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
              textStyle: const TextStyle(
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
  const _BrandTonesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brands = ref.watch(brandsProvider);
    final notifier = ref.read(brandsProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Row(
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
        const SizedBox(height: 12),
        for (final brand in brands)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    brand.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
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
                  const SizedBox(width: 8),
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
  const _StorefrontSection();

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
        const Row(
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
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                controller: _controller,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'URL du site de commande directe',
                  hintText: 'https://commander.monrestaurant.fr',
                  prefixIcon: Icon(Icons.link, color: DirectoColors.faint),
                ),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: DirectoColors.ink,
                ),
              ),
            ),
            const SizedBox(width: 14),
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
                      const BorderSide(color: DirectoColors.border, width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                child: const Text('Enregistrer'),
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
  const _BientotSection();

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
        const Text(
          'BIENTÔT',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
            color: DirectoColors.faint,
          ),
        ),
        const SizedBox(height: 8),
        for (final (icon, title, subtitle) in _features)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(
              children: <Widget>[
                Icon(icon, color: DirectoColors.faint, size: 24),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: DirectoColors.secondary,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: const TextStyle(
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
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: DirectoColors.panel,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Bientôt',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: DirectoColors.faint,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Switch(value: false, onChanged: null),
              ],
            ),
          ),
      ],
    );
  }
}

/// Compte: tenant/restaurant, locations, brands (rename in demo).
/// Structure is multi-location ready even with one demo location.
class _AccountSection extends ConsumerWidget {
  const _AccountSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final brands = ref.watch(brandsProvider);
    final notifier = ref.read(brandsProvider.notifier);
    final locations = notifier.locations;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Row(
          children: <Widget>[
            Icon(Icons.account_circle_outlined,
                color: DirectoColors.secondary, size: 24),
            SizedBox(width: 14),
            Expanded(
              child: Text(
                'Compte',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: DirectoColors.ink,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _AccountRow(
          label: 'Restaurant / compte',
          value: settings.restaurantName,
        ),
        _AccountRow(
          label: 'Mode',
          value: settings.demoMode
              ? 'Démo (données simulées)'
              : 'Production · ${settings.baseUrl}',
        ),
        _AccountRow(
          label: 'Marques',
          value: '${brands.length} marque${brands.length > 1 ? 's' : ''} · '
              '${brands.fold<int>(0, (sum, b) => sum + b.stores.length)} magasins',
        ),
        const SizedBox(height: 14),
        const Text(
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
            leading: const Icon(Icons.location_on_outlined,
                color: DirectoColors.terracotta),
            title: Text(
              location.name,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: DirectoColors.ink,
              ),
            ),
            subtitle: Text(
              '${brands.where((b) => b.locationId == location.id).length} '
              'marque(s) sur cet emplacement',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: DirectoColors.secondary,
              ),
            ),
          ),
        const SizedBox(height: 8),
        const Text(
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
            leading: BrandChip(label: brand.shortName, brandId: brand.id),
            title: Text(
              brand.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: DirectoColors.ink,
              ),
            ),
            subtitle: Text(
              '${brand.stores.map((s) => s.provider.label).join(' · ')}'
              '${brand.open ? '' : ' · en pause'}',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: DirectoColors.secondary,
              ),
            ),
            trailing: settings.demoMode
                ? IconButton(
                    tooltip: 'Renommer la marque (démo)',
                    icon: const Icon(Icons.edit_outlined,
                        color: DirectoColors.secondary),
                    onPressed: () => _renameBrand(context, ref, brand),
                  )
                : null,
          ),
        if (!settings.demoMode)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'En production, les marques viennent du serveur '
              '(GET /brands) et se renomment côté DirectoBack.',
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
        title: const Text('Renommer la marque'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nom de la marque'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Enregistrer'),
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
  const _AccountRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 190,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: DirectoColors.secondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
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
  const _SupplierSection();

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
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Fournisseur',
                    hintText: 'Ex. Boucherie Martin',
                  ),
                  onSubmitted: (value) => notifier.setSupplier(name: value),
                ),
              ),
              const SizedBox(width: 14),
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
                  icon: const Icon(Icons.schedule_outlined),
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
