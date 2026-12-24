# CURRENT_ARCHITECTURE.md — Shadow Gates

> Describes the **actual runtime architecture** observed in the codebase (not planned docs).

---

## 1. High-Level Layer Diagram

```text
+-------------------------------------------------------------------+
|  UI Layer (lib/ui/) — Flutter Widgets + Material 3 Dark Theme     |
|  TitleScreen -> GameScreen (Hub / Dungeon / Modals / F9 Debug)    |
+-----------------------------+-------------------------------------+
                              | reads sim state (~15Hz notifyListeners)
                              | sends GameCommand (and some direct calls!)
                              v
+-------------------------------------------------------------------+
|  Engine Bridge (lib/engine/game_controller.dart)                  |
|  - Single Flutter Ticker (60Hz frame loop)                        |
|  - frameTick ValueNotifier<int> (triggers CustomPaint at 60Hz)    |
|  - Auto-save trigger on sim.saveVersion change                    |
|  - Owns CoopTransport -> wraps LocalLoopbackTransport             |
+---------------+-----------------------------------+---------------+
                |                                   |
                v                                   v
+-------------------------------+   +-------------------------------+
| Core Simulation (lib/core/)   |   | Platform Adapters (lib/engine)|
| Pure Dart — NO Flutter import |   | - DungeonPainter (Canvas)     |
| - GameSimulation (2,481 lines)|   | - ProceduralRig (vector art)  |
| - DungeonGenerator            |   | - IsoProjection (oblique)     |
| - 10 model files              |   | - SaveStore (IO / stub)       |
| - AppLocale (AR/EN strings)   |   | - WsTransport (IO / stub)     |
+-------------------------------+   | - SfxService (SystemSound)    |
                                    +-------------------------------+
```

---

## 2. Boot & Frame Loop Flow
1. `main()` (`lib/main.dart`):
   - `WidgetsFlutterBinding.ensureInitialized()`
   - Locks `SystemChrome.setPreferredOrientations` to `landscapeLeft` + `landscapeRight`.
   - Enables `SystemUiMode.immersiveSticky`.
   - Mounts `ShadowGatesApp` → `ValueListenableBuilder<AppLanguage>(AppLocale.current)`.
   - Wraps app in `Directionality(textDirection: isAr ? rtl : ltr)`.
   - Default route: `TitleScreen` → on tap swaps to `GameScreen`.
2. `GameScreen.initState()`:
   - Instantiates `GameController` and attaches a `SingleTickerProviderStateMixin` `Ticker`.
   - Subscribes to both `GameController` (`~15Hz` HUD refresh) and `AppLocale.current`.
3. Every Ticker frame (`_onTick`):
   - Computes `dt` (clamped inside `sim.tick(rawDt)` to `0.0..0.05s`).
   - Calls `sim.tick(dt)`.
   - Calls `_autoSaveIfNeeded()` (if `sim.saveVersion != _lastSavedVersion`, writes full JSON synchronously!).
   - Increments `frameTick.value++` → repaints `DungeonPainter`.
   - Every 4th tick (`~15Hz`), calls `notifyListeners()` → rebuilds `GameScreen` and open HUD overlays.

---

## 3. Command vs. Direct Mutation Audit
The project **intends** for every player action to go through `GameCommand` → `GameTransport.send()` (for multiplayer portability). **In reality, several UI actions bypass `GameCommand` and mutate `GameSimulation` directly:**

| Action | Calls `controller.send(GameCommand)`? | Actual Call Site |
| :--- | :---: | :--- |
| Move, Skills, `ARISE`, Potions | Yes | `game_screen.dart` |
| Enter Gate, Enter Tower, Return Hub | Yes | `gate_select_screen.dart`, `game_screen.dart` |
| Stat Allocate, Class, Sub-Evo, Skill Node | Yes | `character_panel.dart` |
| Equip, Salvage, Bulk Salvage, Enhance, Craft | Yes | `character_panel.dart`, `forge_panel.dart` |
| Shadow Evolve, Potion Brew | Yes | `character_panel.dart`, `forge_panel.dart` |
| Quests, Daily Trial, Achievements, Silver→Gold | Yes | `quest_panel.dart` |
| Daily Gift, Key Pack, Summon, Buy/Equip Aura | Yes | `shop_panel.dart` |
| **`respecStats()`** | **NO (direct call)** | `character_panel.dart:131` |
| **`equipBestGear()`** | **NO (direct call)** | `character_panel.dart:382` |
| **`refineScrapToSilver()` / `refineRareMatToShards()`** | **NO (direct call)** | `forge_panel.dart:169,180` |
| **`claimPassReward(lv)`** | **NO (direct call)** | `shop_panel.dart:144` |
| **`autoBattleEnabled` toggle** | **NO (direct field write)** | `game_screen.dart:689` |
| **`autoAimEnabled` / `hapticsEnabled` / `showDebugHitboxes`** | **NO (direct field write)** | `settings_panel.dart`, `debug_overlay.dart` |
| **`resetProgress()`** | **NO (direct call)** | `settings_panel.dart:133` |
| **`paused` toggle** | **NO (direct field write)** | `game_screen.dart:62` |

*Also note:* `GameCommand.toJson()` omits `subEvolution` and `isHpPotion` fields even though `GameCommand` carries them!

---

## 4. State Ownership & Localization Coupling
- **Global Mutable Singletons:**
  - `AppLocale.current` (`ValueNotifier<AppLanguage>`) — read directly inside `GameSimulation` (for banner/floating text generation), meaning **simulation output strings are baked in the language active at the moment the event fired** (they do not re-translate when switching AR↔EN later).
  - `SfxService.enabled` (`static bool`) — not stored in `GameSimulation` or save file.
  - `ws_transport_io.dart` `_socket` (`WebSocket?`) — module-level global variable.
  - `save_store_stub.dart` `_memoryBackup` (`String?`) — module-level global variable.

---

## 5. Flame Engine Presence
- **Flame is NOT installed and NOT used anywhere in the repository.**
- `pubspec.yaml` contains zero Flame dependencies.
- All game loop, projection, depth sorting, particle, and rig rendering logic is custom-written using Flutter's `Ticker` + `CustomPainter` (`dart:ui` / `flutter/rendering.dart`).

---

## 6. Multiplayer Architecture (Current)
- `lib/engine/ws_transport.dart` wraps `LocalLoopbackTransport` (executes locally with zero latency, then mirrors `command.toJson()` over WebSocket if connected).
- `server/coop_server.dart` is a standalone `dart:io` HTTP + WebSocket server:
  - `/ws` — assigns `hunter_<N>`, places in `global_gate`, supports `join_room`, tracks a naive per-room `roomBossHp` double (`1000.0` initial), broadcasts raw client messages to room peers.
  - `/leaderboard` — `POST` upserts `{ name, bestFloor }`, `GET` returns top 50 sorted descending; persisted to `server/leaderboard.json`.
  - `/` — JSON health status `{ service, online, rooms }`.
- **No authoritative simulation** runs on the server; each client runs its own local enemies, waves, drops, and economy.
