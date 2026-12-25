# TECHNICAL_RISKS.md — Shadow Gates

> Prioritized register of verified technical, platform, security, gameplay-math, and maintainability risks found in the codebase.

---

## Severity Legend
- **P0 (Critical):** Causes data loss, broken platform behavior, security flaws, or severe economy corruption.
- **P1 (High):** Blocks scaling into Stage 2/3 production features or causes poor UX on mobile.
- **P2 (Medium):** Maintainability debt, visual/audio polish gaps, or subtle edge-case bugs.
- **P3 (Low):** Cleanup, minor inconsistencies, and future-proofing items.

**Evidence labels used in Status:** `Implemented` • `Source-Verified` • `Unit-Tested` • `Device-Verified` • `Production-Ready` • `Blocked` (`Planned` = unstarted backlog). No item below is `Device-Verified` or `Production-Ready` unless explicitly stated; see `audit/MILESTONE_1_2_REPORT.md` for the unit-test evidence baseline and `audit/ANDROID_DEVICE_VERIFICATION_2026-12-25.md` for the single-device Android debug cold-start evidence.

---

## 1. Risk Register

| ID | Sev | Area | Finding (Source-Verified) | Status (2026-12-24, Milestone 1.2) | Recommended / Applied Remediation |
| :--- | :---: | :--- | :--- | :---: | :--- |
| **R-01** | **P0** | Persistence | `lib/engine/save_store_io.dart` used relative `File('shadow_gates_save.json')` with silent `catch (_) {}`. | **Device-Verified** *(Android debug cold-start only)* + **Unit-Tested** | Migrated `SaveStore` to `shared_preferences: 2.5.6` (`shadow_gates_save_v1`) with serialized latest-wins writes, bounded retry/backoff, `SaveStatus`/`hasPendingSave`/`lastError` tracking, and error logging. Legacy desktop migration now validates JSON before persistence, writes only after confirmed success, preserves the original file, and uses a `.migrated` marker to prevent stale resurrection (`Unit-Tested` with mocks). Android emulator-free device check (2026-12-25, realme RMX3850 / Android 16, debug APK hash-matched): existing on-device save written by the same build loaded after `force-stop` cold restart; read-only navigation left prefs unchanged. Remaining gaps: controlled gameplay write→force-stop→relaunch roundtrip, release build, Web/desktop run. |
| **R-02** | **P0** | Android Release | `android/app/src/main/AndroidManifest.xml` lacked `<uses-permission android:name="android.permission.INTERNET"/>`. | **Source-Verified** *(debug APK launches; no network call exercised on device)* | Added `<uses-permission android:name="android.permission.INTERNET"/>` to `src/main/AndroidManifest.xml` (inherited by release builds). |
| **R-03** | **P0** | Loot Economy | `simulation.dart:_rollRarity()` subtracted `dropBonus * 0.18` from `rng()` and clamped to `0.0`, checking `mythic` first. | **Unit-Tested** | Replaced with `computeAdjustedDropOdds()` multiplicative luck scaling (`common: 0.0` .. `mythic: 2.10`), normalized to sum to `1.0`, unbiased `_rng.nextDouble()`; Milestone 1.2 handles non-finite bonuses safely and makes zero-probability fallback select a positive-probability rarity (`rollRarityFromOdds`). Verified by boundary, deterministic seeded-roll, and RED-gate tests. |
| **R-04** | **P0** | Multiplayer Security | `server/coop_server.dart` trusted client `boss_damage`, relayed arbitrary JSON without auth, rate limiting, or room cleanup. | **Source-Verified** *(LAN/prototype only; production `Blocked`)* | Added message/body limits, 60 msg/s fixed 1-second window rate limit, room regex validation, server-stamped `playerId`, `dx/dy` & `boss_damage` clamping, ping/error cleanup, leaderboard sanitization. Server remains **LAN/prototype-only, not `Production-Ready`**; TLS (`wss://`), auth, server-authoritative combat/loot, bounded connections/rooms/body buffering, and leaderboard trust are `Blocked` pending approved protocol redesign. |
| **R-05** | **P1** | Architecture | `lib/core/systems/simulation.dart` is **2,481 lines** and `lib/ui/game_screen.dart` is **1,134 lines** (pre-Milestone-1.2 baseline; validation helpers add lines). | **Planned** | Split `simulation.dart` into modular systems; split `game_screen.dart` into focused widgets (deferred to P1 milestone). |
| **R-06** | **P1** | Save Integrity | `_serial` reset to `1` on app restart and was not saved; `save_store_io.dart` used synchronous `writeAsStringSync`. | **Device-Verified** *(Android debug cold-start)* + **Unit-Tested** | Persisted `serial` in save JSON + legacy v1 ID regex scan to prevent duplicates; async `SharedPreferences.setString` replaces sync file write. Milestone 1.2 adds atomic import validation, defaulting for historical v1 saves, and confirmed-save version tracking. On-device save contains persisted `serial`/item/shadow IDs and loaded after cold restart. |
| **R-07** | **P1** | Web Platform | `save_store_stub.dart` was memory-only; `ws_transport_stub.dart` always fails; `web/manifest.json` used `portrait-primary` and default blue theme. | **Source-Verified** *(browser run pending)* | `SharedPreferences` now covers Web `localStorage` and `web/manifest.json` updated to `landscape` + Shadow Gates branding. WebSocket Web transport still pending; not `Device-Verified`. |
| **R-08** | **P1** | Android Release | `android/app/build.gradle.kts` signs `release` with debug keys; `applicationId` is placeholder-commented; no adaptive launcher icon. | **Planned** *(production release `Blocked`)* | Generate upload keystore, configure `key.properties` (gitignored), add adaptive `ic_launcher.xml`. |
| **R-09** | **P1** | Mobile Controls | Left joystick + right buttons exist inside a `Stack`, and **Auto-Battle** continuously overwrites `moveInputX/Y` every frame. | **Planned** | Pause or temporarily yield Auto-Battle movement while joystick is actively held. |
| **R-10** | **P2** | Networking Config | `game_controller.dart` hardcodes `'ws://127.0.0.1:8080/ws'`. | **Planned** | Add configurable server URL (`--dart-define` + Settings input). |
| **R-11** | **P2** | Audio | `assets/sfx/*.wav` (6 files) are bundled in `pubspec.yaml` but never played; `SfxService.enabled` was not persisted. | **Implemented** *(persistence `Unit-Tested`; `.wav` playback pending)* | `sfxEnabled` & `autoBattleEnabled` now persist in save JSON and sync on load. Real `.wav` playback remains pending. |
| **R-12** | **P2** | Physics / Feel | No enemy-vs-enemy separation; projectiles pass through pillars; hazards/nodes ignore pillar overlap on spawn. | **Planned** | Add lightweight circle separation steering, projectile-vs-pillar hit checks, and safe spawn retries. |
| **R-13** | **P2** | Rendering Perf | `DungeonPainter.shouldRepaint` always returns `true`; repaints even when `paused`; allocates new `TextPainter` every frame for corpses & damage numbers. | **Planned** | Gate `frameTick` when paused; cache static `TextPainter` labels; pool floating damage text painters. |
| **R-14** | **P2** | Command Parity | 7+ UI actions mutate `GameSimulation` directly instead of `GameCommand`; `GameCommand.toJson()` omits `subEvolution` and `isHpPotion`. | **Planned** | Route all mutations through `GameCommand` and complete `toJson()`/`fromJson()`. |
| **R-15** | **P2** | Logic Bugs | `debugForceEpicDrop()` incremented `itemsCrafted++`; `dailyStreak` didn't reset after missed days; `FloatingText` hardcoded `TextDirection.ltr`; `Mini-Radar` ignores RTL & `SafeArea`. | **Unit-Tested** *(partial; `Mini-Radar` pending)* | Fixed `debugForceEpicDrop()`, DST-safe calendar `dailyStreak` reset (`ensureDailyReset()` using UTC date-only differences), and `FloatingText` RTL direction. `Mini-Radar` `SafeArea`/RTL still pending (UI redesign out of Milestone 1 scope). |
| **R-16** | **P3** | Repo Hygiene | `shadow_gates_save.json` (dev save artifact) was sitting in the repository root; `flutter_lints` only. | **Source-Verified** | Added `shadow_gates_save.json`, `shadow_gates_save.json.migrated`, and `server/leaderboard.json` to `.gitignore` and committed pre-Milestone 1 Git checkpoint. |

---

## 2. Recommended Next Steps Order (Decision Gate)
Before starting **any** implementation of the next major evolution, confirm:
1. **Rendering direction:** Stay on optimized **`CustomPainter` + sprite/shader layers**, OR migrate the dungeon canvas to **Flame**?
2. **Art direction:** Keep procedural vector rigs, blend painted portraits/icons + vector rigs, or move to full **2D sprite sheets / tilesets**?
3. **Multiplayer scope for next milestone:** Local LAN Co-op polish (`ws://192.168.1.x:8080/ws` + real leaderboard UI) vs. cloud-hosted authoritative backend?

Once confirmed, execute strictly in order: **P0 fixes → P1 modular refactor → P2 rendering/camera/physics upgrade → P3 audio/content/multiplayer.**
