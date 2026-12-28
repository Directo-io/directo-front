import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../domain/order.dart';
import '../format.dart';
import '../print_flow.dart';

enum _ProductTab { tous, actives, desactives }

/// Produits: tabs Tous / Activés / Désactivés with counts, brand
/// selector, search, category sections, Activer toggle per row.
class MenuScreen extends ConsumerStatefulWidget {
  const MenuScreen({super.key});

  @override
  ConsumerState<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends ConsumerState<MenuScreen> {
  _ProductTab _tab = _ProductTab.tous;
  String _query = '';
  String? _brandId;
  String _activeBrandId = '';

  @override
  Widget build(BuildContext context) {
    final menus = ref.watch(menuProvider);
    final brands = ref.watch(brandsProvider);
    // Catalog is per brand: selector really switches menu.
    final brandId =
        (_brandId != null && brands.any((brand) => brand.id == _brandId))
            ? _brandId!
            : (brands.isEmpty ? '' : brands.first.id);
    _activeBrandId = brandId;
    final items = menus[brandId] ?? const <MenuItem>[];
    final actives = items.where((i) => i.available).length;
    final q = _query.trim().toLowerCase();

    bool visible(MenuItem item) {
      final tabOk = switch (_tab) {
        _ProductTab.tous => true,
        _ProductTab.actives => item.available,
        _ProductTab.desactives => !item.available,
      };
      final queryOk = q.isEmpty ||
          item.name.toLowerCase().contains(q) ||
          item.category.toLowerCase().contains(q);
      return tabOk && queryOk;
    }

    final filtered = items.where(visible).toList();
    final categories = <String, List<MenuItem>>{};
    for (final item in filtered) {
      categories
          .putIfAbsent(
            item.category.isEmpty ? 'Autres' : item.category,
            () => <MenuItem>[],
          )
          .add(item);
    }

    final categoryEntries = categories.entries.toList()
      ..sort((a, b) {
        if (a.key == 'Options') return 1;
        if (b.key == 'Options') return -1;
        return 0;
      });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 18, 28, 6),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 14,
            runSpacing: 12,
            children: <Widget>[
              _Tab(
                label: 'Tous les produits',
                count: items.length,
                active: _tab == _ProductTab.tous,
                onTap: () => setState(() => _tab = _ProductTab.tous),
              ),
              _Tab(
                label: 'Activés',
                count: actives,
                active: _tab == _ProductTab.actives,
                onTap: () => setState(() => _tab = _ProductTab.actives),
              ),
              _Tab(
                label: 'Désactivés',
                count: items.length - actives,
                active: _tab == _ProductTab.desactives,
                onTap: () => setState(() => _tab = _ProductTab.desactives),
              ),
              SizedBox(
                width: 300,
                child: TextField(
                  onChanged: (value) => setState(() => _query = value),
                  decoration: const InputDecoration(
                    hintText: 'Rechercher un produit…',
                    prefixIcon: Icon(Icons.search, color: DirectoColors.faint),
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                  ),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: DirectoColors.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 10, 28, 14),
          child: Row(
            children: <Widget>[
              const Text(
                'Marque',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: DirectoColors.faint,
                ),
              ),
              const SizedBox(width: 12),
              DropdownButton<String>(
                value: brandId.isEmpty ? null : brandId,
                underline: const SizedBox.shrink(),
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: DirectoColors.ink,
                ),
                items: <DropdownMenuItem<String>>[
                  for (final brand in brands)
                    DropdownMenuItem<String>(
                      value: brand.id,
                      child: Text(brand.name),
                    ),
                ],
                onChanged: (value) => setState(() => _brandId = value),
              ),
              const Spacer(),
              OutlinedButton.icon(
                onPressed: () async {
                  final error = await ref
                      .read(menuProvider.notifier)
                      .refreshFromBackend();
                  if (!context.mounted) return;
                  showSnack(context,
                      error ?? 'Menu à jour sur Uber Eats et Deliveroo.');
                },
                icon: const Icon(Icons.sync, size: 19),
                label: const Text('Mettre à jour'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: DirectoColors.ink,
                  side:
                      const BorderSide(color: DirectoColors.border, width: 1.5),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: DirectoColors.border),
        Expanded(
          child: filtered.isEmpty
              ? const Center(
                  child: Text(
                    'Aucun produit ici.',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: DirectoColors.faint,
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.only(bottom: 24),
                  children: <Widget>[
                    for (final entry in categoryEntries) ...<Widget>[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(28, 22, 28, 6),
                        child: Row(
                          children: <Widget>[
                            Text(
                              entry.key,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: DirectoColors.ink,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '${entry.value.length} produit'
                              '${entry.value.length > 1 ? 's' : ''}',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: DirectoColors.faint,
                              ),
                            ),
                          ],
                        ),
                      ),
                      for (final item in entry.value)
                        _ProductRow(
                          item: item,
                          onToggle: () => _toggle(item),
                        ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Future<void> _toggle(MenuItem item) async {
    final error =
        await ref.read(menuProvider.notifier).toggle(_activeBrandId, item.id);
    if (!mounted) return;
    showSnack(
      context,
      error ??
          (item.available
              ? '${item.name} désactivé sur Uber Eats et Deliveroo.'
              : '${item.name} de nouveau activé.'),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.count,
    required this.active,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? DirectoColors.ink : Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? DirectoColors.ink : DirectoColors.border,
              width: 1.5,
            ),
          ),
          child: Text(
            '$label  $count',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: active ? Colors.white : DirectoColors.secondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({required this.item, required this.onToggle});

  final MenuItem item;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onToggle,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: DirectoColors.border)),
        ),
        child: Row(
          children: <Widget>[
            if (item.imageUrl != null && item.imageUrl!.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(
                  item.imageUrl!,
                  width: 56,
                  height: 56,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox(
                    width: 56,
                    height: 56,
                    child: Icon(Icons.restaurant_menu,
                        color: DirectoColors.faint),
                  ),
                ),
              ),
              const SizedBox(width: 16),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: item.available
                          ? DirectoColors.ink
                          : DirectoColors.faint,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _providerLine(item),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: DirectoColors.secondary,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              item.available ? 'Activé' : 'Désactivé',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: item.available
                    ? DirectoColors.statusPreteText
                    : DirectoColors.red,
              ),
            ),
            const SizedBox(width: 10),
            Switch(value: item.available, onChanged: (_) => onToggle()),
          ],
        ),
      ),
    );
  }
}


String _providerLine(MenuItem item) {
  if (item.providerPrices.isEmpty) {
    return '${formatCents(item.priceCents)} · Uber Eats + Deliveroo';
  }
  final prices = item.providerPrices.values.toSet();
  if (prices.length == 1) {
    final labels = item.providers.map((p) => p.label).join(' + ');
    return '${formatCents(item.priceCents)} · $labels';
  }
  return item.providerPrices.entries
      .map((e) => '${e.key.label} ${formatCents(e.value)}')
      .join(' · ');
}
