@echo off
cd /d "%~dp0"
if not exist build mkdir build
set "GODOT=C:\Users\Hp\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64_console.exe"
echo Exporting Chai Wala Simulator 3D for Windows (x86_64)...
"%GODOT%" --headless --path . --export-release "Windows Desktop" "build\ChaiWalaSimulator.exe"
if %ERRORLEVEL% NEQ 0 (
  echo.
  echo Export failed! Make sure Godot 4.8 Export Templates are installed:
  echo Open Godot Editor -> Editor -> Manage Export Templates -> Download and Install.
  pause
  exit /b 1
)
echo.
echo Build succeeded: build\ChaiWalaSimulator.exe
pause
