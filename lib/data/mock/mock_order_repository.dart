import 'dart:async';
import 'package:directo/data/mock/mock_data.dart';
import 'package:directo/domain/models/order.dart';
import 'package:directo/domain/repositories/order_repository.dart';

/// Mock order repository. Simulated latency 200–600ms, all in-memory.
class MockOrderRepository extends OrderRepository {
  MockOrderRepository() {
    for (final o in MockData.mockOrders) {
      _orders[o.id] = o;
    }
    _controller.add(_orders.values.toList());
  }

  final _orders = <String, Order>{};
  final _controller = StreamController<List<Order>>.broadcast();

  /// Emits the current orders, then every change (accept, reject, ready, new order).
  @override
  Stream<List<Order>> watchOrders({String? brandId, String? channelId, OrderStatus? status}) async* {
    List<Order> filter(Iterable<Order> all) => all.where((o) {
          if (brandId != null && o.brandId != brandId) return false;
          if (channelId != null && o.channelId != channelId) return false;
          if (status != null && o.status != status) return false;
          return true;
        }).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    yield filter(_orders.values);
    await for (final all in _controller.stream) {
      yield filter(all);
    }
  }

  @override
  Future<Order> getOrder(String orderId) async {
    await _latency();
    final o = _orders[orderId];
    if (o == null) throw Exception('Commande introuvable');
    return o;
  }

  @override
  Future<Order> acceptOrder(String orderId, {int? prepTimeMinutes}) async {
    await _latency();
    final o = _orders[orderId];
    if (o == null) throw Exception('Commande introuvable');
    final updated = o.copyWith(status: OrderStatus.preparation, prepTimeMinutes: prepTimeMinutes ?? o.prepTimeMinutes);
    _orders[orderId] = updated;
    _controller.add(_orders.values.toList());
    return updated;
  }

  @override
  Future<Order> rejectOrder(String orderId, String reason) async {
    await _latency();
    final o = _orders[orderId];
    if (o == null) throw Exception('Commande introuvable');
    final updated = o.copyWith(status: OrderStatus.rejetee, rejectedReason: reason);
    _orders[orderId] = updated;
    _controller.add(_orders.values.toList());
    return updated;
  }

  @override
  Future<Order> markReady(String orderId) async {
    await _latency();
    final o = _orders[orderId];
    if (o == null) throw Exception('Commande introuvable');
    final updated = o.copyWith(status: OrderStatus.prete);
    _orders[orderId] = updated;
    _controller.add(_orders.values.toList());
    return updated;
  }

  @override
  Future<List<Order>> getHistory({
    String? brandId,
    String? channelId,
    OrderStatus? status,
    DateTime? from,
    DateTime? to,
    String? query,
  }) async {
    await _latency();
    var result = _orders.values.where((o) {
      if (brandId != null && o.brandId != brandId) return false;
      if (channelId != null && o.channelId != channelId) return false;
      if (status != null && o.status != status) return false;
      if (from != null && o.createdAt.isBefore(from)) return false;
      if (to != null && o.createdAt.isAfter(to)) return false;
      if (query != null &&
          !o.customerName.toLowerCase().contains(query.toLowerCase()) &&
          !o.id.toLowerCase().contains(query.toLowerCase())) return false;
      return true;
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  /// Dev-only helper: inject a new order into the queue.
  void injectOrder(Order order) {
    _orders[order.id] = order;
    _controller.add(_orders.values.toList());
  }

  /// Dev-only: a fresh "nouvelle" order copied from one of the mock orders,
  /// as if it had just arrived. Used to demo the new-order alert.
  void simulateNewOrder() {
    final template = MockData.mockOrders[_simulated % MockData.mockOrders.length];
    _simulated++;
    injectOrder(Order(
      id: 'ord_${2000 + _simulated}',
      restaurantId: template.restaurantId,
      brandId: template.brandId,
      brandName: template.brandName,
      channelId: template.channelId,
      channelName: template.channelName,
      source: template.source,
      status: OrderStatus.nouvelle,
      type: template.type,
      items: template.items,
      total: template.total,
      totalCents: template.totalCents,
      customerName: template.customerName,
      createdAt: DateTime.now(),
      prepTimeMinutes: template.prepTimeMinutes,
      notes: template.notes,
      courier: template.courier,
      address: template.address,
      paid: template.paid,
    ));
  }

  int _simulated = 0;

  Future<void> _latency() => Future.delayed(const Duration(milliseconds: 400));
}
