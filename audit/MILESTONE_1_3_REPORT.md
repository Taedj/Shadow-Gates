# MILESTONE_1_3_REPORT.md — Platform Verification & Release Baseline

> **Date:** `2026-12-25`  
> **Scope:** Milestone 1.3 platform verification and release-readiness baseline only: regression commands, Android debug build/install/on-device persistence + recovery checks, Web release build + browser persistence/recovery checks, build/configuration review, and affected `audit/`/`gdd/` documentation.  
> **Out of scope / not changed:** no Flame migration, rendering redesign, large refactor, gameplay/economy/loot/dungeon changes, AI Visual Factory, Multiplayer redesign, public deployment, production signing keys/credentials, or source/Gradle/test changes.  
> **Evidence labels:** `Implemented` • `Source-Verified` • `Unit-Tested` • `Build-Verified` • `Device-Verified` • `Browser-Verified` • `Production-Ready` • `Blocked` • `Pending`. Labels below apply only to the exact scope stated beside them.

---

## 1. Executive Decision

- **Milestone 1.3 verification baseline: GO** — regression suite is green, the Android debug APK was built/installed and passed controlled progress → force-stop → relaunch, corrupt-save preservation, and induced save-failure logging checks; the Web release build launched in Chrome 159 and passed fresh launch, progress/localStorage persistence, reload, close/reopen, corrupt-save preservation, and restore checks.
- **Production / release readiness: NO-GO** — Android release still signs with debug keys (`R-08`), no release build was produced, save failures and corrupt-save fallback have no user-visible recovery UI (`R-17`), default `flutter build apk --debug` failed in this environment (`R-18`), launcher/web metadata branding has drift, and verification covers one Android 16 phone plus headless desktop Chrome only.
- **Windows:** intentionally **not built/verified** (`Pending`/skipped) because `AGENTS.md` sets Mobile as the active target and treats Windows desktop as inactive unless explicitly overridden. Milestone 1.3 only required Windows "if Windows is an approved target."

---

## 2. Platforms, Artifacts & Method

| Item | Result | Evidence |
| :--- | :--- | :--- |
| Android device | realme `RMX3850` (`RE5C39L1`), Android 16 (API 36), physical `1264×2780`, 560 dpi, landscape app | `Device-Verified` |
| Android package | `com.shadowgates.shadow_gates`, versionName `1.0.0`, versionCode `1`, `minSdk=24`, `targetSdk=36` | `Source-Verified` + `Device-Verified` (`dumpsys package`) |
| Android build variant | **debug APK only** (release config reviewed, release build not produced) | `Build-Verified` (debug), release `Pending` |
| Android APK | `build/app/outputs/flutter-apk/app-debug.apk` (identical copy at `build/app/outputs/apk/debug/app-debug.apk`), `190,892,345` bytes, built `2026-12-25 01:16:39`, SHA-256 `31A0C7B51B7D21BAC619026679562475A6BFF90F31F96B1977B399316676DB42` | `Build-Verified` |
| Device install | `adb -s 192.168.1.2:40691 install -r build/app/outputs/flutter-apk/app-debug.apk` → `Success`; on-device APK hash matched local; `lastUpdateTime=2026-12-25 01:18:42` | `Device-Verified` |
| Web build | `flutter build web --release` → `√ Built build\web` (53.9s); 45 files, `41,742,222` bytes; `main.dart.js` `2,388,980` bytes | `Build-Verified` |
| Web browser | Chrome `159.0.8154.113`, headless via CDP (Node `v24.20.0`), local `python -m http.server 8765 --bind 127.0.0.1 --directory build\web`, viewport `984×505` DPR 1, persistent profile reused across close/reopen | `Browser-Verified` (stated Chrome headless scope only) |
| Windows | Skipped — not an approved target under `AGENTS.md` mobile-only directive | `Pending` / out of scope |
| Other host shells | Only `android/`, `web/`, `windows/` exist; no iOS/Linux/macOS projects | `Source-Verified` |

