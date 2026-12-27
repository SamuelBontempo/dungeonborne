@echo off
cd /d "%~dp0"
:loop
git pull --ff-only --quiet
timeout /t 15 /nobreak >nul
goto loop
