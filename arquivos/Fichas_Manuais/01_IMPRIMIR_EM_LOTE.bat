@echo off
chcp 65001 >nul
title Fichas manuais - Impressao em lote
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Fichas-Manuais.ps1" -Modo Lote
echo.
pause