**Device test hygiene:** The phone returned `SecurityException` for `pm clear` (`CLEAR_APP_USER_DATA` restricted for the shell on that user), so clean-state setup/restore used `am force-stop` + `run-as com.shadowgates.shadow_gates` on app-private files. The user's real Lv.47 save was backed up before destructive tests (7,320 bytes, SHA-256 `6F19B9DCF47CB94072B4C50596E5CA018BDA46063413F443C5073FF3E03CB011`) and restored at the end. Screenshots referenced below live in the ignored `build/` directory (not committed) and were captured from the real phone or Chrome session.

---

## 3. Regression Commands & Exact Results

Run from `D:\work\Dev\Game` before verification artifacts/docs were added; no Dart, Gradle, or test files were modified by Milestone 1.3.

| Command | Output | Status |
| :--- | :--- | :--- |
| `flutter analyze` | `No issues found! (ran in 73.9s)` | `Unit-Tested` / static analysis: 0 issues |
| `dart analyze server/coop_server.dart` | `No issues found!` | static analysis: 0 issues |
| `flutter test` | `00:08 +69: All tests passed!` | `Unit-Tested`: 69/69 passed, 0 failed |

No tests were skipped, weakened, hidden, or altered.

---

## 4. Build & Configuration Review

| Check | Finding | Label |
| :--- | :--- | :--- |
| Android application ID | `namespace` and `applicationId` are both `com.shadowgates.shadow_gates` in `android/app/build.gradle.kts:8,19`; placeholder `TODO` comment remains above `applicationId` | `Source-Verified` |
| Android version | `version: 1.0.0+1` in `pubspec.yaml`; installed package reports `versionName=1.0.0`, `versionCode=1`; `minSdk=24`, `targetSdk=36` | `Source-Verified` + `Device-Verified` |
| Android release signing | `buildTypes.release.signingConfig = signingConfigs.getByName("debug")` (`build.gradle.kts:32-37`) — release is debug-signed; not release-ready | `Source-Verified`; production release `Blocked` |
| Android INTERNET permission | `<uses-permission android:name="android.permission.INTERNET"/>` present in `android/app/src/main/AndroidManifest.xml:2` | `Source-Verified` (no network call exercised on device) |
| Android manifest/UI metadata | `android:label="shadow_gates"` (lowercase internal name, not branded "Shadow Gates"); `screenOrientation="sensorLandscape"`; launcher icon mipmap present, no adaptive icon config | `Source-Verified` |
| Plugin registration | Generated Android registrant registers `jni` (`JniPlugin`) and `shared_preferences_android` (`SharedPreferencesPlugin`); Windows generated plugins list only `jni` FFI (`shared_preferences_windows` is Dart-only) | `Source-Verified` |
| Save storage | `shared_preferences: ^2.5.6` (lock `2.5.6`), key `shadow_gates_save_v1`; Android app-private `shared_prefs/FlutterSharedPreferences.xml`; Web browser `localStorage` key `flutter.shadow_gates_save_v1` | `Source-Verified` + `Device-Verified` + `Browser-Verified` |
| Web manifest/PWA metadata | `web/manifest.json` has name `Shadow Gates`, short name `ShadowGates`, `orientation: landscape`, colors `#030712`, and 192/512 + maskable icons | `Source-Verified` |
| Web HTML metadata | `web/index.html` still has Flutter defaults: `<meta name="description" content="A new Flutter project.">`, `<title>shadow_gates</title>`, `apple-mobile-web-app-title="shadow_gates"`; runtime `MaterialApp` changes browser tab title to localized `بوابات الظل` | `Source-Verified` (branding/SEO drift finding) |
| Package metadata | `pubspec.yaml` description is still `"A new Flutter project."`; `assets/sfx/` is bundled | `Source-Verified` |
| Missing platform projects | No `ios/`, `linux/`, or `macos/`; `windows/` exists but is inactive/not approved; `android/` and `web/` are the active verified hosts | `Source-Verified` |
| Debug build vs release readiness | Debug APK successfully built and run; release build not attempted; debug signing + missing adaptive icon + release verification mean debug success does **not** imply release readiness | `Build-Verified` (debug) • release `Blocked`/`Pending` |

### Android build tooling finding (`R-18`)

