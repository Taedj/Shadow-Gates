@echo off
setlocal
title Shadow Gates - Local Asset Production Studio
cd /d "%~dp0"
echo Starting Shadow Gates Local Asset Production Studio (free, offline)...
python "tool\asset_studio\server.py"
pause
