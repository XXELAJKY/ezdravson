@echo off
rem Skompiluje PZS-Instalator.exe (potrebny Inno Setup 7 - https://jrsoftware.org/isdl.php)
cd /d "%~dp0"
set "ISCC=%ProgramFiles(x86)%\Inno Setup 7\ISCC.exe"
if not exist "%ISCC%" set "ISCC=%ProgramFiles%\Inno Setup 7\ISCC.exe"
if not exist "%ISCC%" set "ISCC=%LocalAppData%\Programs\Inno Setup 7\ISCC.exe"
if not exist "%ISCC%" ( echo Inno Setup 7 nie je nainstalovany. & pause & exit /b 1 )
"%ISCC%" PZS-Instalator.iss
echo.
echo Vysledok (nazov obsahuje datum zostavenia):
dir /b "%~dp0Output\PZS-Instalator-*.exe"
pause
