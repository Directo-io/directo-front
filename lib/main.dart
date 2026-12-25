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

  runApp(const ProviderScope(child: DirectoApp()));
}

class DirectoApp extends ConsumerWidget {
  const DirectoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(
      settingsProvider.select((s) => s.language),
    );
    return MaterialApp(
      title: 'Directo',
      debugShowCheckedModeBanner: false,
      theme: DirectoTheme.light,
      locale: language == 'ar'
          ? const Locale('ar', 'EG')
          : const Locale('fr', 'FR'),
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
        // Large-text accessibility: honour system scaling up to
        // 1.3x (kitchen readability) without breaking tablet layout.
        final scaler = MediaQuery.textScalerOf(context);
        final clamped = scaler.clamp(
          minScaleFactor: 0.9,
          maxScaleFactor: 1.3,
        );
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: clamped),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const AppShell(),
    );
  }
}
