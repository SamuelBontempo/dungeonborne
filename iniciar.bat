@echo off
cd /d "%~dp0"
start "Atualizar do GitHub" cmd /c atualizar.bat
"%USERPROFILE%\.rokit\bin\rojo.exe" serve
pause
