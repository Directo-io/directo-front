import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;

import '../../core/theme.dart';
import 'directo_logo.dart';
import '../../data/providers.dart';
import '../../domain/order.dart';
import '../format.dart';
import '../print_flow.dart';
import '../screens/settings_screen.dart';
import 'device_session_widgets.dart';

/// Minimal top bar (RusHour-level): logo, restaurant name, DÉMO
/// badge, PAUSE button (brand suspension modal), avatar menu
/// (Intégrations / Horaires / Imprimantes / Paramètres / langue /
/// déconnexion / version).
class TopBar extends ConsumerWidget {
  TopBar({super.key});
  @override Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final brands = ref.watch(brandsProvider);
    final orders = ref.watch(ordersProvider);
    final session = ref.watch(deviceSessionProvider);
    final printerStatus = ref.watch(printerStatusProvider);
    final anyPaused = brands.any((b) => !b.open) ||
        !settings.uberOpen || !settings.deliverooOpen;
    final locations = <String>{
      for (final b in brands)
        if ((b.locationName ?? '').isNotEmpty) b.locationName!
    }.toList();
    final location = settings.activeLocation.isNotEmpty
        ? settings.activeLocation
        : (locations.isNotEmpty ? locations.first : settings.restaurantName);
    final critical = !settings.demoMode && !orders.online;
    final (statusLabel, statusColor, statusIcon) = settings.demoMode
        ? ('Mode démo', DirectoColors.amber, Icons.science_outlined)
        : critical
            ? ('Hors ligne', DirectoColors.red, Icons.wifi_off)
            : orders.lastSync == null
                ? ('Connexion…', DirectoColors.amber, Icons.sync)
                : orders.transport != 'stream'
                    ? ('Reconnexion…', DirectoColors.amber, Icons.sync)
                    : anyPaused
                    ? ('Pause partielle', DirectoColors.amber,
                        Icons.pause_circle_outline)
                    : ('Ouvert · connecté', DirectoColors.green,
                        Icons.check_circle_outline);
    String providerState(Provider provider, bool open) {
      final stores = brands.expand((b) => b.stores)
          .where((s) => s.provider == provider).toList();
      if (!open) return 'En pause';
      if (stores.isEmpty) return 'Non connecté';
      if (stores.any((s) => !s.open)) return 'Pause partielle';
      return 'Connecté';
    }
    return Container(height: 68, padding: EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(color: DirectoColors.card,
        border: Border(bottom: BorderSide(color: DirectoColors.border))),
      child: Row(children: [
        DirectoLogo(height: 32),
        SizedBox(width: 20),
        LocationSelector(
          locations: session.locations,
          selected: session.selectedLocation,
          locked: session.locationLocked,
          fallbackLabel: location,
          onSelected: (loc) =>
              ref.read(deviceSessionProvider.notifier).selectLocation(loc),
        ),
        if (session.canSwitchAccount) ...[
          SizedBox(width: 10),
          AccountSelector(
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
        ],
        Spacer(),
        PrinterStatusPill(
          status: printerStatus.status,
          hasPrinter: settings.hasPrinter,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (context) =>
                  SettingsScreen(section: SettingsSection.imprimantes),
            ),
          ),
        ),
        if (settings.hasPrinter &&
            printerStatus.status != PrinterStatus.online)
          SizedBox(width: 12),
        PopupMenuButton<String>(
          tooltip: 'État du service',
          offset: Offset(0, 54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14)),
          itemBuilder: (_) => [
            PopupMenuItem(enabled: false, child: _StatusLine(
              icon: statusIcon, color: statusColor, label: 'Service',
              value: settings.demoMode
                  ? 'Mode démo — données simulées'
                  : critical ? 'Hors ligne'
                  : orders.lastSync == null ? 'Connexion en cours…'
                  : orders.transport == 'stream'
                      ? 'Temps réel · synchronisé à ${formatTime(orders.lastSync!)}'
                      : 'Synchronisation périodique · ${formatTime(orders.lastSync!)}')),
            PopupMenuItem(enabled: false, child: _StatusLine(
              icon: Icons.delivery_dining,
              color: settings.uberOpen
                  ? DirectoColors.green : DirectoColors.amber,
              label: 'Uber Eats',
              value: providerState(Provider.uberEats, settings.uberOpen))),
            PopupMenuItem(enabled: false, child: _StatusLine(
              icon: Icons.delivery_dining,
              color: settings.deliverooOpen
                  ? DirectoColors.green : DirectoColors.amber,
              label: 'Deliveroo',
              value: providerState(
                Provider.deliveroo, settings.deliverooOpen))),
            PopupMenuItem(enabled: false, child: _StatusLine(
              icon: Icons.print_outlined,
              color: !settings.hasPrinter
                  ? DirectoColors.faint
                  : printerStatus.status == PrinterStatus.online
                      ? DirectoColors.green
                      : printerStatus.status == PrinterStatus.offline
                          ? DirectoColors.red
                          : DirectoColors.amber,
              label: 'Imprimante',
              value: settings.hasPrinter
                  ? '${settings.printerLabel} · '
                      '${printerStatus.status.label}'
                  : 'Aucune imprimante')),
            PopupMenuItem(enabled: false, child: _StatusLine(
              icon: anyPaused
                  ? Icons.pause_circle_outline
                  : Icons.check_circle_outline,
              color: anyPaused
                  ? DirectoColors.amber : DirectoColors.green,
              label: 'Disponibilité',
              value: anyPaused ? 'Pause partielle' : 'Ouvert')),
          ],
          child: Container(height: 48,
            padding: EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: critical ? Color(0xFFFEE2E2) : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: critical
                  ? DirectoColors.red : DirectoColors.border)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 9, height: 9, decoration: BoxDecoration(
                shape: BoxShape.circle, color: statusColor)),
              SizedBox(width: 9),
              Text(statusLabel, style: TextStyle(fontSize: 14,
                fontWeight: FontWeight.w700,
                color: critical
                    ? DirectoColors.red : DirectoColors.secondary)),
              SizedBox(width: 4),
              Icon(Icons.expand_more, size: 19,
                color: DirectoColors.faint)]))),
        SizedBox(width: 12),
        SizedBox(height: 48, child: FilledButton.icon(
          onPressed: () => showPauseModal(context),
          icon: Icon(anyPaused ? Icons.play_arrow : Icons.pause, size: 20),
          label: Text(anyPaused ? 'EN PAUSE' : 'Pause',
            style: TextStyle(fontWeight: FontWeight.w700)),
          style: FilledButton.styleFrom(
            backgroundColor: anyPaused
                ? DirectoColors.amber : DirectoColors.charcoal,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12))))),
        SizedBox(width: 12),
        _AvatarMenu(restaurantName: settings.restaurantName),
      ]));
  }
}

