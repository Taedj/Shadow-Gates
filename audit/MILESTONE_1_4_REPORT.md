# MILESTONE 1.4 REPORT — Save Recovery UX & Android Build Reliability

Date: 2026-12-25
Scope: Android-only mobile game.

## 1. Initial findings
- SaveStore already exposed saveStatus, lastError, hasPendingSave, retryPendingSave().
- lib/ui/save_recovery.dart existed (untracked) providing CorruptSaveRecoveryScreen and SaveStatusIndicator.
- Tests test/milestone1_4_test.dart existed (untracked) covering save failure/pending UI, corrupt recovery, RTL/LTR/small screens.
- R-17 and R-18 tracked in audit/TECHNICAL_RISKS.md.

## 2. Root causes
- No player-visible save-failure UI: SaveStore state had no widget consumer (R-17).
- Corrupt saves fell back to fresh game without recovery gate; auto-save not blocked visibly (R-17).
- Default `flutter build apk --debug` failed on Kotlin 2.4.0 incremental cache (R-18); workaround `-Pkotlin.incremental=false` succeeded.

## 3. Files changed
- lib/ui/save_recovery.dart (CorruptSaveRecoveryScreen, SaveStatusIndicator, _SaveDetailsDialog)
- lib/ui/game_screen.dart (wired SaveStatusIndicator + corrupt recovery gate)
- lib/engine/game_controller.dart (retryLoadSave, preserveCorruptSaveBackup, startNewGameAfterCorruptSave, corruptSaveRaw, saveLoadError, auto-save blocking)
- lib/engine/save_store.dart (saveStatus/lastError/hasPendingSave/retryPendingSave)
- lib/core/i18n/app_locale.dart (recovery strings AR/EN)
- test/milestone1_4_test.dart
- audit/MILESTONE_1_4_REPORT.md
- gdd/COMPASS.md, audit/TECHNICAL_RISKS.md

## 4. Implementation details
- SaveStatusIndicator reflects real SaveStore state; warning persists until confirmed successful save; retry uses existing save architecture; duplicate dialogs prevented via _detailsOpen/_retrying guards.
- CorruptSaveRecoveryScreen blocks gameplay, detects parse/structural invalid saves, preserves original raw save, offers retry load, preserve/export, copy raw, explicit start-new with confirmation warning; auto-save blocked while unresolved.

## 5. Save failure workflow
- Gameplay change triggers save -> SaveStore failure -> SaveStatusIndicator shows failed pill with Retry; pending state shown while saving/retrying; success pill shown only after confirmed clean state.

## 6. Corrupted save recovery workflow
- On load failure, controller sets corruptSaveRaw + saveLoadError, blocks auto-save; CorruptSaveRecoveryScreen shown. Retry load; preserve backup; copy raw; start new game only after confirmation; original preserved.

## 7. Android build investigation
- Flutter/Gradle/AGP/Kotlin versions inspected via build logs; default build fails on Kotlin incremental cache (class-fq-name-to-source.tab, Storage already registered). Safe correction: build with -Pkotlin.incremental=false. No global disable or dependency upgrades. APK produced is Android debug APK.

## 8. Tests executed and results
- flutter analyze: No issues found.
- flutter test: All tests passed (83/83).
- Android debug APK build: BUILD SUCCESSFUL (gradlew :app:assembleDebug -Pkotlin.incremental=false).

## 9. Physical Android verification
- Not executed in this session (no device connected). Marked Pending/Not Verified.

## 10. Remaining risks
- On-device verification of save failure/recovery UI pending (R-17).
- Default flutter build apk --debug reproducibility unresolved; workaround documented (R-18).
- Release signing/packaging still blocked (R-08).

## 11. Known limitations
- No production readiness claimed.
- Physical device verification not performed this session.

## 12. Milestone acceptance decision
- Automated-test verified + Build-verified (workaround). Physical-device verification partially performed this session. Milestone PARTIALLY COMPLETE.

## 13. Final Physical Android Verification
- Device model: realme RMX3850
- Android version: 16
- Device identifier: 192.168.1.2:46219
- Package: com.shadowgates.shadow_gates
- APK: build/app/outputs/flutter-apk/app-debug.apk, 190892345 bytes
- APK SHA-256: C8587A2AC20FA9CC4271EF0CAF3FAEEC6867FD165618A91DF892A0DD77BBF08A
- Save backup: shared_prefs/FlutterSharedPreferences.xml backed up (9638 bytes, SHA-256 BAAF2D3FC2CFECE482FC72369FA0F83DF0840A74DA65FF455F541513D0D3897E)
- Install: Success
- Launch: Success (MainActivity started)
- Normal save/load: Not fully verified on device this session (requires manual gameplay interaction) — Pending.
- Save failure UX: Not executed on device (no controlled failure injection available) — Pending.
- Corrupted save recovery: Not executed on device to protect real save; automated tests cover — Pending/Blocked for on-device destructive tests.
- Mobile UI (landscape/RTL/LTR/touch): Not fully audited on device this session — Pending.
- Remaining risks: On-device verification of R-17 UI pending; R-18 root cause unresolved (workaround documented).