- **Default command failed:** `flutter build apk --debug` failed in this environment during the Kotlin 2.4.0 incremental cache step with errors including `Could not close incremental caches ... class-fq-name-to-source.tab` and `Storage ... is already registered`.
- **Successful workaround (no repo/Gradle config change):**
  ```powershell
  cmd /c "cd /d D:\work\Dev\Game\android && gradlew.bat :app:assembleDebug -Pkotlin.incremental=false"
  ```
  → `BUILD SUCCESSFUL`, producing the installed debug APK above. An environment-variable attempt (`ORG_GRADLE_PROJECT_kotlin.incremental=false`) did not avoid the failure.
- **Assessment:** developer-build reproducibility issue, not a runtime app failure; needs follow-up (Kotlin/Gradle cache investigation or explicit documented build flag) before treating the standard build command as reliable.

---

## 5. Android Verification Scenarios (`Device-Verified`, debug APK)

### S1 — Existing-save upgrade / cold load

- Installed the new debug APK over the existing install (`install -r`) with the user's save intact, force-stopped, cleared logcat, launched, and tapped the wake button.
- Hub loaded the original Lv.47 save (power `10071`, class/title text `مستوى 47 ملك ال...`, resources matching the backed-up save).
- No `GameController`/`SaveStore` errors, `E/flutter`, `FATAL`, `RenderFlex`, or overflow matches in the captured logcat window.
- Screenshot: `build/m13_s1_upgrade_existing_save.png`.

### S2 — Fresh state → meaningful progress → force-stop → relaunch

1. Force-stopped app and removed `shared_prefs/FlutterSharedPreferences.xml` via `run-as` to obtain a true fresh start. Launched: fresh hub showed level 0 / rank E / power 591 / starter resources (`build/m13_s2_fresh_hub.png`); prefs file did not exist until progress was created.
2. Opened the gate panel and entered an E-rank gate, enabled Auto-Battle, and played until progress was saved.
3. Captured persisted save before force-stop (`shared_prefs/FlutterSharedPreferences.xml`, 4,646 bytes, SHA-256 `3F538647F43100ECC2BF1BE6EBB31C5BBC236D3EEA4837826A9D9D601B1F3385`):
   - `level=2`, `xp=150`, `serial=50`, `silver=423`, `gold=493`, `gateKeys=6`, `hpPotions=2`, `dailyKills=15`, `dailyGathers=1`, `dailyGates=1`, `totalGatesCleared=1`, `statPoints=11`, `settings.autoBattleEnabled=true`.
4. `adb shell am force-stop com.shadowgates.shadow_gates` → launch → wake → hub.
5. **Result:** persisted prefs SHA-256 after relaunch remained exactly `3F538647...F3385` (byte-identical), and loaded stats matched the captured values; hub screenshot `build/m13_s2_after_relaunch.png` shows restored level 2 progress. No unexpected reset to fresh game, no stale/duplicate save restoration, no logcat errors.
- Related dungeon progress screenshot: `build/m13_progress.png`.

### S3 — Corrupt-save handling & restore

Two corrupt variants were tested against a stopped app (`shared_prefs/FlutterSharedPreferences.xml` replaced via `run-as`):

| Variant | Logcat evidence | Persistence/UI result |
| :--- | :--- | :--- |
| Malformed JSON (`{this is not valid json`, 151-byte prefs, SHA-256 `F266D9652E230A2F28FF895BB850D87F1AD102A85A91543D81CA170806D0B3DB`) | `[GameController] Save import failed: FormatException: Invalid JSON: FormatException: Unexpected character (at character 2)` | Launched + woke without crash; app showed fresh-looking hub; prefs SHA-256 after launch/wake remained **unchanged** (`F266D965...B3DB`) — no silent overwrite. Screenshot: `build/m13_s3_corrupt_malformed.png`. |
| Valid JSON, wrong field type (`{"version":1,"level":"oops"}`, SHA-256 `EB0DA6056AAA1ACC5EC33EAB5B148C107F58578F658E22B829D71D66BB3C93ED`) | `[GameController] Save import failed: FormatException: level must be an integer Original save preserved; auto-save blocked.` | Prefs SHA-256 after launch remained **unchanged** (`EB0DA605...C93ED`, `preserved=True`); no crash/log error other than expected import rejection. |

