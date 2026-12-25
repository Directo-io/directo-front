import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../domain/order.dart';
import '../format.dart';

const List<Color> _thumbPalette = <Color>[
  DirectoColors.terracotta,
  DirectoColors.green,
  Color(0xFFB45309), // amber-dark
  Color(0xFF6D28D9), // violet
  Color(0xFF0F766E), // teal-dark
  Color(0xFFBE185D), // pink-dark
];

class MenuScreen extends ConsumerStatefulWidget {
  const MenuScreen({super.key});

  @override
  ConsumerState<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends ConsumerState<MenuScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(menuProvider);
    final q = _query.trim().toLowerCase();
    final visible = q.isEmpty
        ? items
        : items
            .where(
              (item) =>
                  item.name.toLowerCase().contains(q) ||
                  item.category.toLowerCase().contains(q),
            )
            .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(26, 22, 26, 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Menu & disponibilité',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: DirectoColors.ink,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Touchez un produit pour le mettre en rupture '
                      'sur Uber Eats et Deliveroo',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: DirectoColors.secondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              SizedBox(
                width: 320,
                child: TextField(
                  onChanged: (value) => setState(() => _query = value),
                  decoration: const InputDecoration(
                    hintText: 'Rechercher un produit…',
                    prefixIcon: Icon(
                      Icons.search,
                      color: DirectoColors.faint,
                    ),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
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
        Expanded(
          child: visible.isEmpty
              ? const Center(
                  child: Text(
                    'Aucun produit ne correspond à la recherche.',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: DirectoColors.faint,
                    ),
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(26, 14, 26, 24),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    mainAxisExtent: 104,
                  ),
                  itemCount: visible.length,
                  itemBuilder: (context, i) {
                    final item = visible[i];
                    // Stable color per product, independent of filtering.
                    final paletteIndex = items.indexOf(item);
                    return _MenuCard(
                      item: item,
                      color: _thumbPalette[
                          (paletteIndex < 0 ? i : paletteIndex) %
                              _thumbPalette.length],
                      onToggle: () => _toggle(item),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _toggle(MenuItem item) {
    ref.read(menuProvider.notifier).toggle(item.id);
    final nowAvailable = !item.available;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            nowAvailable
                ? '${item.name} de nouveau disponible sur '
                    'Uber Eats et Deliveroo.'
                : '${item.name} en rupture sur Uber Eats et Deliveroo.',
          ),
        ),
      );
  }
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({
    required this.item,
    required this.color,
    required this.onToggle,
  });

  final MenuItem item;
  final Color color;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final initial =
        item.name.trim().isEmpty ? '?' : item.name.trim()[0].toUpperCase();
    return Opacity(
      opacity: item.available ? 1 : 0.55,
      child: Material(
        color: DirectoColors.card,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: DirectoColors.border),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: DirectoColors.shadow,
                  blurRadius: 10,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    initial,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                          color: DirectoColors.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${formatCents(item.priceCents)} · '
                        'Uber Eats + Deliveroo'
                        '${item.category.isEmpty ? '' : ' · ${item.category}'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: DirectoColors.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Switch(
                      value: item.available,
                      onChanged: (_) => onToggle(),
                    ),
                    Text(
                      item.available ? 'Disponible' : 'En rupture',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: item.available
                            ? DirectoColors.statusPreteText
                            : DirectoColors.red,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
