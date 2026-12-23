import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'features/settings/settings_store.dart';
import 'features/splash/splash_page.dart';
import 'services/app_services.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

class QuranApp extends StatelessWidget {
  const QuranApp({super.key, required this.services});
  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AppServices>.value(value: services),
        Provider.value(value: services.repo),
        Provider.value(value: services.tajweed),
        ChangeNotifierProvider.value(value: services.settings),
        ChangeNotifierProvider.value(value: services.sedekah),
        ChangeNotifierProvider.value(value: services.bookmarks),
        ChangeNotifierProvider.value(value: services.stabilo),
        ChangeNotifierProvider.value(value: services.downloads),
        ChangeNotifierProvider.value(value: services.audio),
      ],
      child: Builder(builder: (context) {
        final themeMode = context.select<SettingsStore, ThemeMode>((s) => s.themeMode);
        return MaterialApp(
          title: 'Al-Quran',
          debugShowCheckedModeBanner: false,
          navigatorKey: rootNavigatorKey,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: themeMode,
          home: const SplashPage(),
        );
      }),
    );
  }
}
