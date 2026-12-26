# MILESTONE 1.5 REPORT — Android Technical Baseline Audit

Date: 2026-12-25
Scope: Android-only mobile game. Audit and documentation only.

## 1. Executive summary
- Android baseline audited. Flutter 3.47.2 / Dart 3.13.2. Gradle 9.3.1. AGP (Flutter default). Kotlin via org.jetbrains.kotlin.android (deprecated built-in warning). Java 17. compileSdk/targetSdk from Flutter (36 per SDK), minSdk 24. Version 1.0.0+1. Package com.shadowgates.shadow_gates. Label "Shadow Gates". Landscape sensorLandscape. Permission INTERNET only.
- Analyzer 0 issues, tests 83/83 passed, debug APK build succeeded with -Pkotlin.incremental=false.
- R-18 root cause unresolved; workaround documented.
- Production readiness not claimed.

## 2. Android configuration inventory
- Flutter 3.47.2 stable, Dart 3.13.2.
- Gradle wrapper 9.3.1.
- AGP default from Flutter plugin; compileSdk/targetSdk = flutter.compileSdkVersion/targetSdkVersion (36).
- minSdk = flutter.minSdkVersion (24).
- Java source/target 17; Kotlin JVM target 17.
- ndkVersion = flutter.ndkVersion.
- org.gradle.jvmargs -Xmx8G.
- android.useAndroidX=true; newDsl=false; builtInKotlin=false (deprecated flags).
- screenOrientation sensorLandscape; configChanges extensive; hardwareAccelerated true.
- INTERNET permission declared.

## 3. Application identity and security audit
- applicationId com.shadowgates.shadow_gates (TODO comment remains).
- android:label "Shadow Gates" (branded).
- Icon @mipmap/ic_launcher (no adaptive icon config).
- versionName 1.0.0, versionCode 1.
- Permissions: INTERNET only. Needed for Co-op LAN prototype (R-04).
- No cleartext config; no backup rules specified (default allowBackup likely true from manifest default — not explicitly set). Requires future investigation for production.
- Release signing uses debug keys (R-08).

## 4. Lifecycle and stability findings
- configChanges handles orientation/locale/density/uiMode etc; singleTop launchMode.
- Save operations via SharedPreferences; dirty/pending tracking in SaveStore; auto-save blocked on corrupt save.
- No intentional process termination tested this audit (safety).

## 5. Rendering and performance observations
- CustomPainter + IsoProjection + ProceduralRig. No Flame migration.
- Potential bottlenecks: large simulation.dart (2481+ lines), game_screen.dart (1134 lines), TextPainter caching planned (R-13). Not optimized this audit.

## 6. Device verification evidence
- Device: realme RMX3850, Android 16, connected 192.168.1.2:46219.
- APK installed: Success. App launched: Success.
- Basic navigation/landscape: not fully audited this session — Pending.
- Save backup completed (9638 bytes).

## 7. Build and APK information
- Command: gradlew.bat :app:assembleDebug -Pkotlin.incremental=false
- APK: build/app/outputs/flutter-apk/app-debug.apk, 190892345 bytes.
- SHA-256: C8587A2AC20FA9CC4271EF0CAF3FAEEC6867FD165618A91DF892A0DD77BBF08A.
- Build: SUCCESSFUL.

## 8. Test results
- flutter analyze: No issues found.
- flutter test: 83/83 passed.
- No regressions vs Milestone 1.4 baseline.

## 9. Existing technical risks
- R-08 release signing blocked.
- R-17 save recovery UI implemented+unit-tested; limited physical verification.
- R-18 Kotlin incremental cache workaround; root cause unresolved.
- R-04 multiplayer production blocked.

## 10. Recommended next actions
- Investigate R-18 root cause further (Gradle/Kotlin cache).
- Complete on-device R-17 verification in controlled environment.
- Release signing config (R-08) when approved.

## 11. Evidence gap resolution (follow-up)
- AGP 9.1.0, Kotlin Gradle Plugin 2.4.0, Gradle 9.3.1, Java 17, Flutter 3.47.2, Dart 3.13.2.
- Effective SDK: compileSdk/targetSdk 36, minSdk 24 (from Flutter).
- APK size: 190,892,345 bytes (~182 MB) debug; largest entries kernel_blob.bin 48MB, libflutter.so 38MB, validation layer 14MB, isolate snapshot 11MB, classes.dex 10MB. Expected for debug build.
- Merged manifest: only INTERNET permission; no allowBackup/dataExtractionRules/fullBackupContent/network security config explicitly set (Android defaults apply). allowBackup not explicitly configured.
- Application ID TODO is template comment; package already branded.
- Device: launch + background/foreground return succeeded; landscape sensorLandscape enforced; app stable. No save modifications.
- Lifecycle: code-inspected + safe launch/background verified; deeper lifecycle not fully verified.

Final Milestone 1.5 status: PARTIALLY COMPLETE (core audit verified; some lifecycle/device checks pending).
