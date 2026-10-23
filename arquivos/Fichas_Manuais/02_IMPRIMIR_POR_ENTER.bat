@echo off
chcp 65001 >nul
title Fichas manuais - Uma ficha por ENTER
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Fichas-Manuais.ps1" -Modo Enter
echo.
pause
