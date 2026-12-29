@echo off
title Hantel-Helfer
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Hantel.ps1" %*
pause
