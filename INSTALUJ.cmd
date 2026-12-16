@echo off
rem Otvori okno instalatora PZS (Krok 1 SafeNet, Krok 2 certifikaty). Dvojklik, NEspustat ako spravca.
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0PZS-Instalator.ps1"