- Restored the disposable good-progress backup via `run-as`: prefs SHA-256 returned to `3F538647...F3385`, launched cleanly, logcat had no errors; screenshot `build/m13_s3_restored_good.png`.
- Restored the user's original backup: prefs SHA-256 returned to `6F19B9DC...CB011` (7,320 bytes), app loaded the original Lv.47 save; screenshot `build/m13_restored_original_user_save.png`.
- **Gap:** corrupt-save fallback starts a fresh-looking simulation with no visible warning/recovery UI; preservation is silent and only surfaced in logs (`R-17`).

### S4 — Save-failure logging & visibility (induced failure)

- Using the disposable good-progress save, force-stopped the app, then restricted permissions via `run-as`: `chmod 400 shared_prefs/FlutterSharedPreferences.xml`, `chmod 500 shared_prefs` (removes directory write permission; read still works).
- Launched, woke, and played a gate in Auto-Battle. Gameplay advanced in memory (hub screenshot shows level 4, resource gains, gate-cleared modal) while persistence repeatedly failed:
  - `E SharedPreferencesImpl: Couldn't rename file .../shared_prefs/FlutterSharedPreferences.xml to backup file .../FlutterSharedPreferences.xml.bak`
  - `[SaveStore] SharedPreferences.setString returned false.` (12 `SaveStore` failure lines in the captured window)
- Persisted prefs SHA-256 remained exactly `3F538647...F3385` (older saved state kept; new progress not persisted).
- **Visibility finding:** no in-game banner/dialog/toast indicated save failure or pending/unsaved state; the UI continued looking normal. Source grep confirms `saveLoadError`, `SaveStore.lastError`, `SaveStore.saveStatus`, `hasPendingSave`, and `GameController.retryPendingSave()` have no widget/UI consumer. Only logcat/console logging exists.
- After force-stop, restored permissions (`chmod 700 shared_prefs`, `chmod 600` file), restored the user's original backup, verified SHA-256 `6F19B9DC...CB011`, launched/woke with no errors, and confirmed the original Lv.47 hub: `build/m13_final_restored_original.png`.
- Screenshot of failure session: `build/m13_s4_save_failure.png`.

---

## 6. Web Verification Scenarios (`Browser-Verified`, Chrome 159 headless)

**Build:** `flutter build web --release` succeeded (`√ Built build\web`), with Flutter's informational Wasm dry run succeeded note and icon tree-shaking messages only. Served locally from `build\web` via Python HTTP server.

| Scenario | Action | Result | Screenshot |
| :--- | :--- | :--- | :--- |
| Initial launch | Navigate `http://127.0.0.1:8765/` | Flutter view mounted; Arabic RTL title screen rendered; `localStorage` empty; browser tab title localized to `بوابات الظل`; console only Flutter loader debug message | `build/m13_web_title.png` |
| Fresh hub / gate entry | Wake at title → hub → gate button → E-rank gate | Fresh hub then dungeon entered; `localStorage` got `flutter.shadow_gates_save_v1` | `build/m13_web_hub.png`, `build/m13_web_gates.png`, `build/m13_web_dungeon.png` |
| Progress creation | Enable Auto-Battle, play until gate cleared | Persisted save: `level=2`, `xp=150`, `serial=42`, `silver=403`, `gold=493`, `keys=6`, `dailyKills=15`, `dailyGates=1`, `totalGates=1`, `statPoints=11`, `autoBattle=true`; localStorage raw value `2,928` chars, SHA-256 `C266694D8F446DE2EEADC8A3ABFCF167820EB9481EC78879CD94670CAADC37EA` | `build/m13_web_progress2.png` |
| Reload | `Page.reload`, wait, wake | localStorage SHA-256 remained exactly `C266694D...37EA`; hub restored level 2 progress and resources | `build/m13_web_after_reload_hub.png` |
| Close/reopen | `Browser.close`, relaunch Chrome with same profile, navigate, wake | localStorage present, SHA-256 remained `C266694D...37EA`; hub restored level 2 progress (not fresh/stale) | `build/m13_web_reopen_hub.png` |
| Corrupt save | Set `flutter.shadow_gates_save_v1` to JSON-encoded malformed save `{this is not valid json`, reload, wake, enter a gate, play ~12s | Browser console: `[GameController] Save import failed: FormatException: Invalid JSON: FormatException: SyntaxError: Expected property name or '}' in JSON at position 1 (line 1 column 2) Original save preserved; auto-save blocked.` Fresh-looking level 0 fallback; storage value byte-identical before/after all actions (`preserved=true`); no crash | `build/m13_web_corrupt_hub.png`, `build/m13_web_corrupt_after_actions.png` |
| Restore | Rewrite known-good save into localStorage, reload, wake | SHA-256 returned to `C266694D...37EA`; level 2 stats restored | `build/m13_web_restored_hub.png` |

