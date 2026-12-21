@echo off
setlocal enabledelayedexpansion
cd /d "%~dp0"
if not exist build mkdir build

set "GODOT="
for /r "%LOCALAPPDATA%\Microsoft\WinGet\Packages" %%F in (Godot_v4.*_win64_console.exe) do (
  if not defined GODOT set "GODOT=%%F"
)
if not defined GODOT (
  for %%G in (godot.exe godot4.exe) do (
    if not defined GODOT (
      for /f "delims=" %%P in ('where %%G 2^>nul') do set "GODOT=%%P"
    )
  )
)

if not defined GODOT (
  echo Godot 4 console binary not found. Install via: winget install GodotEngine.GodotEngine
  pause
  exit /b 1
)

if not exist ".godot\imported" (
  echo Importing textures before export...
  "%GODOT%" --headless --editor --quit --path .
)

echo Exporting Chai Wala Simulator 3D for Windows (x86_64)...
"%GODOT%" --headless --path . --export-release "Windows Desktop" "build\ChaiWalaSimulator.exe"
if %ERRORLEVEL% NEQ 0 (
  echo.
  echo Export failed! Make sure Godot 4.8 Export Templates are installed:
  echo Open Godot Editor -^> Editor -^> Manage Export Templates -^> Download and Install.
  pause
  exit /b 1
)
echo.
echo Build succeeded: build\ChaiWalaSimulator.exe
pause
