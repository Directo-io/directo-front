import 'package:directo/domain/models/menu.dart';

/// Menu backend integration point.
abstract class MenuRepository {
  // INTEGRATION POINT
  Stream<Menu?> watchMenu(String brandId);
  Future<Menu> getMenu(String brandId);
  Future<void> upsertItem(String brandId, MenuItem item);
  Future<void> setItemAvailability(String brandId, String itemId, bool available, ItemAvailabilityScope scope);
  Future<void> setOptionAvailability(String brandId, String itemId, String optionId, bool available, ItemAvailabilityScope scope);
  Future<ExtractedMenu> uploadMenuFile(dynamic file);
  Future<void> publishMenu(String brandId, ExtractedMenu extraction);
}