class _StatusLine extends StatelessWidget {
  _StatusLine({required this.icon, required this.color,
    required this.label, required this.value});
  final IconData icon; final Color color;
  final String label; final String value;
  @override Widget build(BuildContext context) => SizedBox(width: 340,
    child: Row(children: [
      Icon(icon, size: 20, color: color), SizedBox(width: 12),
      SizedBox(width: 110, child: Text(label, style: TextStyle(
        fontWeight: FontWeight.w700, color: DirectoColors.ink))),
      Expanded(child: Text(value, style: TextStyle(
        color: DirectoColors.secondary))),
    ]));
}

class _AvatarMenu extends ConsumerWidget {
  _AvatarMenu({required this.restaurantName});

  final String restaurantName;

  void _open(BuildContext context, SettingsSection section) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => SettingsScreen(section: section),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return PopupMenuButton<String>(
      tooltip: 'Compte et réglages',
      offset: Offset(0, 52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: (value) {
        switch (value) {
          case 'integrations':
            _open(context, SettingsSection.integrations);
          case 'horaires':
            _open(context, SettingsSection.horaires);
          case 'imprimantes':
            _open(context, SettingsSection.imprimantes);
          case 'parametres':
            _open(context, SettingsSection.parametres);
          case 'langue':
            _open(context, SettingsSection.parametres);
          case 'logout':
            if (settings.demoMode) {
              showSnack(
                context,
                'Déconnexion désactivée en mode démo.',
              );
            } else {
              showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text('Se déconnecter ?'),
                  content: Text(
                    'Vous devrez vous reconnecter avec '
                    'l\'e-mail et le mot de passe du restaurant.',
                  ),
                  actions: <Widget>[
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text('Annuler'),
                    ),
                    FilledButton(
                      onPressed: () async {
                        Navigator.of(context).pop();
                        await ref.read(authServiceProvider).signOut();
                      },
                      child: Text('Se déconnecter'),
                    ),
                  ],
                ),
              );
            }
        }
      },
      itemBuilder: (context) => <PopupMenuEntry<String>>[
        PopupMenuItem<String>(
          value: 'integrations',
          child: _MenuRow(icon: Icons.hub_outlined, label: 'Intégrations'),
        ),
        PopupMenuItem<String>(
          value: 'horaires',
          child: _MenuRow(icon: Icons.schedule_outlined, label: 'Horaires'),
        ),
        PopupMenuItem<String>(
          value: 'imprimantes',
          child: _MenuRow(icon: Icons.print_outlined, label: 'Imprimantes'),
        ),
        PopupMenuItem<String>(
          value: 'parametres',
          child: _MenuRow(icon: Icons.settings_outlined, label: 'Réglages'),
        ),
        PopupMenuDivider(),
        PopupMenuItem<String>(
          value: 'langue',
          child: _MenuRow(icon: Icons.language, label: 'Français'),
        ),
        PopupMenuItem<String>(
          value: 'logout',
          child: _MenuRow(
            icon: Icons.logout,
            label: 'Se déconnecter',
            color: DirectoColors.red,
          ),
        ),
        PopupMenuDivider(),
        PopupMenuItem<String>(
          enabled: false,
          child: Text(
            'Directo · Version 2.3.0',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: DirectoColors.faint,
            ),
          ),
        ),
      ],
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: DirectoColors.charcoal,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Text(
          initialsOf(restaurantName),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  _MenuRow({required this.icon, required this.label, this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? DirectoColors.ink;
    return Row(
      children: <Widget>[
        Icon(icon, size: 21, color: c),
        SizedBox(width: 12),
        Text(
          label,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
            color: c,
          ),
        ),
      ],
    );
  }
}

