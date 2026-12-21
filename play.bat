@echo off
setlocal enabledelayedexpansion
cd /d "%~dp0"

set "GODOT="
set "GODOT_CONSOLE="

REM 1. Check PATH first
for %%G in (godot.exe godot4.exe Godot_v4.8-stable_win64.exe) do (
  if not defined GODOT (
    for /f "delims=" %%P in ('where %%G 2^>nul') do set "GODOT=%%P"
  )
)

REM 2. Check Windows WinGet installation folder (works for any Windows username)
if not defined GODOT (
  for /r "%LOCALAPPDATA%\Microsoft\WinGet\Packages" %%F in (Godot_v4.*_win64.exe) do (
    if not defined GODOT set "GODOT=%%F"
  )
)
for /r "%LOCALAPPDATA%\Microsoft\WinGet\Packages" %%F in (Godot_v4.*_win64_console.exe) do (
  if not defined GODOT_CONSOLE set "GODOT_CONSOLE=%%F"
)

REM 3. Check Scoop / Program Files fallback
if not defined GODOT (
  if exist "%USERPROFILE%\scoop\shims\godot.exe" set "GODOT=%USERPROFILE%\scoop\shims\godot.exe"
)
if not defined GODOT (
  for /r "C:\Program Files" %%F in (Godot_v4.*_win64.exe) do (
    if not defined GODOT set "GODOT=%%F"
  )
)

if not defined GODOT (
  echo.
  echo Godot 4.8 was not found on this PC.
  echo Install it in one command via WinGet:
  echo   winget install GodotEngine.GodotEngine
  echo Or download from: https://godotengine.org/download
  echo.
  pause
  exit /b 1
)

if not defined GODOT_CONSOLE set "GODOT_CONSOLE=%GODOT%"

REM 4. First-time clone setup: import PBR textures into .godot/ cache before launching
if not exist ".godot\imported" (
  echo First run detected - importing textures and assets into Godot...
  "%GODOT_CONSOLE%" --headless --editor --quit --path .
)

echo Launching Chai Wala Simulator 3D...
start "" "%GODOT%" --path .
