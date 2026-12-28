import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../domain/order.dart';
import '../format.dart';
import '../print_flow.dart';
import '../widgets/provider_badge.dart';

enum _Avail { tous, actives, desactives }

class MenuScreen extends ConsumerStatefulWidget {
  MenuScreen({super.key});
  @override ConsumerState<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends ConsumerState<MenuScreen> {
  _Avail _avail = _Avail.tous; String _query = ''; String? _brandId;
  String _category = 'Tout'; Provider? _provider;
  final Set<String> _selected = {}; final Set<String> _syncing = {};

  @override Widget build(BuildContext context) {
    final menus = ref.watch(menuProvider); final brands = ref.watch(brandsProvider);
    final brandId = (_brandId != null && brands.any((b) => b.id == _brandId))
        ? _brandId! : (brands.isEmpty ? '' : brands.first.id);
    final items = menus[brandId] ?? <MenuItem>[];
    final categories = <String>['Tout', ...{for (final i in items) i.category.isEmpty ? 'Autres' : i.category}];
    categories.sort((a, b) => a == 'Tout' ? -1 : b == 'Tout' ? 1 : a == 'Options' ? 1 : b == 'Options' ? -1 : a.compareTo(b));
    if (!categories.contains(_category)) _category = 'Tout';
    final q = _query.trim().toLowerCase();
    final filtered = items.where((i) {
      if (_avail == _Avail.actives && !i.available) return false;
      if (_avail == _Avail.desactives && i.available) return false;
      if (_category != 'Tout' && (i.category.isEmpty ? 'Autres' : i.category) != _category) return false;
      if (_provider != null && i.providerPrices.isNotEmpty && !i.providerPrices.containsKey(_provider)) return false;
      return q.isEmpty || i.name.toLowerCase().contains(q) || i.category.toLowerCase().contains(q);
    }).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: EdgeInsets.fromLTRB(24, 16, 24, 12), child: Row(children: [
        Text('Produits', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: DirectoColors.ink)),
        SizedBox(width: 16),
        DropdownButton<String>(value: brandId.isEmpty ? null : brandId, underline: SizedBox.shrink(),
          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: DirectoColors.ink),
          items: [for (final b in brands) DropdownMenuItem(value: b.id, child: Text(b.name))],
          onChanged: (v) => setState(() { _brandId = v; _selected.clear(); _category = 'Tout'; })),
        Spacer(),
        SizedBox(width: 260, child: TextField(onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(hintText: 'Rechercher un produit…',
            prefixIcon: Icon(Icons.search, size: 20, color: DirectoColors.faint), isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12)))),
        SizedBox(width: 8),
        OutlinedButton.icon(onPressed: () async {
            final err = await ref.read(menuProvider.notifier).refreshFromBackend();
            if (context.mounted) showSnack(context, err ?? 'Menu à jour sur Uber Eats et Deliveroo.'); },
          icon: Icon(Icons.sync, size: 19), label: Text('Mettre à jour')),
      ])),
      Padding(padding: EdgeInsets.fromLTRB(24, 0, 24, 12), child: Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (label, value) in [('Tous', _Avail.tous), ('Activés', _Avail.actives), ('Désactivés', _Avail.desactives)])
          ChoiceChip(label: Text('$label · ${value == _Avail.tous ? items.length : value == _Avail.actives ? items.where((i) => i.available).length : items.where((i) => !i.available).length}'),
            selected: _avail == value, onSelected: (_) => setState(() => _avail = value), showCheckmark: false),
        ChoiceChip(label: Text('Toutes plateformes'), selected: _provider == null,
          onSelected: (_) => setState(() => _provider = null), showCheckmark: false),
        for (final p in Provider.values)
          ChoiceChip(label: Text(p.label), selected: _provider == p,
            onSelected: (_) => setState(() => _provider = p), showCheckmark: false),
        if (_selected.isNotEmpty) ...[
          FilledButton.icon(onPressed: () => _bulk(brandId, true), icon: Icon(Icons.check, size: 18),
            label: Text('Activer (${_selected.length})')),
          FilledButton.icon(onPressed: () => _bulk(brandId, false), icon: Icon(Icons.block, size: 18),
            label: Text('Désactiver (${_selected.length})'),
            style: FilledButton.styleFrom(backgroundColor: DirectoColors.red)),
          TextButton(onPressed: () => setState(_selected.clear), child: Text('Tout désélectionner')),
        ],
      ])),
      Divider(height: 1, color: DirectoColors.border),
      Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(width: 208, color: DirectoColors.card,
          child: ListView(padding: EdgeInsets.all(12), children: [
            Padding(padding: EdgeInsets.fromLTRB(8, 4, 8, 10),
              child: Text('CATÉGORIES', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.7, color: DirectoColors.faint))),
            for (final c in categories)
              Padding(padding: EdgeInsets.only(bottom: 4), child: Material(
                color: _category == c ? DirectoColors.panel : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(onTap: () => setState(() => _category = c), borderRadius: BorderRadius.circular(10),
                  child: Container(height: 48, padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Row(children: [Expanded(child: Text(c, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14.5, fontWeight: _category == c ? FontWeight.w700 : FontWeight.w500,
                        color: _category == c ? DirectoColors.ink : DirectoColors.secondary))),
                      Text('${c == 'Tout' ? items.length : items.where((i) => (i.category.isEmpty ? 'Autres' : i.category) == c).length}',
                        style: TextStyle(fontSize: 13, color: DirectoColors.faint, fontFeatures: tabularFigures))]))))),
          ])),
        VerticalDivider(width: 1, color: DirectoColors.border),
        Expanded(child: filtered.isEmpty
          ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.restaurant_menu, size: 48, color: DirectoColors.faint), SizedBox(height: 14),
              Text('Aucun produit pour ces filtres.', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: DirectoColors.secondary))]))
          : LayoutBuilder(builder: (context, c) {
              final cols = c.maxWidth >= 1100 ? 3 : c.maxWidth >= 640 ? 2 : 1;
              return GridView.builder(padding: EdgeInsets.all(20),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols,
                  crossAxisSpacing: 14, mainAxisSpacing: 14, mainAxisExtent: 196),
                itemCount: filtered.length,
                itemBuilder: (_, i) => _ProductCard(item: filtered[i],
                  selected: _selected.contains(filtered[i].id), syncing: _syncing.contains(filtered[i].id),
                  onSelect: () => setState(() => _selected.contains(filtered[i].id)
                      ? _selected.remove(filtered[i].id) : _selected.add(filtered[i].id)),
                  onToggle: () => _toggleSheet(brandId, filtered[i])));
            })),
      ])),
    ]);
  }

  Future<void> _bulk(String brandId, bool available) async {
    final ids = _selected.toList(); setState(() => _syncing.addAll(ids));
    final err = await ref.read(menuProvider.notifier).bulkSetAvailable(brandId, ids, available);
    if (!mounted) return;
    setState(() { _syncing.removeAll(ids); if (err == null) _selected.clear(); });
    showSnack(context, err ?? '${ids.length} produit(s) ${available ? 'activé(s)' : 'désactivé(s)'} et synchronisé(s).');
  }

  Future<void> _toggleSheet(String brandId, MenuItem item) async {
    if (!item.available) { await _apply(brandId, item, 'all'); return; }
    final scope = await showModalBottomSheet<String>(context: context, showDragHandle: true,
      builder: (_) => Padding(padding: EdgeInsets.fromLTRB(28, 8, 28, 28),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Désactiver « ${item.name} »', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: DirectoColors.ink)),
          SizedBox(height: 6),
          Text('Uber Eats : jusqu\'à demain 05:00. Deliveroo : jusqu\'à la réouverture. '
               'Les durées 30 min / 1 h arrivent avec la prochaine mise à jour des plateformes.',
            style: TextStyle(fontSize: 14.5, color: DirectoColors.secondary, height: 1.4)),
          SizedBox(height: 18),
          for (final (label, value, icon) in [
            ('Uber Eats + Deliveroo — jusqu\'à demain', 'all', Icons.all_inclusive),
            ('Uber Eats uniquement', 'uber', Icons.delivery_dining),
            ('Deliveroo uniquement', 'deliveroo', Icons.delivery_dining),
          ]) Padding(padding: EdgeInsets.only(bottom: 10), child: SizedBox(height: 56,
            child: OutlinedButton.icon(onPressed: () => Navigator.pop(context, value),
              icon: Icon(icon), label: Align(alignment: Alignment.centerLeft, child: Text(label))))),
          TextButton(onPressed: () => Navigator.pop(context), child: Text('Annuler')),
        ])));
    if (scope != null && mounted) await _apply(brandId, item, scope);
  }

  Future<void> _apply(String brandId, MenuItem item, String scope) async {
    setState(() => _syncing.add(item.id));
    final err = await ref.read(menuProvider.notifier).toggle(brandId, item.id, scope: scope);
    if (!mounted) return;
    setState(() => _syncing.remove(item.id));
    showSnack(context, err ?? (item.available
        ? '${item.name} désactivé et synchronisé.'
        : '${item.name} de nouveau activé et synchronisé.'));
  }
}

