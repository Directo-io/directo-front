import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'core/theme.dart';
import 'data/providers.dart';
import 'ui/screens/app_shell.dart';
import 'ui/screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Kitchen tablet: landscape only, immersive, screen always on.
  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    try {
      await WakelockPlus.enable();
    } catch (_) {}
  }

  await initializeDateFormatting('fr_FR');

  runApp(ProviderScope(child: DirectoApp()));
}

class DirectoApp extends ConsumerWidget {
  DirectoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(settingsProvider.select((s) => s.language));
    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));
    return MaterialApp(
      title: 'Directo',
      debugShowCheckedModeBanner: false,
      theme: DirectoTheme.light,
      darkTheme: DirectoTheme.dark,
      themeMode: switch (themeMode) { 'dark' => ThemeMode.dark, 'light' => ThemeMode.light, _ => ThemeMode.system },
      locale: language == 'ar'
          ? Locale('ar', 'EG')
          : Locale('fr', 'FR'),
      supportedLocales: const <Locale>[
        Locale('fr', 'FR'),
        Locale('ar', 'EG'),
      ],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        DirectoColors.dark = Theme.of(context).brightness == Brightness.dark;
        // Large-text accessibility: honour system scaling up to
        // 1.3x (kitchen readability) without breaking tablet layout.
        final scaler = MediaQuery.textScalerOf(context);
        final clamped = scaler.clamp(
          minScaleFactor: 0.9,
          maxScaleFactor: 1.3,
        );
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: clamped),
          child: child ?? SizedBox.shrink(),
        );
      },
      home: AuthGate(),
    );
  }
}

/// Live mode requires a signed-in Firebase user; demo mode
/// bypasses auth entirely. No manual token path exists.
class AuthGate extends ConsumerWidget {
  AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demoMode = ref.watch(settingsProvider.select((s) => s.demoMode));
    if (demoMode) return AppShell();
    final authState = ref.watch(authStateProvider);
    return authState.when(
      data: (user) => user == null ? LoginScreen() : AppShell(),
      loading: () => Scaffold(
        backgroundColor: DirectoColors.bg,
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (_, __) => LoginScreen(),
    );
  }
}
