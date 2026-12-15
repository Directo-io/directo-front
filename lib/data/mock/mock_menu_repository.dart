import 'dart:async';
import 'package:directo/data/mock/mock_data.dart';
import 'package:directo/domain/models/menu.dart';
import 'package:directo/domain/repositories/menu_repository.dart';

/// Mock menu repository. Simulated latency 200–600ms, all in-memory.
class MockMenuRepository extends MenuRepository {
  MockMenuRepository();

  final _menus = <String, Menu>{};
  final _controller = StreamController<Menu?>.broadcast();

  /// Emits the brand's current menu (including in-app edits), then every change.
  @override
  Stream<Menu?> watchMenu(String brandId) async* {
    yield _menus[brandId] ??= MockData.menuForBrand(brandId);
    await for (final menu in _controller.stream) {
      if (menu?.brandId == brandId) yield menu;
    }
  }

  @override
  Future<Menu> getMenu(String brandId) async {
    await _latency();
    final menu = MockData.menuForBrand(brandId);
    _menus[brandId] = menu;
    return menu;
  }

  @override
  Future<void> upsertItem(String brandId, MenuItem item) async {
    await _latency();
    final menu = _menus[brandId] ?? MockData.menuForBrand(brandId);
    final categories = menu.categories.map((c) {
      if (c.id != item.categoryId) return c;
      final existing = c.items.indexWhere((i) => i.id == item.id);
      final items = [...c.items];
      if (existing >= 0) {
        items[existing] = item;
      } else {
        items.add(item);
      }
      return c.copyWith(items: items);
    }).toList();
    final updated = menu.copyWith(categories: categories, updatedAt: DateTime.now());
    _menus[brandId] = updated;
    _controller.add(updated);
  }

  @override
  Future<void> setItemAvailability(
      String brandId, String itemId, bool available, ItemAvailabilityScope scope) async {
    await _latency();
    final menu = _menus[brandId] ?? MockData.menuForBrand(brandId);
    final categories = menu.categories.map((c) {
      final items = c.items.map((i) {
        if (i.id != itemId) return i;
        return i.copyWith(available: available, availabilityScope: scope);
      }).toList();
      return c.copyWith(items: items);
    }).toList();
    _menus[brandId] = menu.copyWith(categories: categories, updatedAt: DateTime.now());
    _controller.add(_menus[brandId]);
  }

  @override
  Future<void> setOptionAvailability(
    String brandId,
    String itemId,
    String optionId,
    bool available,
    ItemAvailabilityScope scope,
  ) async {
    await _latency();
    final menu = _menus[brandId] ?? MockData.menuForBrand(brandId);
    final categories = menu.categories.map((c) {
      final items = c.items.map((i) {
        if (i.id != itemId) return i;
        final groups = i.optionGroups.map((g) {
          final options = g.options.map((o) {
            if (o.id != optionId) return o;
            return o.copyWith(available: available, availabilityScope: scope);
          }).toList();
          return g.copyWith(options: options);
        }).toList();
        return i.copyWith(optionGroups: groups);
      }).toList();
      return c.copyWith(items: items);
    }).toList();
    _menus[brandId] = menu.copyWith(categories: categories, updatedAt: DateTime.now());
    _controller.add(_menus[brandId]);
  }

  @override
  Future<ExtractedMenu> uploadMenuFile(dynamic file) async {
    await Future.delayed(const Duration(milliseconds: 2500));
    return ExtractedMenu(
      id: 'ext_${DateTime.now().millisecondsSinceEpoch}',
      sourceFileName: file?.toString() ?? 'menu_scan.pdf',
      extractedAt: DateTime.now(),
      categories: const [
        ExtractedCategory(
          id: 'ext_cat_1',
          name: 'Entrées',
          confidence: 0.96,
          items: [
            ExtractedItem(
                id: 'ext_it_1', name: 'Bruschetta', description: 'Pain grillé, tomate, basilic', price: 6.50, confidence: 0.94),
            ExtractedItem(
                id: 'ext_it_2', name: 'Arancini', description: 'Boulettes de riz, mozzarella', price: 7.00, confidence: 0.71),
          ],
        ),
        ExtractedCategory(
          id: 'ext_cat_2',
          name: 'Pizzas',
          confidence: 0.91,
          items: [
            ExtractedItem(
                id: 'ext_it_3', name: 'Diavola', description: 'Tomate, mozzarella, salami piquant', price: 13.50, confidence: 0.88),
            ExtractedItem(
                id: 'ext_it_4', name: 'Calzone', description: 'Tomate, jambon, champignons', price: 12.00, confidence: 0.63),
            ExtractedItem(
                id: 'ext_it_5', name: 'Végétarienne', description: 'Légumes grillés, mozzarella', price: 12.50, confidence: 0.82),
          ],
        ),
      ],
    );
  }

  @override
  Future<void> publishMenu(String brandId, ExtractedMenu extraction) async {
    await _latency();
    final categories = extraction.categories.map((c) {
      final items = c.items
          .map((i) => MenuItem(
                id: '${brandId}_${i.id}',
                name: i.name,
                description: i.description,
                price: i.price,
                categoryId: c.id,
                allergens: const [],
                tags: const [],
              ))
          .toList();
      return MenuCategory(id: '${brandId}_${c.id}', name: c.name, position: extraction.categories.indexOf(c), items: items);
    }).toList();
    final menu = Menu(
      id: 'menu_${brandId}_${DateTime.now().millisecondsSinceEpoch}',
      brandId: brandId,
      brandName: MockData.brandById(brandId).name,
      categories: categories,
      updatedAt: DateTime.now(),
    );
    _menus[brandId] = menu;
    _controller.add(menu);
  }

  Future<void> _latency() => Future.delayed(const Duration(milliseconds: 400));
}
