import 'package:directo/domain/models/brand.dart';

/// Brand & availability backend integration point.
abstract class BrandRepository {
  // INTEGRATION POINT
  Stream<List<Brand>> watchBrands({String? locationId});
  Future<Brand> getBrand(String brandId);
  Future<void> setPause(String brandId, String? channelId, Duration duration, String until);
  Future<void> setAutoAccept(String brandId, String? channelId, bool enabled, {double? maxOrderValue});
  Future<void> setPrepTime(String brandId, String? channelId, int prepTimeMinutes);
}
