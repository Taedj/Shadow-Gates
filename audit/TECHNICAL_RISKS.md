# TECHNICAL_RISKS.md — Shadow Gates

> Prioritized register of verified technical, platform, security, gameplay-math, and maintainability risks found in the codebase.

---

## Severity Legend
- **P0 (Critical):** Causes data loss, broken platform behavior, security flaws, or severe economy corruption.
- **P1 (High):** Blocks scaling into Stage 2/3 production features or causes poor UX on mobile.
- **P2 (Medium):** Maintainability debt, visual/audio polish gaps, or subtle edge-case bugs.
- **P3 (Low):** Cleanup, minor inconsistencies, and future-proofing items.

---

## 1. Risk Register

| ID | Sev | Area | Finding (Verified in Code) | Impact | Recommended Remediation |
| :--- | :---: | :--- | :--- | :--- | :--- |
| **R-01** | **P0** | Persistence | `lib/engine/save_store_io.dart` uses relative `File('shadow_gates_save.json')` with silent `catch (_) {}`. | **All Android/iOS saves silently fail** (relative path is read-only). Players lose progress on every app restart! | Add `path_provider` (`getApplicationDocumentsDirectory()`) for mobile/desktop and `localStorage`/`SharedPreferences` for Web. Log errors in debug. |
| **R-02** | **P0** | Android Release | `android/app/src/main/AndroidManifest.xml` lacks `<uses-permission android:name="android.permission.INTERNET"/>`. | Debug builds work via `src/debug/`, **release APK/AAB cannot connect to Co-op WebSocket or HTTP leaderboard**. | Add `INTERNET` permission to `src/main/AndroidManifest.xml`. |
| **R-03** | **P0** | Loot Economy | `simulation.dart:_rollRarity()` subtracts `dropBonus * 0.18` from `rng()` and clamps to `0.0`, checking `mythic` first. | At high `PER`/`Fortune Eye`, **16%+ of E-Rank Gate drops become guaranteed Mythics**, contradicting published `0.05%` odds and breaking progression! | Replace flat subtraction with weighted probability scaling (multiplicative luck factor on Rare+ weights). |
| **R-04** | **P0** | Multiplayer Security | `server/coop_server.dart` trusts client `boss_damage`, relays arbitrary JSON without auth, rate limiting, or room cleanup. | Any client can instantly kill bosses, spoof player IDs, or exhaust server memory with stale rooms. | Move combat/HP/loot authority server-side, add session tokens, validate payloads, delete empty rooms. |
| **R-05** | **P1** | Architecture | `lib/core/systems/simulation.dart` is **2,481 lines** (`2,327` non-empty) and `lib/ui/game_screen.dart` is **1,134 lines**. | High merge conflict risk, hard to unit-test subsystems in isolation, slow iteration. | Split `simulation.dart` into modular systems (`combat`, `waves`, `progression`, `economy`, `auto_battle`, `serialization`); split `game_screen.dart` into focused widgets. |
| **R-06** | **P1** | Save Integrity | `_serial` resets to `1` on app restart and is not saved; `save_store_io.dart` uses synchronous `writeAsStringSync(..., flush: true)` on the UI thread. | Possible **duplicate item/shadow IDs** across sessions (breaking equip/salvage/evolve lookups!); frame hitches on low-end phones during combat auto-saves. | Persist `_serial` or switch to UUIDs; write saves asynchronously with debounce / temp-file atomic rename. |
| **R-07** | **P1** | Web Platform | `save_store_stub.dart` is memory-only; `ws_transport_stub.dart` always fails; `web/manifest.json` uses `portrait-primary` and default blue theme. | Web players lose saves on refresh and cannot use Co-op; PWA metadata is unbranded. | Implement Web `localStorage` and `dart:html`/`package:web` or `web_socket_channel`; update `web/manifest.json` & `web/index.html`. |
| **R-08** | **P1** | Android Release | `android/app/build.gradle.kts` signs `release` with debug keys; `applicationId` is placeholder-commented; no adaptive launcher icon. | Cannot upload to Google Play Store as-is. | Generate upload keystore, configure `key.properties` (gitignored), add adaptive `ic_launcher.xml`. |
| **R-09** | **P1** | Mobile Controls | Left joystick + right buttons exist inside a `Stack`, and **Auto-Battle** continuously overwrites `moveInputX/Y` every frame. | Touching the joystick while `AUTO` is on causes input fighting/jitter. | Pause or temporarily yield Auto-Battle movement while joystick is actively held. |
| **R-10** | **P2** | Networking Config | `game_controller.dart` hardcodes `'ws://127.0.0.1:8080/ws'`. | Real Android phones cannot connect to PC or cloud Co-op server without editing source code. | Add configurable server URL (`--dart-define` + Settings input). |
| **R-11** | **P2** | Audio | `assets/sfx/*.wav` (6 files) are bundled in `pubspec.yaml` but never played; `SfxService.enabled` is not persisted. | Dead asset bytes in APK/Web build; user mute choice resets every restart. | Wire `audioplayers` or `flame_audio`, add BGM, persist audio settings. |
| **R-12** | **P2** | Physics / Feel | No enemy-vs-enemy separation; projectiles pass through pillars; hazards/nodes ignore pillar overlap on spawn. | Mobs stack into single blobs; ranged enemies shoot through cover; unfair spawn overlaps. | Add lightweight circle separation steering, projectile-vs-pillar hit checks, and safe spawn retries. |
| **R-13** | **P2** | Rendering Perf | `DungeonPainter.shouldRepaint` always returns `true`; repaints even when `paused`; allocates new `TextPainter` every frame for corpses & damage numbers. | Unnecessary battery drain on phones while paused; GC spikes during big AoE hits. | Gate `frameTick` when paused; cache static `TextPainter` labels; pool floating damage text painters. |
| **R-14** | **P2** | Command Parity | 7+ UI actions mutate `GameSimulation` directly instead of `GameCommand`; `GameCommand.toJson()` omits `subEvolution` and `isHpPotion`. | Future server replay / multiplayer sync will diverge on those actions. | Route all mutations through `GameCommand` and complete `toJson()`/`fromJson()`. |
| **R-15** | **P2** | Logic Bugs | `debugForceEpicDrop()` increments `itemsCrafted++`; `dailyStreak` doesn't reset after missed days; `FloatingText` hardcodes `TextDirection.ltr`; `Mini-Radar` ignores RTL & `SafeArea`. | Skewed achievement stats; broken streak semantics; Arabic punctuation/notch overlaps. | Separate debug flags from metrics; compute day-delta for streak; use `AppLocale.isAr ? rtl : ltr`; respect `SafeArea`. |
| **R-16** | **P3** | Repo Hygiene | `shadow_gates_save.json` (dev save artifact) is sitting in the repository root; `flutter_lints` only. | Accidental commits of local player save data. | Add `shadow_gates_save.json` and `server/leaderboard.json` to `.gitignore`. |

---

## 2. Recommended Next Steps Order (Decision Gate)
Before starting **any** implementation of the next major evolution, confirm:
1. **Rendering direction:** Stay on optimized **`CustomPainter` + sprite/shader layers**, OR migrate the dungeon canvas to **Flame**?
2. **Art direction:** Keep procedural vector rigs, blend painted portraits/icons + vector rigs, or move to full **2D sprite sheets / tilesets**?
3. **Multiplayer scope for next milestone:** Local LAN Co-op polish (`ws://192.168.1.x:8080/ws` + real leaderboard UI) vs. cloud-hosted authoritative backend?

Once confirmed, execute strictly in order: **P0 fixes → P1 modular refactor → P2 rendering/camera/physics upgrade → P3 audio/content/multiplayer.**
