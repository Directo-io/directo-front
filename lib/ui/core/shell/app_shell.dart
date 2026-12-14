import 'package:directo/core/di/app_providers.dart';
import 'package:directo/core/di/di_container.dart';
import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/router/app_router.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:directo/data/mock/mock_order_repository.dart';
import 'package:directo/domain/models/order.dart';
import 'package:directo/ui/core/widgets/new_order_alert.dart';
import 'package:directo/ui/core/widgets/order_status.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Width above which navigation moves from the bottom bar to a side rail.
const _railBreakpoint = 840.0;

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  static const _routes = [AppRouter.orders, AppRouter.menu, AppRouter.history];
  static const _icons = [
    Icons.receipt_long_outlined,
    Icons.restaurant_menu,
    Icons.history,
  ];
  static const _selectedIcons = [
    Icons.receipt_long,
    Icons.restaurant_menu,
    Icons.history,
  ];

  /// Ids of "nouvelle" orders already seen; null until the first load,
  /// so orders present at startup don't ring.
  Set<String>? _seenNewOrders;
  bool _alertVisible = false;

  void _onOrders(List<Order> orders) {
    final newIds = orders
        .where((o) => o.status == OrderStatus.nouvelle)
        .map((o) => o.id)
        .toSet();
    final seen = _seenNewOrders;
    if (seen != null && newIds.difference(seen).isNotEmpty) {
      setState(() => _alertVisible = true);
    }
    _seenNewOrders = {...?seen, ...newIds};
  }

  Future<void> _pauseAll(AppStrings s, Duration duration, String until) async {
    final repo = ref.read(brandRepositoryProvider);
    final brands = ref.read(brandsProvider).value ?? const [];
    try {
      await Future.wait(
        brands.map((b) => repo.setPause(b.id, null, duration, until)),
      );
      if (mounted) showMessage(context, s.allBrandsPaused);
    } catch (_) {
      if (mounted) showMessage(context, s.actionFailed, error: true);
    }
  }

  Future<void> _setAutoAcceptAll(AppStrings s, bool enabled) async {
    final repo = ref.read(brandRepositoryProvider);
    final brands = ref.read(brandsProvider).value ?? const [];
    try {
      await Future.wait(
        brands.map((b) => repo.setAutoAccept(b.id, null, enabled)),
      );
      if (mounted)
        showMessage(context, enabled ? s.autoAcceptOn : s.autoAcceptOff);
    } catch (_) {
      if (mounted) showMessage(context, s.actionFailed, error: true);
    }
  }

  Future<void> _showPauseDialog(AppStrings s) async {
    final now = DateTime.now();
    final endOfService = DateTime(
      now.year,
      now.month,
      now.day,
      23,
      59,
    ).difference(now);
    await _showActionDialog(
      title: s.navPause,
      color: AppTokens.brandRed,
      icon: Icons.pause_circle,
      actions: [
        (
          'Pause 15 min',
          Icons.timer_outlined,
          () => _pauseAll(s, const Duration(minutes: 15), '15 min'),
        ),
        (
          'Pause 30 min',
          Icons.timer_outlined,
          () => _pauseAll(s, const Duration(minutes: 30), '30 min'),
        ),
        (
          'Pause 60 min',
          Icons.timer_outlined,
          () => _pauseAll(s, const Duration(minutes: 60), '60 min'),
        ),
        (
          s.untilEndService,
          Icons.nightlight_outlined,
          () => _pauseAll(s, endOfService, s.untilEndService),
        ),
        // The repository has no "resume" yet: pauses end on their own
        (
          s.resume,
          Icons.play_circle_outline,
          () async => showComingSoon(context),
        ),
      ],
    );
  }

  Future<void> _showAutoAcceptDialog(AppStrings s) async {
    await _showActionDialog(
      title: s.navAutoAccept,
      color: AppTokens.brandBlue,
      icon: Icons.auto_awesome,
      actions: [
        ('Tout activer', Icons.auto_awesome, () => _setAutoAcceptAll(s, true)),
        ('Tout désactiver', Icons.block, () => _setAutoAcceptAll(s, false)),
        (
          'Par marque ou par canal…',
          Icons.tune,
          () async => context.go(AppRouter.autoAccept),
        ),
      ],
    );
  }

  Future<void> _showActionDialog({
    required String title,
    required Color color,
    required IconData icon,
    required List<(String, IconData, Future<void> Function())> actions,
  }) async {
    final chosen = await showDialog<Future<void> Function()>(
      context: context,
      builder: (context) => SimpleDialog(
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
        title: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 12),
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: AppTokens.onSurface,
              ),
            ),
          ],
        ),
        children: [
          for (final (label, actionIcon, action) in actions)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, action),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              child: Row(
                children: [
                  Icon(actionIcon, size: 22, color: AppTokens.onSurfaceMid),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: AppTokens.textBody,
                        color: AppTokens.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    await chosen?.call();
  }

  Widget _moreMenu(AppStrings s) {
    final orderRepo = ref.read(orderRepositoryProvider);
    return PopupMenuButton<VoidCallback>(
      icon: const Icon(Icons.more_vert, color: AppTokens.onSurface),
      tooltip: s.navSettings,
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        _menuEntry(
          s.navBrands,
          Icons.storefront_outlined,
          () => context.go(AppRouter.brands),
        ),
        _menuEntry(
          s.navAutoAccept,
          Icons.auto_awesome_outlined,
          () => context.go(AppRouter.autoAccept),
        ),
        _menuEntry(
          s.navPrinters,
          Icons.print_outlined,
          () => context.go(AppRouter.printers),
        ),
        _menuEntry(
          s.navIntegration,
          Icons.extension_outlined,
          () => context.go(AppRouter.menuUpload),
        ),
        _menuEntry(
          s.navSettings,
          Icons.settings_outlined,
          () => context.go(AppRouter.settings),
        ),
        // Demo helper while the app runs on mock data
        if (orderRepo is MockOrderRepository) ...[
          const PopupMenuDivider(),
          _menuEntry(
            s.simNewOrder,
            Icons.science_outlined,
            orderRepo.simulateNewOrder,
          ),
        ],
      ],
    );
  }

  PopupMenuItem<VoidCallback> _menuEntry(
    String label,
    IconData icon,
    VoidCallback action,
  ) {
    return PopupMenuItem(
      value: action,
      child: Row(
        children: [
          Icon(icon, size: 22, color: AppTokens.onSurfaceMid),
          const SizedBox(width: 12),
          Text(label),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    ref.listen(ordersProvider, (_, next) {
      final orders = next.value;
      if (orders != null) _onOrders(orders);
    });
    // Orders already loaded before the shell appeared count as seen
    final loaded = ref.read(ordersProvider).value;
    if (_seenNewOrders == null && loaded != null) {
      _seenNewOrders = loaded
          .where((o) => o.status == OrderStatus.nouvelle)
          .map((o) => o.id)
          .toSet();
    }

    final currentPath = GoRouterState.of(context).matchedLocation;
    final index = _routes.indexOf(currentPath);
    final labels = [s.navOrders, s.navMenu, s.navHistory];
    final wide = MediaQuery.sizeOf(context).width >= _railBreakpoint;
    final brands = ref.watch(brandsProvider).value ?? const [];
    final allPaused = brands.isNotEmpty && brands.every((b) => b.isPaused);

    final content = Stack(
      children: [
        widget.child,
        if (_alertVisible)
          Positioned(
            left: 16,
            right: 16,
            top: 12,
            child: NewOrderAlert(
              onHandled: () {
                setState(() => _alertVisible = false);
                context.go(AppRouter.orders);
              },
            ),
          ),
      ],
    );

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _topBar(s, wide),
            if (allPaused)
              Container(
                width: double.infinity,
                color: AppTokens.brandRed,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Text(
                  s.allBrandsPaused,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            const Divider(height: 1),
            Expanded(
              child: wide
                  ? Row(
                      children: [
                        NavigationRail(
                          selectedIndex: index < 0 ? null : index,
                          onDestinationSelected: (i) => context.go(_routes[i]),
                          labelType: NavigationRailLabelType.all,
                          backgroundColor: AppTokens.surfaceDark,
                          destinations: [
                            for (var i = 0; i < _routes.length; i++)
                              NavigationRailDestination(
                                icon: Icon(_icons[i]),
                                selectedIcon: Icon(_selectedIcons[i]),
                                label: Text(labels[i]),
                              ),
                          ],
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(child: content),
                      ],
                    )
                  : content,
            ),
          ],
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              // -1 → nothing highlighted on secondary pages (printers, settings…)
              selectedIndex: index < 0 ? 0 : index,
              indicatorColor: index < 0 ? Colors.transparent : null,
              onDestinationSelected: (i) => context.go(_routes[i]),
              backgroundColor: AppTokens.surfaceDark,
              surfaceTintColor: Colors.transparent,
              height: 72,
              destinations: [
                for (var i = 0; i < _routes.length; i++)
                  NavigationDestination(
                    icon: Icon(_icons[i]),
                    selectedIcon: Icon(_selectedIcons[i]),
                    label: labels[i],
                  ),
              ],
            ),
      floatingActionButton: currentPath == AppRouter.orders
          ? FloatingActionButton.extended(
              onPressed: () => showComingSoon(context),
              backgroundColor: AppTokens.brandOrange,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: Text(s.navAddOrder),
            )
          : null,
      // On tablets the right side holds the order detail and its action buttons
      floatingActionButtonLocation: wide
          ? FloatingActionButtonLocation.startFloat
          : null,
    );
  }

  Widget _topBar(AppStrings s, bool wide) {
    return Container(
      color: AppTokens.surfaceDark,
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppTokens.brandOrange,
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            ),
            child: const Icon(Icons.restaurant, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 10),
          Text(
            s.appName,
            style: const TextStyle(
              fontSize: AppTokens.textH3,
              fontWeight: FontWeight.w800,
              color: AppTokens.onSurface,
            ),
          ),
          const Spacer(),
          _barButton(
            s.navAutoAccept,
            Icons.auto_awesome,
            AppTokens.brandBlue,
            wide,
            () => _showAutoAcceptDialog(s),
          ),
          const SizedBox(width: 8),
          _barButton(
            s.navPause,
            Icons.pause_circle,
            AppTokens.brandRed,
            wide,
            () => _showPauseDialog(s),
          ),
          const SizedBox(width: 4),
          _moreMenu(s),
        ],
      ),
    );
  }

  /// Labelled pill on tablets, icon-only on phones so the bar never overflows.
  Widget _barButton(
    String label,
    IconData icon,
    Color color,
    bool wide,
    VoidCallback onPressed,
  ) {
    // Tinted rather than solid: present but calm next to the order colours
    final tint = color.withValues(alpha: 0.10);
    if (!wide) {
      return IconButton(
        tooltip: label,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: tint,
          foregroundColor: color,
          minimumSize: const Size(48, 48),
        ),
        icon: Icon(icon),
      );
    }
    return TextButton.icon(
      icon: Icon(icon, size: 20),
      label: Text(label),
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: tint,
        foregroundColor: color,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceLg),
        shape: const StadiumBorder(),
      ),
    );
  }
}
