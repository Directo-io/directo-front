import 'dart:async';
import 'package:directo/data/mock/mock_data.dart';
import 'package:directo/domain/models/brand.dart';
import 'package:directo/domain/repositories/brand_repository.dart';

/// Mock brand repository. Simulated latency 200–600ms, all in-memory.
class MockBrandRepository extends BrandRepository {
  MockBrandRepository() {
    for (final b in MockData.brands) {
      _brands[b.id] = b;
    }
    _controller.add(MockData.brands);
  }

  final _brands = <String, Brand>{};
  final _controller = StreamController<List<Brand>>.broadcast();

  /// Emits the current brands, then every change (pause, auto-accept, prep time).
  @override
  Stream<List<Brand>> watchBrands({String? locationId}) async* {
    List<Brand> filter(Iterable<Brand> all) =>
        locationId == null ? all.toList() : all.where((b) => b.locationId == locationId).toList();

    yield filter(_brands.values);
    await for (final all in _controller.stream) {
      yield filter(all);
    }
  }

  @override
  Future<Brand> getBrand(String brandId) async {
    await _latency();
    final b = _brands[brandId];
    if (b == null) throw Exception('Marque introuvable');
    return b;
  }

  @override
  Future<void> setPause(String brandId, String? channelId, Duration duration, String until) async {
    await _latency();
    final b = _brands[brandId];
    if (b == null) throw Exception('Marque introuvable');
    final updatedChannels = b.channels.map((c) {
      if (channelId != null && c.id != channelId) return c;
      return c.copyWith(isPaused: true);
    }).toList();
    final updated = b.copyWith(
      isPaused: channelId == null,
      channels: updatedChannels,
    );
    _brands[brandId] = updated;
    _controller.add(_brands.values.toList());
    // Auto-resume after duration
    Future.delayed(duration).then((_) async {
      final cur = _brands[brandId];
      if (cur == null) return;
      final resumedChannels = cur.channels.map((c) => c.copyWith(isPaused: false)).toList();
      _brands[brandId] = cur.copyWith(isPaused: false, channels: resumedChannels);
      _controller.add(_brands.values.toList());
    });
  }

  @override
  Future<void> setAutoAccept(String brandId, String? channelId, bool enabled, {double? maxOrderValue}) async {
    await _latency();
    final b = _brands[brandId];
    if (b == null) throw Exception('Marque introuvable');
    final updatedChannels = b.channels.map((c) {
      if (channelId != null && c.id != channelId) return c;
      return c.copyWith(autoAcceptEnabled: enabled);
    }).toList();
    _brands[brandId] = b.copyWith(
      autoAcceptEnabled: channelId == null ? enabled : b.autoAcceptEnabled,
      channels: updatedChannels,
    );
    _controller.add(_brands.values.toList());
  }

  @override
  Future<void> setPrepTime(String brandId, String? channelId, int prepTimeMinutes) async {
    await _latency();
    final b = _brands[brandId];
    if (b == null) throw Exception('Marque introuvable');
    _brands[brandId] = b.copyWith(prepTimeOffsetMinutes: prepTimeMinutes);
    _controller.add(_brands.values.toList());
  }

  Future<void> _latency() => Future.delayed(const Duration(milliseconds: 400));
}
