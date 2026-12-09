import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:directo/data/mock/mock_data.dart';
import 'package:directo/domain/models/brand.dart';
import 'package:directo/domain/models/menu.dart';
import 'package:flutter/material.dart';
import 'package:directo/data/mock/mock_menu_repository.dart';

class MenuManagerView extends StatefulWidget {
  const MenuManagerView({super.key});

  @override
  State<MenuManagerView> createState() => _MenuManagerViewState();
}

class _MenuManagerViewState extends State<MenuManagerView> {
  String _selectedBrandId = MockData.brands.first.id;
  bool _rupturesView = false;
  Menu? _menu;

  @override
  void initState() {
    super.initState();
    _loadMenu();
  }

  void _loadMenu() async {
    final repo = MockMenuRepository();
    final menu = await repo.getMenu(_selectedBrandId);
    if (!mounted) return;
    setState(() => _menu = menu);
    setState(() => _menu = menu);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final brand = MockData.brands.firstWhere((b) => b.id == _selectedBrandId);
    final menu = _menu ?? MockData.menuForBrand(_selectedBrandId);

    return Column(
      children: [
        Container(
          color: AppTokens.surfaceDark,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(s.navMenu, style: const TextStyle(fontSize: AppTokens.textH1, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
                  const Spacer(),
                  DropdownButton<String>(
                    value: _selectedBrandId,
                    items: MockData.brands.map((b) => DropdownMenuItem(value: b.id, child: Text(b.name))).toList(),
                    onChanged: (v) => setState(() {
                      _selectedBrandId = v!;
                      _menu = null;
                      _loadMenu();
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTokens.surfaceElevated,
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  border: Border.all(color: AppTokens.onSurfaceDisabled),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.access_time, size: 16, color: AppTokens.onSurfaceMid),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Dernière maj : ${menu.updatedAt.hour.toString().padLeft(2, '0')}:${menu.updatedAt.minute.toString().padLeft(2, '0')}',
                        style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaption),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  OutlinedButton(
                    onPressed: _rupturesView ? null : () => setState(() => _rupturesView = true),
                    child: const Text('Gérer les articles'),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton(
                    onPressed: _rupturesView ? () => setState(() => _rupturesView = false) : null,
                    child: Text(s.ruptures),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: _rupturesView ? _rupturesGrid(brand, s) : _categories(brand, menu, s),
        ),
      ],
    );
  }

  Widget _categories(Brand brand, Menu menu, AppStrings s) {
    return Row(
      children: [
        Container(
          width: 260,
          color: AppTokens.surfaceDark,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.categories, style: const TextStyle(fontSize: AppTokens.textH2, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
                    const SizedBox(height: 8),
                    Text('Glissez pour réorganiser', style: TextStyle(color: AppTokens.onSurfaceLow, fontSize: AppTokens.textCaption)),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: menu.categories.length,
                  itemBuilder: (context, i) {
                    final c = menu.categories[i];
                    return _categoryRow(brand, c, i, s);
                  },
                ),
              ),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(child: _itemsList(brand, menu, s)),
      ],
    );
  }

  Widget _categoryRow(Brand brand, MenuCategory cat, int index, AppStrings s) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTokens.surfaceElevated,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: AppTokens.onSurfaceDisabled),
      ),
      child: Row(
        children: [
          Expanded(child: Text(cat.name, style: const TextStyle(color: AppTokens.onSurfaceHigh, fontWeight: FontWeight.w700, fontSize: AppTokens.textBodySmall))),
          Text('${cat.items.length}', style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaption, fontWeight: FontWeight.w700)),
          const SizedBox(width: 10),
          const Icon(Icons.edit, size: 14, color: AppTokens.onSurfaceMid),
        ],
      ),
    );
  }

