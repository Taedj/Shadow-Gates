import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/i18n/app_locale.dart';
import 'engine/save_store.dart';
import 'ui/game_screen.dart';
import 'ui/system_theme.dart';
import 'ui/title_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SaveStore.init();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const ShadowGatesApp());
}

class ShadowGatesApp extends StatefulWidget {
  const ShadowGatesApp({super.key});

  @override
  State<ShadowGatesApp> createState() => _ShadowGatesAppState();
}

class _ShadowGatesAppState extends State<ShadowGatesApp> {
  bool _awakened = false;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: AppLocale.current,
      builder: (_, lang, _) {
        final isAr = lang == AppLanguage.ar;
        return MaterialApp(
          title: AppLocale.t('app_title'),
          debugShowCheckedModeBanner: false,
          locale: Locale(isAr ? 'ar' : 'en'),
          theme: ThemeData.dark().copyWith(
            scaffoldBackgroundColor: SystemTheme.bg,
            colorScheme: const ColorScheme.dark(
              primary: SystemTheme.border,
              secondary: SystemTheme.violet,
              surface: SystemTheme.panel,
            ),
          ),
          builder: (_, child) => Directionality(
            textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
            child: child ?? const SizedBox.shrink(),
          ),
          home: _awakened
              ? const GameScreen()
              : TitleScreen(onAwaken: () => setState(() => _awakened = true)),
        );
      },
    );
  }
}
