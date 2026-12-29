import 'package:flutter/services.dart';

import '../domain/order.dart';
import '../ui/format.dart';

/// Android foreground-service bridge ("directo/background").
///
/// The service keeps the process (and therefore Dart SSE sync /
/// demo arrivals) alive in background and with the screen off —
/// orders must arrive even when Directo is not on screen.
/// New orders while backgrounded fire a heads-up notification
/// with sound; in foreground the in-app alert is enough.
abstract final class BackgroundService {
  static const MethodChannel _channel = MethodChannel('directo/background');

  /// Updated by the app shell's lifecycle observer.
  static bool appInForeground = true;

  static Future<void> start() async {
    try {
      await _channel.invokeMethod<void>('start');
    } catch (_) {
      // Non-Android / channel missing: foreground-only mode.
    }
  }

  static Future<bool> requestNotificationPermission() async {
    try {
      return await _channel.invokeMethod<bool>(
            'requestNotificationPermission',
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> notificationsGranted() async {
    try {
      return await _channel.invokeMethod<bool>('notificationsGranted') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isIgnoringBatteryOptimizations() async {
    try {
      return await _channel.invokeMethod<bool>(
            'isIgnoringBatteryOptimizations',
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> requestIgnoreBatteryOptimizations() async {
    try {
      await _channel.invokeMethod<void>('requestIgnoreBatteryOptimizations');
    } catch (_) {
      // Settings screen unavailable; status row explains manually.
    }
  }

  /// Android share sheet (WhatsApp-ready recap text).
  static Future<bool> shareText(String text) async {
    try {
      return await _channel.invokeMethod<bool>(
            'shareText',
            <String, dynamic>{'text': text},
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Heads-up alert for a new order, only when backgrounded.
  static Future<void> notifyNewOrder(KitchenOrder order) async {
    if (appInForeground) return;
    final summary =
        order.items.map((i) => '${i.quantity}× ${i.name}').join(', ');
    try {
      await _channel.invokeMethod<void>('notifyNewOrder', <String, dynamic>{
        'title': 'Nouvelle commande ${order.displayNumber} · '
            '${order.provider.label}'
            '${order.brandLabel.isEmpty ? '' : ' · ${order.brandLabel}'}',
        'body':
            '${order.customerName} · $summary · ${formatCents(order.totalCents)}',
        'id': order.id.hashCode,
      });
    } catch (_) {
      // Notification is best-effort; order is already on the board.
    }
  }
}
