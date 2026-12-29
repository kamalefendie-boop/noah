@echo off
rem Proba arki "Srok" (#566): svoi sohraneniya, obychnuyu igru ne trogaet
cd /d "%~dp0"
set "GODOT=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
  echo STOP: net Godot: %GODOT%
  pause
  exit /b 1
)
start "" /wait "%GODOT%" --headless --path . --import
if errorlevel 1 (
  echo STOP: oshibka importa
  pause
  exit /b 1
)
start "" "%GODOT%" --path . -- --draft
