@echo off
rem Ta ista instalacia bez okna (vsetko naraz, vypis v konzole).
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0install-pzs.ps1"
echo.
pause
