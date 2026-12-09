import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/router/app_router.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.child});
  final Widget child;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _labels = [
    AppRouter.orders,
    AppRouter.menu,
    AppRouter.history,
  ];

  static const _navIcons = [
    Icons.receipt_long,
    Icons.restaurant_menu,
    Icons.history,
  ];

  bool _gearMenuOpen = false;
  bool _pauseMenuOpen = false;
  bool _autoAcceptMenuOpen = false;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final currentPath = GoRouterState.of(context).matchedLocation;
    final selectedIndex = _labels.indexOf(currentPath);
    final navLabels = [s.navOrders, s.navMenu, s.navHistory];
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Top bar
            Container(
              color: AppTokens.surfaceDark,
              height: 64,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  // Gear icon -> settings menu
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      onTap: () => setState(() => _gearMenuOpen = !_gearMenuOpen),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Icon(
                          Icons.settings,
                          color: AppTokens.onSurface,
                          size: 32,
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  // Auto-accept button -> popup
                  ElevatedButton.icon(
                    icon: const Icon(Icons.auto_awesome, size: 20),
                    label: Text(s.navAutoAccept),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTokens.brandBlue,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(AppTokens.touchMin, AppTokens.touchMin),
                      padding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceXl),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppTokens.radiusFull),
                      ),
                    ),
                    onPressed: () {
                      setState(() {
                        _autoAcceptMenuOpen = !_autoAcceptMenuOpen;
                        _pauseMenuOpen = false;
                        _gearMenuOpen = false;
                      });
                    },
                  ),
                  const SizedBox(width: 12),
                  // Pause button -> popup
                  ElevatedButton.icon(
                    icon: const Icon(Icons.pause_circle, size: 20),
                    label: Text(s.navPause),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTokens.brandRed,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(AppTokens.touchMin, AppTokens.touchMin),
                      padding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceXl),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppTokens.radiusFull),
                      ),
                    ),
                    onPressed: () {
                      setState(() {
                        _pauseMenuOpen = !_pauseMenuOpen;
                        _autoAcceptMenuOpen = false;
                        _gearMenuOpen = false;
                      });
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  widget.child,
                  if (_gearMenuOpen) _gearMenu(s),
                  if (_pauseMenuOpen) _pauseMenu(s),
                  if (_autoAcceptMenuOpen) _autoAcceptMenu(s),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
        onDestinationSelected: (i) => context.go(_labels[i]),
        backgroundColor: AppTokens.surfaceDark,
        surfaceTintColor: Colors.transparent,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        height: 72,
        destinations: List.generate(_labels.length, (i) => NavigationDestination(
          icon: Icon(_navIcons[i]),
          selectedIcon: Icon(_navIcons[i]),
          label: navLabels[i],
        )),
      ),
      floatingActionButton: currentPath == AppRouter.orders
          ? FloatingActionButton.extended(
              onPressed: () {},
              backgroundColor: AppTokens.brandOrange,
              icon: const Icon(Icons.add),
              label: Text(s.navAddOrder),
            )
          : null,
    );
  }

  Widget _gearMenu(AppStrings s) {
    return Positioned.fill(
      child: Material(
        color: Colors.transparent,
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _gearMenuOpen = false),
                child: Container(color: Colors.black.withValues(alpha: 0.25)),
              ),
            ),
            Positioned(
              left: 16,
              top: 64,
              child: Material(
                color: AppTokens.surfaceDark,
                borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                elevation: AppTokens.elevationHigh,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _menuItem(s.navPrinters, Icons.print, () {
                      context.go(AppRouter.printers);
                      setState(() => _gearMenuOpen = false);
                    }),
                    _menuItem(s.navSettings, Icons.settings, () {
                      context.go(AppRouter.settings);
                      setState(() => _gearMenuOpen = false);
                    }),
                    _menuItem('Intégration', Icons.extension, () {
                      context.go(AppRouter.menuUpload);
                      setState(() => _gearMenuOpen = false);
                    }),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pauseMenu(AppStrings s) {
    return _popupMenu(
      s: s,
      label: s.navPause,
      color: AppTokens.brandRed,
      items: [
        _menuItem('Pause 15 min', Icons.timer, () {}),
        _menuItem('Pause 30 min', Icons.timer, () {}),
        _menuItem('Pause 60 min', Icons.timer, () {}),
        _menuItem('Fin de service', Icons.schedule, () {}),
        _menuItem('Reprise manuelle', Icons.play_circle, () {}),
      ],
      onDismiss: () => setState(() => _pauseMenuOpen = false),
    );
  }

  Widget _autoAcceptMenu(AppStrings s) {
    return _popupMenu(
      s: s,
      label: s.navAutoAccept,
      color: AppTokens.brandBlue,
      items: [
        _menuItem('Tout activer', Icons.auto_awesome, () {}),
        _menuItem('Tout désactiver', Icons.block, () {}),
        _menuItem('Par marque…', Icons.storefront, () {}),
        _menuItem('Par canal…', Icons.flaky, () {}),
      ],
      onDismiss: () => setState(() => _autoAcceptMenuOpen = false),
    );
  }

  Widget _popupMenu({
    required AppStrings s,
    required String label,
    required Color color,
    required List<Widget> items,
    required VoidCallback onDismiss,
  }) {
    return Positioned.fill(
      child: Material(
        color: Colors.transparent,
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onDismiss,
                child: Container(color: Colors.black.withValues(alpha: 0.25)),
              ),
            ),
            Center(
              child: Material(
                color: AppTokens.surfaceDark,
                borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                elevation: AppTokens.elevationHigh,
                child: Container(
                  width: 320,
                  constraints: BoxConstraints(maxHeight: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(AppTokens.spaceLg),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(AppTokens.radiusLg),
                            topRight: Radius.circular(AppTokens.radiusLg),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline, color: color, size: 24),
                            const SizedBox(width: AppTokens.spaceSm),
                            Expanded(
                              child: Text(
                                label,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: AppTokens.textH2,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      ...items,
                      const Divider(height: 1),
                      TextButton(
                        onPressed: onDismiss,
                        child: Text(s.cancel, style: const TextStyle(color: AppTokens.onSurfaceMid)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menuItem(String label, IconData icon, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: AppTokens.onSurfaceMid, size: 22),
      title: Text(
        label,
        style: const TextStyle(color: AppTokens.onSurface, fontSize: AppTokens.textBody),
      ),
      trailing: const Icon(Icons.chevron_right, color: AppTokens.onSurfaceMid),
      onTap: onTap,
    );
  }
}
