import 'package:directo/core/di/app_providers.dart';
import 'package:directo/core/di/di_container.dart';
import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:directo/domain/models/brand.dart';
import 'package:directo/domain/models/menu.dart';
import 'package:directo/ui/core/widgets/empty_state.dart';
import 'package:directo/ui/core/widgets/order_status.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Width above which categories sit in a side column instead of a chip row.
const _sideBreakpoint = 840.0;

class MenuManagerView extends ConsumerStatefulWidget {
  const MenuManagerView({super.key});

  @override
  ConsumerState<MenuManagerView> createState() => _MenuManagerViewState();
}

class _MenuManagerViewState extends ConsumerState<MenuManagerView> {
  String? _brandId;
  String? _categoryId;
  bool _rupturesView = false;

  Future<void> _setAvailable(String brandId, MenuItem item, bool available) async {
    final s = AppStrings.of(context);
    try {
      await ref.read(menuRepositoryProvider).setItemAvailability(
            brandId,
            item.id,
            available,
            available ? ItemAvailabilityScope.available : ItemAvailabilityScope.todayOnly,
          );
    } catch (_) {
      if (mounted) showMessage(context, s.actionFailed, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final brands = ref.watch(brandsProvider).value ?? const <Brand>[];
    if (brands.isEmpty) return const LoadingState();

    final brandId = _brandId ?? brands.first.id;
    final menu = ref.watch(menuProvider(brandId)).value;

    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= _sideBreakpoint;
      return Column(
        children: [
          _header(s, brands, brandId, menu),
          Expanded(
            child: menu == null
                ? const LoadingState()
                : _rupturesView
                    ? _itemList(s, brandId, menu, ruptures: true)
                    : wide
                        ? Row(
                            children: [
                              SizedBox(width: 260, child: _categoryColumn(s, menu)),
                              const VerticalDivider(width: 1),
                              Expanded(child: _itemList(s, brandId, menu)),
                            ],
                          )
                        : Column(
                            children: [
                              _categoryChips(s, menu),
                              Expanded(child: _itemList(s, brandId, menu)),
                            ],
                          ),
          ),
        ],
      );
    });
  }