/// PAUSE: centered modal to suspend brands (RusHour pattern,
/// bigger touch targets). Tap a pill to toggle Ouvert / En pause.
Future<void> showPauseModal(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: DirectoColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(24)),
      ),
      child: SizedBox(width: 580, child: _PauseModal()),
    ),
  );
}

class _PauseModal extends ConsumerStatefulWidget {
  _PauseModal();

  @override
  ConsumerState<_PauseModal> createState() => _PauseModalState();
}

class _PauseModalState extends ConsumerState<_PauseModal> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final brands = ref.watch(brandsProvider);
    final notifier = ref.read(brandsProvider.notifier);
    final q = _query.trim().toLowerCase();
    final visible = q.isEmpty
        ? brands
        : brands.where((b) => b.name.toLowerCase().contains(q)).toList();
    final allOpen = brands.every((b) => b.open);

    return Padding(
      padding: EdgeInsets.fromLTRB(28, 24, 28, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Marques',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: DirectoColors.ink,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Fermer',
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close, color: DirectoColors.secondary),
              ),
            ],
          ),
          SizedBox(height: 14),
          TextField(
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: 'Rechercher une marque…',
              prefixIcon: Icon(Icons.search, color: DirectoColors.faint),
              isDense: true,
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w600,
              color: DirectoColors.ink,
            ),
          ),
          SizedBox(height: 16),
          SizedBox(
            height: 56,
            child: OutlinedButton.icon(
              onPressed: () async {
                final error = await notifier.setAllOpen(!allOpen);
                if (error != null && context.mounted) {
                  showSnack(context, error);
                }
              },
              icon: Icon(
                allOpen
                    ? Icons.pause_circle_outline
                    : Icons.play_circle_outline,
                size: 22,
              ),
              label: Text(
                allOpen
                    ? 'Suspendre toutes les marques'
                    : 'Rouvrir toutes les marques',
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor:
                    allOpen ? DirectoColors.red : DirectoColors.green,
                side: BorderSide(
                  color: allOpen ? DirectoColors.red : DirectoColors.green,
                  width: 1.5,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          SizedBox(height: 8),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                children: <Widget>[
                  for (final brand in visible)
                    _BrandRow(
                      brand: brand,
                      onToggle: () async {
                        final error =
                            await notifier.setOpen(brand.id, !brand.open);
                        if (error != null && context.mounted) {
                          showSnack(context, error);
                        }
                      },
                    ),
                  if (visible.isEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Text(
                        'Aucune marque ne correspond à la recherche.',
                        style: TextStyle(
                          fontSize: 15,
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
      ),
    );
  }
}

class _BrandRow extends StatelessWidget {
  _BrandRow({required this.brand, required this.onToggle});

  final Brand brand;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: brand.open
                  ? DirectoColors.statusNouvelleBg
                  : DirectoColors.panel,
              borderRadius: BorderRadius.circular(13),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.storefront_outlined,
              size: 23,
              color:
                  brand.open ? DirectoColors.terracotta : DirectoColors.faint,
            ),
          ),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  brand.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: DirectoColors.ink,
                  ),
                ),
                if (brand.stores.isNotEmpty)
                  Text(
                    brand.stores
                        .map((store) => '${store.provider.label}'
                            '${store.open ? '' : ' (pause)'}')
                        .join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: DirectoColors.faint,
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(width: 12),
          Material(
            color:
                brand.open ? DirectoColors.green : DirectoColors.amber,
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              onTap: onToggle,
              borderRadius: BorderRadius.circular(999),
              child: Padding(
                padding:
                    EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      brand.open ? Icons.check : Icons.pause,
                      size: 17,
                      color: Colors.white,
                    ),
                    SizedBox(width: 6),
                    Text(
                      brand.open ? 'Ouvert' : 'En pause',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
