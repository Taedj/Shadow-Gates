@echo off
setlocal
title Shadow Gates - Android Launcher
cd /d "%~dp0"

set "FLUTTER_CMD=C:\src\flutter\bin\flutter.bat"
if not exist "%FLUTTER_CMD%" (
    where flutter >nul 2>nul
    if errorlevel 1 (
        echo [ERROR] Flutter not found in PATH or C:\src\flutter\bin\flutter.bat
        pause
        exit /b 1
    )
    set "FLUTTER_CMD=flutter"
)

echo ========================================
echo    SHADOW GATES - ANDROID LAUNCHER
echo ========================================
echo  1. Run on Connected Android Phone (Auto Wireless Connect)
echo  2. Build Android Debug APK
echo  3. Run Tests
echo  4. Run Static Analysis
echo ========================================
set "choice=1"
set /p choice="Select option (default 1): "

if "%choice%"=="1" goto device
if "%choice%"=="2" goto build_apk
if "%choice%"=="3" goto tests
if "%choice%"=="4" goto analyze
goto device

:device
echo.
echo Connecting to your paired Android phone...
call "%~dp0connect_phone.bat" --no-pause
set "ANDROID_ID="
for /f "tokens=1,2" %%A in ('"C:\Android\Sdk\platform-tools\adb.exe" devices 2^>nul') do (
    if "%%B"=="device" set "ANDROID_ID=%%A"
)
echo.
if defined ANDROID_ID (
    echo Starting Shadow Gates on %ANDROID_ID%...
    call "%FLUTTER_CMD%" run -d %ANDROID_ID%
) else (
    echo [ERROR] No authorized Android device detected.
    echo Connect via USB or pair wirelessly, then retry.
)
goto end

:build_apk
echo.
echo Building Android Debug APK...
echo.
call "%FLUTTER_CMD%" build apk --debug
if errorlevel 1 (
    echo.
    echo [WARN] Default flutter build failed (see R-18 Kotlin incremental cache).
    echo Retrying with Gradle -Pkotlin.incremental=false...
    pushd android
    call gradlew.bat :app:assembleDebug -Pkotlin.incremental=false
    popd
)
goto end

:tests
echo.
echo Running Shadow Gates tests...
echo.
call "%FLUTTER_CMD%" test
goto end

:analyze
echo.
echo Running Flutter and server analysis...
echo.
call "%FLUTTER_CMD%" analyze
if errorlevel 1 goto end
dart analyze server/coop_server.dart
goto end

:end
echo.
echo Process finished (exit code: %errorlevel%).
pause