  Widget _header(AppStrings s, List<Brand> brands, String brandId, Menu? menu) {
    final updated = menu?.updatedAt;
    return Container(
      color: AppTokens.surfaceDark,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(s.navMenu, style: const TextStyle(fontSize: AppTokens.textH1, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
              const Spacer(),
              DropdownButton<String>(
                value: brandId,
                underline: const SizedBox.shrink(),
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                style: const TextStyle(fontSize: AppTokens.textBody, fontWeight: FontWeight.w700, color: AppTokens.onSurface),
                items: [for (final b in brands) DropdownMenuItem(value: b.id, child: Text(b.name))],
                onChanged: (v) => setState(() {
                  _brandId = v;
                  _categoryId = null;
                }),
              ),
            ],
          ),
          if (updated != null)
            Text(
              s.lastUpdated('${updated.hour.toString().padLeft(2, '0')}:${updated.minute.toString().padLeft(2, '0')}'),
              style: const TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaption),
            ),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: false, icon: const Icon(Icons.list_alt), label: Text(s.menuItems)),
              ButtonSegment(value: true, icon: const Icon(Icons.remove_shopping_cart_outlined), label: Text(s.ruptures)),
            ],
            selected: {_rupturesView},
            onSelectionChanged: (v) => setState(() => _rupturesView = v.first),
          ),
        ],
      ),
    );
  }

  Widget _categoryColumn(AppStrings s, Menu menu) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
          child: Text(s.categories, style: const TextStyle(fontSize: AppTokens.textH3, fontWeight: FontWeight.w800, color: AppTokens.onSurface)),
        ),
        _categoryTile(s.allCategories, null, menu.categories.fold(0, (n, c) => n + c.items.length)),
        for (final c in menu.categories) _categoryTile(c.name, c.id, c.items.length),
      ],
    );
  }

  Widget _categoryTile(String name, String? id, int count) {
    final selected = _categoryId == id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        selected: selected,
        selectedTileColor: AppTokens.brandOrange.withValues(alpha: 0.10),
        selectedColor: AppTokens.brandOrange,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTokens.radiusMd)),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
        trailing: Text('$count', style: const TextStyle(fontWeight: FontWeight.w700, color: AppTokens.onSurfaceMid)),
        onTap: () => setState(() => _categoryId = id),
      ),
    );
  }

  Widget _categoryChips(AppStrings s, Menu menu) {
    Widget chip(String label, String? id) {
      final selected = _categoryId == id;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          selected: selected,
          showCheckmark: false,
          label: Text(label),
          labelStyle: TextStyle(color: selected ? Colors.white : AppTokens.onSurfaceMid, fontWeight: FontWeight.w700),
          selectedColor: AppTokens.brandOrange,
          backgroundColor: AppTokens.surfaceBright,
          side: BorderSide.none,
          shape: const StadiumBorder(),
          onSelected: (_) => setState(() => _categoryId = id),
        ),
      );
    }

    return Container(
      color: AppTokens.surfaceDark,
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          chip(s.allCategories, null),
          for (final c in menu.categories) chip(c.name, c.id),
        ],
      ),
    );
  }

  Widget _itemList(AppStrings s, String brandId, Menu menu, {bool ruptures = false}) {
    final categories = ruptures || _categoryId == null ? menu.categories : menu.categories.where((c) => c.id == _categoryId).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (ruptures)
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Text(s.rupturesHint, style: const TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall)),
          ),
        for (final cat in categories) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
            child: Text(cat.name.toUpperCase(), style: const TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textCaption, fontWeight: FontWeight.w800, letterSpacing: 0.8)),
          ),
          for (final item in cat.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ruptures ? _ruptureRow(s, brandId, item) : _itemRow(s, item),
            ),
        ],
      ],
    );
  }

  Widget _itemRow(AppStrings s, MenuItem item) {
    final directoPrice = item.channelPrices.where((p) => p.channelId == 'ch_directo').firstOrNull;
    final price = directoPrice?.price ?? item.price;
    return Material(
      color: AppTokens.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        side: const BorderSide(color: AppTokens.onSurfaceDisabled),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(color: AppTokens.surfaceBright, borderRadius: BorderRadius.circular(AppTokens.radiusMd)),
          child: const Icon(Icons.image_outlined, color: AppTokens.onSurfaceLow),
        ),
        title: Row(
          children: [
            Flexible(child: Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTokens.onSurface))),
            if (!item.available) ...[
              const SizedBox(width: 8),
              Text(s.itemUnavailable, style: const TextStyle(color: AppTokens.brandRed, fontSize: AppTokens.textCaption, fontWeight: FontWeight.w800)),
            ],
          ],
        ),
        subtitle: item.description.isEmpty
            ? null
            : Text(item.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppTokens.onSurfaceMid)),
        trailing: Text('${price.toStringAsFixed(2)} €', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppTokens.textBody, color: AppTokens.onSurface)),
        // Item editing needs a form; upsertItem is ready in the repository
        onTap: () => showComingSoon(context),
      ),
    );
  }

  Widget _ruptureRow(AppStrings s, String brandId, MenuItem item) {
    return Material(
      color: AppTokens.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        side: BorderSide(color: item.available ? AppTokens.onSurfaceDisabled : AppTokens.brandRed.withValues(alpha: 0.5)),
      ),
      child: SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        title: Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTokens.onSurface)),
        subtitle: Text(
          item.available ? s.itemAvailable : '${s.itemUnavailable} · ${s.todayOnly}',
          style: TextStyle(color: item.available ? AppTokens.statusReady : AppTokens.brandRed, fontWeight: FontWeight.w600),
        ),
        value: item.available,
        activeThumbColor: Colors.white,
        activeTrackColor: AppTokens.statusReady,
        onChanged: (v) => _setAvailable(brandId, item, v),
      ),
    );
  }
}
