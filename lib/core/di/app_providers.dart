import 'package:directo/core/di/di_container.dart';
import 'package:directo/domain/models/brand.dart';
import 'package:directo/domain/models/menu.dart';
import 'package:directo/domain/models/order.dart';
import 'package:directo/domain/models/printer.dart';
import 'package:directo/domain/models/user.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Read-side providers the UI watches. They only talk to the repository
/// interfaces, so swapping a mock for the real backend in di_container.dart
/// updates every screen with no UI changes.

final currentUserProvider = StreamProvider<User?>(
  (ref) => ref.watch(authRepositoryProvider).watchUser(),
);

final ordersProvider = StreamProvider<List<Order>>(
  (ref) => ref.watch(orderRepositoryProvider).watchOrders(),
);

final brandsProvider = StreamProvider<List<Brand>>(
  (ref) => ref.watch(brandRepositoryProvider).watchBrands(),
);

final printersProvider = StreamProvider<List<Printer>>(
  (ref) => ref.watch(printerRepositoryProvider).watchPrinters(),
);

final menuProvider = StreamProvider.family<Menu?, String>(
  (ref, brandId) => ref.watch(menuRepositoryProvider).watchMenu(brandId),
);

/// Past orders from the repository's history query; re-fetched whenever the
/// live order list changes (accept, reject, ready, new order).
final historyProvider = FutureProvider<List<Order>>((ref) {
  ref.watch(ordersProvider);
  return ref.watch(orderRepositoryProvider).getHistory();
});
