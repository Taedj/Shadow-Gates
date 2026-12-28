@echo off
setlocal
title Shadow Gates - Build Android APK
cd /d "%~dp0"

set "NO_PAUSE=0"
set "DO_INSTALL=0"
set "BUILD_MODE=debug"

for %%A in (%*) do (
    if /I "%%~A"=="--no-pause" set "NO_PAUSE=1"
    if /I "%%~A"=="--install" set "DO_INSTALL=1"
    if /I "%%~A"=="--release" set "BUILD_MODE=release"
)

if /I "%BUILD_MODE%"=="release" (
    set "GRADLE_TASK=:app:assembleRelease"
    set "APK_PATH=build\app\outputs\flutter-apk\app-release.apk"
) else (
    set "GRADLE_TASK=:app:assembleDebug"
    set "APK_PATH=build\app\outputs\flutter-apk\app-debug.apk"
)

echo ========================================
echo   SHADOW GATES - ANDROID APK BUILD
echo   Mode: %BUILD_MODE%
echo ========================================

pushd android
call gradlew.bat %GRADLE_TASK% "-Pkotlin.incremental=false"
set "BUILD_RC=%errorlevel%"
popd

if not "%BUILD_RC%"=="0" (
    echo.
    echo [ERROR] Build failed ^(exit code: %BUILD_RC%^).
    goto finish
)

echo.
if exist "%APK_PATH%" (
    echo [OK] APK built successfully: %APK_PATH%
    for %%F in ("%APK_PATH%") do echo      Size: %%~zF bytes ^| Modified: %%~tF
    powershell -NoProfile -Command "$h=(Get-FileHash '%APK_PATH%' -Algorithm SHA256).Hash; Write-Host ('     SHA-256: ' + $h)"
) else (
    echo [WARN] Build succeeded but expected APK not found at %APK_PATH%.
)

if "%DO_INSTALL%"=="1" (
    echo.
    echo Installing onto connected Android device...
    set "ADB_CMD=C:\Android\Sdk\platform-tools\adb.exe"
    if not exist "%ADB_CMD%" set "ADB_CMD=adb"
    "%ADB_CMD%" install -r "%APK_PATH%"
    set "BUILD_RC=%errorlevel%"
    if "%BUILD_RC%"=="0" (
        echo [OK] Installed successfully.
    ) else (
        echo [ERROR] Install failed ^(exit code: %BUILD_RC%^).
    )
)

:finish
echo.
if "%NO_PAUSE%"=="0" pause
exit /b %BUILD_RC%
