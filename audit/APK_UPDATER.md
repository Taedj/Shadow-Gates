# GitHub APK updater · 2026-12-27

[Setup and release steps](../gdd/GITHUB_CONTENT_DELIVERY_PLAN.md#apk-updates-from-github-releases)

| Evidence | Result |
| --- | --- |
| `Implemented` | Android debug startup check, configurable public GitHub URL, AR/EN prompt, progress and cancellation, size, SHA-256, package ID, build code and signer checks, Android install permission and installer handoff. |
| `Source-Verified` | Flutter and server analysis found zero issues. The release index generator produced matching metadata and digest on a temporary APK copy. |
| `Unit-Tested` | 298/298 Flutter tests. Ten updater tests cover metadata filtering, offline startup, cancellation, failure, permission retry and mocked handoff. AR/EN prompt coverage includes 844×390 and 1280×720. |
| `Build-Verified` | The Flutter build encountered R-18. Direct Gradle assembly with Kotlin incremental compilation disabled succeeded. Android SDK tools verified package `com.shadowgates.shadow_gates`, version `1.0.1+2`, API 24 minimum, install permission, FileProvider and matching signer for local builds 1 and 2. |
| `Pending` | Publish a higher build code, check live download, reject a differently signed APK, confirm Android installation and verify the original save on the phone. |

Artifact — `build/app/outputs/apk/debug/app-debug.apk` (155,365,520 bytes).

The default feed for future builds is `https://github.com/Taedj/Shadow-Gates/releases/latest/download/update.json`. GitHub confirmed that `Taedj/Shadow-Gates` is public and returned HTTP 404 for its latest-release API. The APK listed above accepts this URL through the title screen. All 10 updater tests passed again after the default URL change.

The app reads a development index up to 32 KiB and accepts APKs up to 384 MiB. Downloads require user acceptance. Clearing the URL disables checks. Publish a higher build code with a fix to supersede a bad release. R-08 remains `Blocked`.
