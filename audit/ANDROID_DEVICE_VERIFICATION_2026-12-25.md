# ANDROID_DEVICE_VERIFICATION — 2026-12-25

> **Scope:** Read-only on-device verification of the existing Android debug build on a physical phone over wireless ADB. No source code, APK, or save data was modified by this verification session.
> **Device:** realme `RMX3850`, Android 16 (API 36), `1264×2780` physical panel, 560 dpi, phone timezone CET.
> **Package:** `com.shadowgates.shadow_gates` v`1.0.0` (versionCode 1, minSdk 24, targetSdk 36).
> **Build under test:** `build/app/outputs/apk/debug/app-debug.apk` (190,892,345 bytes, built 2026-12-24 21:55 local PC time).
> **Evidence labels:** `Device-Verified` below applies **only** to the items explicitly listed in §2 on this single Android debug build. Anything not executed remains `Pending`/`Unit-Tested`.

---

## 1. Artifact Match

| Check | Command | Result |
| :--- | :--- | :--- |
| Connected device | `adb connect 192.168.1.2:40691` / `adb devices -l` | `device` — `RMX3850` Android 16 |
| Installed package path | `adb shell pm path com.shadowgates.shadow_gates` | `/data/app/.../com.shadowgates.shadow_gates-.../base.apk` |
| Local APK SHA-256 | `Get-FileHash build/app/outputs/apk/debug/app-debug.apk -Algorithm SHA256` | `48A01577F444221A150D8ACB01BFDFDBB0EBB36DDD9C775F282EA558CFDCC749` |
| On-device APK SHA-256 | `adb shell sha256sum <base.apk path>` | `48A01577F444221A150D8ACB01BFDFDBB0EBB36DDD9C775F282EA558CFDCC749` |
| Match | — | **True** (exact byte match) |
| Install/update time on device | `dumpsys package com.shadowgates.shadow_gates` | `lastUpdateTime=2026-12-24 22:15:51` (first install `2026-12-24 00:01:59`) |

---

## 2. Device-Verified Checks

### 2.1 Cold-start persistence (read path) — `Device-Verified`
1. Existing on-device save present in `shared_prefs/FlutterSharedPreferences.xml` (7,320 bytes, mtime `2026-12-25 00:34`), key `flutter.shadow_gates_save_v1`: `level 47`, `hunterClass: monarch`, `subEvolution: nightblade`, `gold 377334`, `manaCrystals 18020`, `gateKeys 13`, tower `currentFloor 103 / bestFloor 102`, 10 shadows, `dailyDateKey: 2026-12-25`.
   - The prefs file was written by this same installed build (update at 22:15, written at 00:34 during prior on-device play), evidencing the Android write path works on device.
2. `adb shell am force-stop com.shadowgates.shadow_gates` → `logcat -c` → launcher intent via `monkey`.
3. App cold-restarted to the Arabic RTL title screen (`بوابات الظل — اضغط للاستيقاظ`, landscape, `version 0.1.0 • مصممة للجوال`), then after tapping **اضغط للاستيقاظ** entered the hub showing the **loaded save**: level `47`, `ملك الظل...`, power `10071`, `377334` silver, `18020` mana crystals, `13` gate keys, and the previously built hub state.
4. After cold launch + opening/closing Settings, prefs file size and mtime (`00:34`, 7,320 bytes) were unchanged, confirming read-only loading does not rewrite the confirmed save when nothing changed.

### 2.2 Logcat / stability — `Device-Verified` (launch + navigation window)
- `logcat` filtered for `E/flutter`, `FATAL EXCEPTION`, `RenderFlex`, `overflowed`: **no matches** during launch, title→hub, or Settings open/close.
- Flutter engine log shows Impeller/Vulkan backend active.
- No crash/log error observed in the tested window (~3 minutes of app foreground use).

### 2.3 Layout & localization on device — `Device-Verified` (sampled screens)
- Title screen: Arabic RTL layout, landscape (`2780×1264`), server badge, EN button, version label render correctly; no clipping/overflow visible.
- Hub: RTL HUD (level/class/power, resource bar, action buttons, radar panel, tooltips) renders correctly with no visible overflow at device aspect ratio.
- Settings modal: language switch (`العربية / EN`), auto-aim, haptics, SFX, hit-areas toggles render and are laid out RTL cleanly.

### 2.4 Daily calendar reset on device — `Device-Verified` (data evidence only)
- On-device save after the local CET midnight shows `dailyDateKey: 2026-12-25` and `dailyStreak: 1`; the app was installed/used earlier on `2026-12-24`. Consistent with the calendar-date `ensureDailyReset` path executing on a real device across midnight.
- Not separately verified: DST transition day, backward clock, malformed key on device (covered by `Unit-Tested` suite only).

---

## 3. Explicitly NOT Verified / Still Pending

- **Interactive gameplay write-after-relaunch roundtrip in this session:** this check was read-only; no in-game action was performed to generate a brand-new save write and then relaunch. The existing prefs file written by the same build is supporting evidence, not a fresh controlled roundtrip.
- **Process-death during an active save / retry-under-failure on device:** mock/unit tests only.
- **Legacy desktop `shadow_gates_save.json` migration on a real Windows/macOS/Linux run:** not run; out of current mobile-only scope.
- **Release APK/AAB build, release signing (`R-08`), adaptive icon, size/performance profiling, battery/thermal:** not run.
- **Androids other than Android 16 / realme RMX3850, and iOS:** not run.
- **Web/Chrome, Windows desktop:** out of scope per `AGENTS.md` (mobile-only focus) and not verified.
- **Full UI sweep (all screens: Codex, Forge, Shadow Army, Tower, Co-op, Quest, Achievements, EN LTR mode):** only title, hub, and Settings visually inspected on device.
- **Co-op LAN server interoperability on device:** not run; production multiplayer remains `Blocked`.
- **`.wav` SFX real playback (`R-11`):** not verified by ear; not wired per prior audit.

---

## 4. Status Updates Applied

- `gdd/COMPASS.md`: Save / Persistence and Mobile & Platform Readiness notes updated with Android debug-device cold-start evidence; `R-01` and `R-06` evidence updated to include `Device-Verified` (Android debug cold-start) while keeping remaining gaps explicit.
- `audit/TECHNICAL_RISKS.md`: `R-01` and `R-06` status notes updated; `R-02` still not manifest-runtime-tested beyond APK install/launch (INTERNET permission not exercised by a network call on device).
- No source code changed; `flutter analyze`/`flutter test` not re-run because no Dart/Gradle files were modified (last recorded: 0 issues, 69/69 passing).
