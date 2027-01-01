import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/i18n/app_locale.dart';
import 'engine/asset_sync.dart';
import 'engine/catalog_sync.dart';
import 'engine/dev_bundle_sync.dart';
import 'engine/engine_sync.dart';
import 'engine/locale_sync.dart';
import 'engine/save_store.dart';
import 'engine/world_map_sync.dart';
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
  WorldMapSync? worldSync;
  AssetSync? assetSync;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    if (DevBundleSync.offlineCampaign) {
      try {
        worldSync = await DevBundleSync.openAndroid(embedded: rootBundle);
      } catch (error) {
        debugPrint('Offline campaign startup failed: $error');
      }
    } else if (kDebugMode && const bool.fromEnvironment('SG_DEV_BUNDLES')) {
      try {
        worldSync = await DevBundleSync.openAndroid();
        unawaited(worldSync.refresh());
      } catch (error) {
        debugPrint('Using built-in content after bundle startup failed: $error');
      }
    } else {
      worldSync = await WorldMapSync.open();
      unawaited(worldSync.refresh());
      assetSync = await AssetSync.open();
      unawaited(assetSync.refresh());
      final catalogSync = await CatalogSync.open();
      unawaited(catalogSync.refresh());
      final localeSync = await LocaleSync.open();
      unawaited(localeSync.refresh());
      final engineSync = await EngineSync.open();
      unawaited(engineSync.refresh());
    }
  }
  runApp(ShadowGatesApp(worldSync: worldSync, assetSync: assetSync));
}

class ShadowGatesApp extends StatefulWidget {
  const ShadowGatesApp({
    super.key,
    this.worldSync,
    this.assetSync,
    this.offlineCampaign = DevBundleSync.offlineCampaign,
  });
  final WorldMapSync? worldSync;
  final AssetSync? assetSync;
  final bool offlineCampaign;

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
              ? GameScreen(
                  worldSync: widget.worldSync,
                  assetSync: widget.assetSync,
                )
              : TitleScreen(
                  offlineCampaign: widget.offlineCampaign,
                  // Never load a campaign save against the built-in world.
                  onAwaken: widget.offlineCampaign &&
                          widget.worldSync?.activeBundleRevision == null
                      ? null
                      : () => setState(() => _awakened = true),
                ),
        );
      },
    );
  }
}
