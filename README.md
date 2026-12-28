# Shadow Gates (بوابات الظل)

**Android-first 2.5D Action RPG** built with Flutter (landscape, Arabic RTL default with live EN toggle).

> **Active Platform Directive:** Mobile only (**Android** first). Desktop (`windows/`) and browser (`web/`) directories remain in the repository untouched as **inactive future targets** and are out of scope for current builds, tests, and fixes. See [`AGENTS.md`](AGENTS.md).

## Project Structure

- `lib/core/` — Pure Dart simulation, models, stats, loot odds, quests, localization (`i18n/app_locale.dart`)
- `lib/engine/` — Game controller, `CustomPainter` renderer, `SharedPreferences` save store (`save_store.dart`), SFX & Co-op transport
- `lib/ui/` — Mobile landscape screens, HUD, virtual controls, panels, and save recovery UI (`save_recovery.dart`)
- `android/` — Active Android host project (`com.shadowgates.shadow_gates`, `sensorLandscape`, `INTERNET` permission)
- `server/` — Local LAN Co-op prototype server (`coop_server.dart`)
- `assets/sfx/` — Bundled `.wav` SFX assets (real playback wiring pending)
- `test/` — Unit, regression, and mobile/layout widget tests
- `gdd/` — Living Game Design Documents & progress tracker ([`gdd/COMPASS.md`](gdd/COMPASS.md))
- `audit/` — Technical audits, risk register ([`audit/TECHNICAL_RISKS.md`](audit/TECHNICAL_RISKS.md)), and milestone reports
- `windows/`, `web/` — Inactive future targets (kept intact, not currently maintained)

## Common Commands (Android)

```powershell
# Static analysis
flutter analyze
dart analyze server/coop_server.dart

# Automated tests
flutter test

# Build Android debug APK
flutter build apk --debug
# (Fallback if Kotlin incremental cache fails — see R-18)
.\android\gradlew.bat -p android :app:assembleDebug -Pkotlin.incremental=false

# Run on connected Android device
.\run_game.bat
```

## Status & Living Documentation

- **Progress Dashboard:** [`gdd/COMPASS.md`](gdd/COMPASS.md)
- **Risk Register:** [`audit/TECHNICAL_RISKS.md`](audit/TECHNICAL_RISKS.md)
- **All contributors and coding assistants** · Read [COMPASS](gdd/COMPASS.md) and [AGENTS.md](AGENTS.md) first. Check [what the Builder already supports](gdd/GAME_ENGINE_MASTER_PLAN.md#current-controls-and-limits) before adding code. Follow the [engine workflow](gdd/GAME_ENGINE_MASTER_PLAN.md#assistant-workflow) for new behavior.
