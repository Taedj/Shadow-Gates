@echo off
setlocal
cd /d "%~dp0" || exit /b 1

:: --- Locate required tools -------------------------------------------------
set "FLUTTER_DIR=C:\src\flutter\bin"
set "NODE_DIR=C:\Program Files\nodejs"
set "PATH=%FLUTTER_DIR%;%NODE_DIR%;%PATH%"

:: Verify flutter is available
where flutter >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Flutter not found at %FLUTTER_DIR%. Install Flutter or update publish_github.bat.
    exit /b 1
)

:: Verify node is available
where node >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Node.js not found at %NODE_DIR%. Install Node.js or update publish_github.bat.
    exit /b 1
)

:: Verify gh CLI is available (required for GitHub releases)
where gh >nul 2>&1
if errorlevel 1 (
    echo [ERROR] GitHub CLI (gh) not found on PATH.
    echo         Install from: https://cli.github.com/
    echo         Then run: gh auth login
    exit /b 1
)

:: --- Run the publisher ------------------------------------------------------
python "%~dp0tool\publish_github.py" %*
set "PUBLISH_RESULT=%ERRORLEVEL%"
if not "%PUBLISH_RESULT%"=="0" (
    echo.
    echo Publishing stopped with error code %PUBLISH_RESULT%. See the error above.
    pause
) else if "%~1"=="--dry-run" (
    echo.
    echo Dry run completed successfully. Press any key to close.
    pause
) else if "%~1"=="" (
    echo.
    echo Publish completed successfully.
    pause
)
exit /b %PUBLISH_RESULT%
