import 'package:directo/core/l10n/app_strings.dart';
import 'package:directo/core/router/app_router.dart';
import 'package:directo/core/theme/app_theme.dart';
import 'package:directo/ui/core/widgets/screen_awake.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: DirectoApp()));
}

class DirectoApp extends ConsumerWidget {
  const DirectoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Directo',
      // Created once; rebuilding it here used to reset navigation on every rebuild
      routerConfig: ref.watch(routerProvider),
      theme: directoTheme(context),
      localizationsDelegates: const [
        AppStringsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('fr'), Locale('en')],
      locale: const Locale('fr'),
      debugShowCheckedModeBanner: false,
      builder: (context, child) => ScreenAwake(child: child),
    );
  }
}

/// Minimal localization delegate so strings switch between fr (default) and en.
class AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const AppStringsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'fr' || locale.languageCode == 'en';

  @override
  Future<AppStrings> load(Locale locale) => Future.value(AppStrings(locale));

  @override
  bool shouldReload(covariant AppStringsDelegate old) => false;
}
