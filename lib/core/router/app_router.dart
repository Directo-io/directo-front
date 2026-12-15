import 'dart:async';

import 'package:directo/core/di/di_container.dart';
import 'package:directo/domain/repositories/auth_repository.dart';
import 'package:directo/ui/core/shell/app_shell.dart';
import 'package:directo/ui/features/login/login_view.dart';
import 'package:directo/ui/features/orders/orders_view.dart';
import 'package:directo/ui/features/brands/brands_view.dart';
import 'package:directo/ui/features/autoaccept/autoaccept_view.dart';
import 'package:directo/ui/features/menu/menu_manager_view.dart';
import 'package:directo/ui/features/menu_upload/menu_upload_view.dart';
import 'package:directo/ui/features/printers/printers_view.dart';
import 'package:directo/ui/features/history/history_view.dart';
import 'package:directo/ui/features/settings/settings_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// One router for the app's lifetime. It re-checks the redirect whenever the
/// signed-in user changes, so login → orders and logout → login just work.
final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  final refresh = _AuthRefresh(auth);
  ref.onDispose(refresh.dispose);
  return AppRouter.router(auth: auth, refreshListenable: refresh);
});

class AppRouter {
  static const login = '/login';
  static const orders = '/orders';
  static const brands = '/brands';
  static const autoAccept = '/auto-accept';
  static const menu = '/menu';
  static const menuUpload = '/menu-upload';
  static const printers = '/printers';
  static const history = '/history';
  static const settings = '/settings';

  static GoRouter router({required AuthRepository auth, Listenable? refreshListenable}) {
    return GoRouter(
      initialLocation: orders,
      refreshListenable: refreshListenable,
      routes: [
        GoRoute(path: login, builder: (context, state) => const LoginView()),
        ShellRoute(
          builder: (context, state, child) => AppShell(child: child),
          routes: [
            GoRoute(path: orders, builder: (context, state) => const OrdersView()),
            GoRoute(path: brands, builder: (context, state) => const BrandsView()),
            GoRoute(path: autoAccept, builder: (context, state) => const AutoAcceptView()),
            GoRoute(path: menu, builder: (context, state) => const MenuManagerView()),
            GoRoute(path: menuUpload, builder: (context, state) => const MenuUploadView()),
            GoRoute(path: printers, builder: (context, state) => const PrintersView()),
            GoRoute(path: history, builder: (context, state) => const HistoryView()),
            GoRoute(path: settings, builder: (context, state) => const SettingsView()),
          ],
        ),
      ],
      redirect: (context, state) {
        final loggingIn = state.matchedLocation == login;
        if (!auth.isAuthenticated && !loggingIn) return login;
        if (auth.isAuthenticated && loggingIn) return orders;
        return null;
      },
    );
  }
}

class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(AuthRepository auth) {
    _sub = auth.watchUser().listen((_) => notifyListeners());
  }

  late final StreamSubscription<Object?> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
