import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:directo/domain/models/order.dart';
import 'package:flutter/material.dart';

/// Label, colour and icon for each order status, shared by every screen.
extension OrderStatusUi on OrderStatus {
  String label(AppStrings s) => switch (this) {
        OrderStatus.nouvelle => s.statusNew,
        OrderStatus.preparation => s.statusPreparing,
        OrderStatus.prete => s.statusReady,
        OrderStatus.terminee => s.statusDone,
        OrderStatus.rejetee => s.statusRejected,
      };

  Color get color => switch (this) {
        OrderStatus.nouvelle => AppTokens.statusNew,
        OrderStatus.preparation => AppTokens.statusPreparing,
        OrderStatus.prete => AppTokens.statusReady,
        OrderStatus.terminee => AppTokens.statusDone,
        OrderStatus.rejetee => AppTokens.statusRejected,
      };

  IconData get icon => switch (this) {
        OrderStatus.nouvelle => Icons.new_releases,
        OrderStatus.preparation => Icons.kitchen,
        OrderStatus.prete => Icons.check_circle,
        OrderStatus.terminee => Icons.done_all,
        OrderStatus.rejetee => Icons.cancel,
      };

  /// Orders the kitchen still has to act on.
  bool get isActive => this == OrderStatus.nouvelle || this == OrderStatus.preparation || this == OrderStatus.prete;
}

extension OrderDisplay on Order {
  /// Short number shown to staff, e.g. "#1004".
  String get shortNumber => '#${id.substring(id.length - 4)}';

  int get ageMinutes => DateTime.now().difference(createdAt).inMinutes;
}

/// Feedback for actions the backend doesn't support yet.
void showComingSoon(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(AppStrings.of(context).comingSoon)));
}

void showMessage(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? AppTokens.brandRed : null,
    ));
}
