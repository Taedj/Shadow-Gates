@echo off
setlocal EnableExtensions DisableDelayedExpansion
title Shadow Gates - Publish game, Builder and Android APK
cd /d "%~dp0" || exit /b 1

:: --- Locate required tools -------------------------------------------------
set "FLUTTER_DIR=C:\src\flutter\bin"
set "NODE_DIR=C:\Program Files\nodejs"
set "PATH=%FLUTTER_DIR%\cache\dart-sdk\bin;%FLUTTER_DIR%;%NODE_DIR%;%LOCALAPPDATA%\bin;%PATH%"
set "PYTHONUTF8=1"
set "PUBLISH_RESULT=1"

echo Shadow Gates - game source, hosted Builder and Android debug APK
for %%T in (python git gh node dart flutter java) do (
    where %%T >nul 2>&1
    if errorlevel 1 (
        echo [ERROR] Missing tool: %%T. Check the installation and PATH.
        goto finish
    )
)

python -u -B "%~dp0tool\publish_github.py" %*
set "PUBLISH_RESULT=%ERRORLEVEL%"
:finish
if not "%PUBLISH_RESULT%"=="0" (
    echo.
    echo Publishing stopped with error code %PUBLISH_RESULT%. See the error above.
) else if "%~1"=="" (
    echo.
    echo Done. https://taedj.github.io/Shadow-Gates/
    echo https://github.com/Taedj/Shadow-Gates/releases/latest
)
if "%~1"=="" pause
exit /b %PUBLISH_RESULT%
