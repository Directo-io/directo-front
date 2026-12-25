import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;

import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../domain/order.dart';
import '../format.dart';
import '../print_flow.dart';
import '../screens/settings_screen.dart';

/// Minimal top bar (RusHour-level): logo, restaurant name, DÉMO
/// badge, PAUSE button (brand suspension modal), avatar menu
/// (Intégrations / Horaires / Imprimantes / Paramètres / langue /
/// déconnexion / version).
class TopBar extends ConsumerWidget {
  const TopBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final brands = ref.watch(brandsProvider);
    final anyPaused = brands.any((b) => !b.open) ||
        !settings.uberOpen ||
        !settings.deliverooOpen;

    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: const BoxDecoration(
        color: DirectoColors.bg,
        border: Border(bottom: BorderSide(color: DirectoColors.border)),
      ),
      child: Row(
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Image.asset(
              'assets/branding/directo-logo.png',
              width: 36,
              height: 36,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 12),
          // Capped width, not Flexible: a loose Flexible + Spacer
          // split the free space and the unused loose-flex space
          // piles up after the right cluster, leaving it short of
          // the right edge. One Spacer = cluster flush right.
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Text(
              settings.restaurantName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: DirectoColors.ink,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color:
                  anyPaused ? const Color(0xFFF59E0B) : const Color(0xFF22A06B),
            ),
          ),
          const Spacer(),
          if (settings.demoMode) ...<Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: DirectoColors.terracotta,
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text(
                'DÉMO',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 14),
          ],
          Material(
            color: anyPaused ? const Color(0xFFB45309) : DirectoColors.ink,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: () => showPauseModal(context),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                child: Text(
                  anyPaused ? 'EN PAUSE' : 'PAUSE',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          _AvatarMenu(restaurantName: settings.restaurantName),
        ],
      ),
    );
  }
}

class _AvatarMenu extends ConsumerWidget {
  const _AvatarMenu({required this.restaurantName});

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
      offset: const Offset(0, 52),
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
                  title: const Text('Se déconnecter ?'),
                  content: const Text(
                    'La tablette repassera en mode démo. '
                    'Vous pourrez vous reconnecter dans Paramètres.',
                  ),
                  actions: <Widget>[
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Annuler'),
                    ),
                    FilledButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        ref
                            .read(settingsProvider.notifier)
                            .save(demoMode: true, clearToken: true);
                      },
                      child: const Text('Se déconnecter'),
                    ),
                  ],
                ),
              );
            }
        }
      },
      itemBuilder: (context) => <PopupMenuEntry<String>>[
        const PopupMenuItem<String>(
          value: 'integrations',
          child: _MenuRow(icon: Icons.hub_outlined, label: 'Intégrations'),
        ),
        const PopupMenuItem<String>(
          value: 'horaires',
          child: _MenuRow(icon: Icons.schedule_outlined, label: 'Horaires'),
        ),
        const PopupMenuItem<String>(
          value: 'imprimantes',
          child: _MenuRow(icon: Icons.print_outlined, label: 'Imprimantes'),
        ),
        const PopupMenuItem<String>(
          value: 'parametres',
          child: _MenuRow(icon: Icons.settings_outlined, label: 'Paramètres'),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(
          value: 'langue',
          child: _MenuRow(icon: Icons.language, label: 'Français'),
        ),
        const PopupMenuItem<String>(
          value: 'logout',
          child: _MenuRow(
            icon: Icons.logout,
            label: 'Se déconnecter',
            color: DirectoColors.red,
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(
          enabled: false,
          child: Text(
            'Directo · Version 1.3.1',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: DirectoColors.faint,
            ),
          ),
        ),
      ],
      child: Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(
          color: DirectoColors.ink,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Text(
          initialsOf(restaurantName),
          style: const TextStyle(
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
  const _MenuRow({required this.icon, required this.label, this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? DirectoColors.ink;
    return Row(
      children: <Widget>[
        Icon(icon, size: 21, color: c),
        const SizedBox(width: 12),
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
    builder: (context) => const Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(24)),
      ),
      child: SizedBox(width: 580, child: _PauseModal()),
    ),
  );
}

class _PauseModal extends ConsumerStatefulWidget {
  const _PauseModal();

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
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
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
                icon: const Icon(Icons.close, color: DirectoColors.secondary),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            onChanged: (value) => setState(() => _query = value),
            decoration: const InputDecoration(
              hintText: 'Rechercher une marque…',
              prefixIcon: Icon(Icons.search, color: DirectoColors.faint),
              isDense: true,
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w600,
              color: DirectoColors.ink,
            ),
          ),
          const SizedBox(height: 16),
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
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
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
                    const Padding(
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
  const _BrandRow({required this.brand, required this.onToggle});

  final Brand brand;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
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
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  brand.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: DirectoColors.ink,
                  ),
                ),
                if (brand.stores.isNotEmpty)
                  Text(
                    brand.stores
                        .map((store) =>
                            '${store.provider.label}'
                            '${store.open ? '' : ' (pause)'}')
                        .join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: DirectoColors.faint,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Material(
            color:
                brand.open ? const Color(0xFF1F9D55) : const Color(0xFFF59E0B),
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              onTap: onToggle,
              borderRadius: BorderRadius.circular(999),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      brand.open ? Icons.check : Icons.pause,
                      size: 17,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      brand.open ? 'Ouvert' : 'En pause',
                      style: const TextStyle(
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