**Web caveats:** verified only on headless desktop Chrome 159 (SwiftShader/ANGLE) over localhost HTTP, not a mobile browser, HTTPS, production hosting, or installed PWA. WebSocket Web transport remains stubbed/pending (`R-07`). Browser console logging is the only save-error visibility, same gap as Android (`R-17`).

---

## 7. Failed Tests / Unresolved Issues / Gaps

| Item | Detail | Status |
| :--- | :--- | :--- |
| Default Android debug build command fails | `flutter build apk --debug` failed on Kotlin 2.4.0 incremental cache; Gradle `-Pkotlin.incremental=false` workaround succeeded; no repo config changed | `R-18` — `Build-Verified` workaround / default command unresolved |
| No save-failure or corrupt-save UI | Real induced write failure and corrupt imports produce only log lines; gameplay continues normally with unsaved progress; no recovery/retry UI | `R-17` — `Device-Verified` + `Browser-Verified` gap |
| Release signing / packaging | Release uses debug signing config, `android:label` lowercase, no adaptive icon; no release build produced | `R-08` — `Source-Verified`, production release `Blocked` |
| Branding metadata drift | `web/index.html` description/title still Flutter defaults; `pubspec.yaml` description default "A new Flutter project." | `Source-Verified` |
| Coverage limits | One Android 16 device (realme RMX3850), one headless Chrome 159 desktop session; no other Android versions, iOS, or mobile browsers | `Pending` |
| Windows desktop | Skipped intentionally (not approved target under mobile-only directive) | `Pending` / out of scope |
| Stress/failure timing | Process death mid-write, storage-full/ENOSPC, retry recovery UX on real devices, network LAN Co-op on device not executed | `Unit-Tested` only / `Pending` |

---

## 8. Risk Register Status Changes Applied

- `R-01` (Persistence): upgraded to **`Device-Verified`** (Android debug controlled write→force-stop→relaunch + corrupt-save preservation + induced failure log) + **`Browser-Verified`** (Chrome 159 localStorage roundtrip/corrupt preservation) + **`Unit-Tested`**; remaining release/UI gaps noted.
- `R-06` (Save Integrity): upgraded to **`Device-Verified`** + **`Browser-Verified`** + **`Unit-Tested`**; serial and progress survived controlled relaunch on both targets without duplicates/stale state.
- `R-07` (Web Platform): upgraded to **`Browser-Verified`** (Chrome 159 headless) + **`Source-Verified`**; WebSocket Web transport and production branding/browser coverage still pending, not `Production-Ready`.
- `R-08` (Android Release): remains production `Blocked`; debug build `Build-Verified`; release signing/icon findings confirmed `Source-Verified`.
- Added `R-17` (P1): Save Failure & Recovery UX — no user-visible save-failure/corrupt-save recovery surface.
- Added `R-18` (P2): Android debug build reproducibility — default command fails in this environment; documented Gradle workaround works.

See `audit/TECHNICAL_RISKS.md` and `gdd/COMPASS.md` for updated rows, changelog, and cross-links.

---

## 9. Final Release Gate

- **Verification baseline:** **GO** for the scope verified here (Android debug single-device persistence/recovery and Chrome 159 Web persistence/recovery, with regression suite 0 analyze issues and 69/69 tests passing).
- **Production release:** **NO-GO** until at minimum: release signing/keystore + release build verification (`R-08`), save-failure/corrupt-save user recovery UX (`R-17`), reliable default Android build command (`R-18`), branding metadata cleanup, broader device/browser matrix, and production readiness review of Co-op (still LAN prototype-only / `Blocked`).
- No source changes beyond this report and the two tracker/risk docs; awaiting approval before any further milestone work.
