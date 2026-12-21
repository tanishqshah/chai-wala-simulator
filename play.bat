@echo off
cd /d "%~dp0"
set "GODOT=C:\Users\Hp\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64.exe"
if exist "%GODOT%" (
  start "" "%GODOT%" --path .
) else (
  godot --path .
)
