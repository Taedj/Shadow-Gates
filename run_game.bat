@echo off
setlocal
title Shadow Gates - 2.5D ARPG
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
echo       SHADOW GATES - LAUNCHER
echo ========================================
echo  1. Run on Windows Desktop
echo  2. Run on Web (Chrome)
echo  3. Run on Connected Phone (Auto Wireless Connect)
echo  4. Run Tests
echo ========================================
set "choice=1"
set /p choice="Select option (default 1): "

if "%choice%"=="1" goto windows
if "%choice%"=="2" goto web
if "%choice%"=="3" goto device
if "%choice%"=="4" goto tests
goto windows

:windows
echo.
echo Starting Shadow Gates on Windows (first build can take 30-60 seconds)...
echo.
call "%FLUTTER_CMD%" run -d windows
goto end

:web
echo.
echo Starting Shadow Gates on Chrome...
echo.
call "%FLUTTER_CMD%" run -d chrome
goto end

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
    echo Starting Shadow Gates on default device...
    call "%FLUTTER_CMD%" run
)
goto end

:tests
echo.
echo Running Shadow Gates tests...
echo.
call "%FLUTTER_CMD%" test
goto end

:end
echo.
echo Process finished (exit code: %errorlevel%).
pause
