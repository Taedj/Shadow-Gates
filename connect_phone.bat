@echo off
setlocal enabledelayedexpansion
title Connect Android Phone (Wireless ADB)
cd /d "%~dp0"

set "ADB=C:\Android\Sdk\platform-tools\adb.exe"
if not exist "%ADB%" set "ADB=adb"

echo Checking already connected devices...
"%ADB%" devices | findstr /r /c:"device$" >nul
if %errorlevel%==0 (
    echo [OK] Phone is already connected!
    "%ADB%" devices -l
    if "%~1"=="--no-pause" exit /b 0
    pause
    exit /b 0
)

echo Searching for your paired phone automatically via Wi-Fi (mDNS)...
set "FOUND_ADDR="
for /f "tokens=1,2,3*" %%A in ('"%ADB%" mdns services 2^>nul') do (
    echo %%B | findstr /i "_adb-tls-connect._tcp" >nul
    if !errorlevel!==0 (
        set "FOUND_ADDR=%%C"
    )
)

if defined FOUND_ADDR (
    echo Found phone at !FOUND_ADDR! — connecting...
    "%ADB%" connect !FOUND_ADDR!
    "%ADB%" devices -l
    if "%~1"=="--no-pause" exit /b 0
    pause
    exit /b 0
)

echo.
echo [INFO] Auto-discovery did not find the phone.
echo Make sure "Wireless debugging" is ON and the phone is on the same Wi-Fi.
echo (Because you already paired once, you do NOT need the pairing code!)
echo.
set "TARGET="
set /p TARGET="Enter IP:Port (or just Port for 192.168.1.4): "
if "%TARGET%"=="" exit /b 1
echo %TARGET% | findstr ":" >nul
if errorlevel 1 set "TARGET=192.168.1.4:%TARGET%"

"%ADB%" connect %TARGET%
"%ADB%" devices -l
if "%~1"=="--no-pause" exit /b 0
pause