class _ProductCard extends StatelessWidget {
  _ProductCard({required this.item, required this.selected, required this.syncing,
    required this.onSelect, required this.onToggle});
  final MenuItem item; final bool selected; final bool syncing;
  final VoidCallback onSelect; final VoidCallback onToggle;
  @override Widget build(BuildContext context) => Material(color: DirectoColors.card,
    borderRadius: BorderRadius.circular(16),
    child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(16),
        border: Border.all(color: selected ? DirectoColors.terracotta : DirectoColors.border, width: selected ? 1.8 : 1)),
      padding: EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(borderRadius: BorderRadius.circular(12),
            child: item.imageUrl?.isNotEmpty ?? false
              ? Image.network(item.imageUrl!, width: 72, height: 72, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _placeholder())
              : _placeholder()),
          SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.25,
                color: item.available ? DirectoColors.ink : DirectoColors.faint)),
            SizedBox(height: 4),
            Text(item.category.isEmpty ? 'Autres' : item.category,
              style: TextStyle(fontSize: 12.5, color: DirectoColors.faint)),
            SizedBox(height: 6),
            Text(formatCents(item.priceCents),
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: DirectoColors.ink, fontFeatures: tabularFigures)),
          ])),
          IconButton(tooltip: selected ? 'Désélectionner' : 'Sélectionner', onPressed: onSelect,
            icon: Icon(selected ? Icons.check_circle : Icons.circle_outlined,
              color: selected ? DirectoColors.terracotta : DirectoColors.faint)),
        ]),
        Spacer(),
        Row(children: [
          for (final p in Provider.values) ...[
            _SyncState(provider: p, item: item, syncing: syncing), SizedBox(width: 6)],
          Spacer(),
          if (syncing) SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
          else Text(item.available ? 'Activé' : 'Épuisé',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700,
              color: item.available ? DirectoColors.green : DirectoColors.red)),
          Switch(value: item.available, onChanged: syncing ? null : (_) => onToggle()),
        ]),
      ])));
  Widget _placeholder() => Container(width: 72, height: 72, color: DirectoColors.panel,
    child: Icon(Icons.restaurant_menu, color: DirectoColors.faint));
}

class _SyncState extends StatelessWidget {
  _SyncState({required this.provider, required this.item, required this.syncing});
  final Provider provider; final MenuItem item; final bool syncing;
  @override Widget build(BuildContext context) {
    final listed = item.providerPrices.isEmpty || item.providerPrices.containsKey(provider);
    final raw = (item.providerAvailability[provider] ?? '').toLowerCase();
    final unavailable = raw.contains('unavail') || raw.contains('suspend') || raw.contains('hidden') || raw == 'false';
    final (label, color) = !listed ? ('Non référencé', DirectoColors.faint)
        : syncing ? ('Sync…', DirectoColors.amber)
        : unavailable || !item.available ? ('Épuisé', DirectoColors.red)
        : ('En ligne', DirectoColors.green);
    return Tooltip(message: '${provider.label} : $label${item.providerPrices[provider] != null ? ' · ${formatCents(item.providerPrices[provider]!)}' : ''}',
      child: Container(padding: EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(color: DirectoColors.panel, borderRadius: BorderRadius.circular(8)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          ProviderBadge(provider: provider, size: 20, dimmed: !listed), SizedBox(width: 6),
          Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
          SizedBox(width: 5),
          Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: DirectoColors.secondary)),
        ])));
  }
}
