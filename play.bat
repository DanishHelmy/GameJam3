@echo off
set "GODOT=C:\Users\Asus\godot_engine\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
  echo Godot not found at %GODOT%
  pause
  exit /b 1
)
"%GODOT%" --path "%~dp0."
if errorlevel 1 pause