  Widget _itemsList(Brand brand, Menu menu, AppStrings s) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: menu.categories.length,
      itemBuilder: (context, ci) {
        final cat = menu.categories[ci];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
              child: Text(cat.name.toUpperCase(), style: TextStyle(color: AppTokens.onSurfaceLow, fontSize: AppTokens.textCaption, fontWeight: FontWeight.w800)),
            ),
            ...cat.items.map((it) => _itemRow(brand, cat, it, s)).toList(),
          ],
        );
      },
    );
  }

  Widget _itemRow(Brand brand, MenuCategory cat, MenuItem it, AppStrings s) {
    final channelPrices = {for (final p in it.channelPrices) p.channelId: p};
    final price = channelPrices['ch_directo']?.price ?? it.price;
    final visible = channelPrices['ch_directo']?.visible ?? true;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppTokens.surfaceElevated,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: AppTokens.onSurfaceDisabled),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: it.photoUrl == null ? AppTokens.surfaceBright : Colors.transparent,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                border: Border.all(color: AppTokens.onSurfaceDisabled),
              ),
              child: const Icon(Icons.image_outlined, size: 20, color: AppTokens.onSurfaceMid),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(it.name, style: const TextStyle(color: AppTokens.onSurfaceHigh, fontWeight: FontWeight.w700, fontSize: AppTokens.textBody)),
                      ),
                      if (!it.available)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: AppTokens.brandRed.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(6)),
                          child: Text(s.itemUnavailable, style: const TextStyle(color: AppTokens.brandRed, fontSize: AppTokens.textCaptionSmall, fontWeight: FontWeight.w800)),
                        ),
                    ],
                  ),
                  Text(it.description, style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaption)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${price.toStringAsFixed(2)} €', style: const TextStyle(color: AppTokens.onSurface, fontWeight: FontWeight.w800, fontSize: AppTokens.textBodySmall)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(visible ? Icons.visibility : Icons.visibility_off, size: 14, color: visible ? AppTokens.statusReady : AppTokens.statusRejected),
                    const SizedBox(width: 6),
                    Text(visible ? s.visible : s.hidden, style: TextStyle(color: visible ? AppTokens.statusReady : AppTokens.statusRejected, fontSize: AppTokens.textCaptionSmall, fontWeight: FontWeight.w700)),
                  ],
                ),
              ],
            ),
            const SizedBox(width: 10),
            OutlinedButton(
              onPressed: () {},
              style: OutlinedButton.styleFrom(minimumSize: Size.zero, padding: const EdgeInsets.symmetric(horizontal: 10), visualDensity: VisualDensity.compact),
              child: Text(s.edit, style: const TextStyle(fontSize: AppTokens.textCaptionSmall)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _rupturesGrid(Brand brand, AppStrings s) {
    final menu = MockData.menuForBrand(_selectedBrandId);
    return Column(
      children: [
        Container(
          color: AppTokens.surfaceDark,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.ruptures, style: const TextStyle(fontSize: AppTokens.textH1, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
              const SizedBox(height: 8),
              Text(s.rupturesHint, style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaption)),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: menu.categories.length,
            itemBuilder: (context, ci) {
              final cat = menu.categories[ci];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
                    child: Text(cat.name.toUpperCase(), style: TextStyle(color: AppTokens.onSurfaceLow, fontSize: AppTokens.textCaption, fontWeight: FontWeight.w800)),
                  ),
                  ...cat.items.map((it) => _ruptureItem(it, s)).toList(),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _ruptureItem(MenuItem it, AppStrings s) {
    final available = it.available;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTokens.surfaceElevated,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: available ? AppTokens.onSurfaceDisabled : AppTokens.brandRed.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Expanded(child: Text(it.name, style: const TextStyle(color: AppTokens.onSurfaceHigh, fontWeight: FontWeight.w700, fontSize: AppTokens.textBodySmall))),
          Row(
            children: [
              Switch(value: available, onChanged: (v) {}),
              const SizedBox(width: 8),
              Text(available ? s.itemUnavailable : 'Disponible', style: TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaptionSmall)),
            ],
          ),
        ],
      ),
    );
  }
}
