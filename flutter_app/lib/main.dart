import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'platform.dart' as bridge;
import 'reminders.dart';
import 'screens/shell.dart';
import 'screens/welcome_screen.dart';
import 'store.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await startStore();
  runApp(const GunumApp());
  await reminders.init();
}

Future<void> startStore() async {
  store.dir = Directory(await bridge.Platform.filesDir());
  await store.load();
}

class GunumApp extends StatelessWidget {
  const GunumApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Günüm',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Pal.light),
        darkTheme: buildTheme(Pal.darkPal),
        locale: const Locale('az'),
        supportedLocales: const [Locale('az')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) {
          final dark = Theme.of(context).brightness == Brightness.dark;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: dark ? Pal.darkPal.card : Pal.light.card,
            ),
            child: child!,
          );
        },
        home: ListenableBuilder(
          listenable: store,
          // Hesab dəyişəndə ekranlar sıfırdan qurulur
          builder: (_, _) => store.active == null ? const WelcomeScreen() : Shell(key: ValueKey(store.activeId)),
        ),
      );
}
