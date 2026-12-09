import 'package:directo/domain/models/order.dart';

/// Order backend integration point.
abstract class OrderRepository {
  // INTEGRATION POINT
  Stream<List<Order>> watchOrders({String? brandId, String? channelId, OrderStatus? status});
  Future<Order> getOrder(String orderId);
  Future<Order> acceptOrder(String orderId, {int? prepTimeMinutes});
  Future<Order> rejectOrder(String orderId, String reason);
  Future<Order> markReady(String orderId);
  Future<List<Order>> getHistory({
    String? brandId,
    String? channelId,
    OrderStatus? status,
    DateTime? from,
    DateTime? to,
    String? query,
  });
}
