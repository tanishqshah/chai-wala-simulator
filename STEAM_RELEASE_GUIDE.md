# Chai Wala Simulator 3D — Steam Release & Customization Guide

## 1. Exporting the Standalone Windows `.exe`
This project already includes a ready-to-use `export_presets.cfg` with **Embed PCK = true** (so your entire game exports into a single clean `ChaiWalaSimulator.exe`).

1. Open `project.godot` in Godot 4.8 Editor.
2. Go to **Editor → Manage Export Templates → Download and Install** (one-time download).
3. Double-click `build_windows.bat` (or go to **Project → Export → Windows Desktop → Export Project**).
4. Your standalone executable is created at `build/ChaiWalaSimulator.exe`.

---

## 2. Connecting Real Steamworks Achievements (GodotSteam)
`scripts/steam_bridge.gd` is already wired to automatically detect `GodotSteam` when installed and sync all 15 achievements with Steam!

1. Download the **GodotSteam GDExtension** for Godot 4.8 (Windows 64-bit) from the Godot Asset Library or GodotSteam releases and extract `addons/godotsteam/` into `chai-wala/addons/`.
2. Place `steam_appid.txt` containing your Steam App ID (or `480` for Spacewar testing) beside `ChaiWalaSimulator.exe`.
3. In Steamworks Partner Dashboard → **Stats & Achievements**, create these 15 Achievement API Names:
   - `ACH_FIRST_CHAI`
   - `ACH_PERFECT_POUR_5`
   - `ACH_WASH_15`
   - `ACH_CRATES_5`
   - `ACH_FIRST_EXPAND`
   - `ACH_FULL_CAFE`
   - `ACH_STREAK_5`
   - `ACH_MONSOON_CHEF`
   - `ACH_PAKORA_MASTER`
   - `ACH_VIP_SERVED`
   - `ACH_FULL_TEAM`
   - `ACH_DECORATED`
   - `ACH_HYGIENE_PASS`
   - `ACH_RICH_5000`
   - `ACH_RATING_48`

---

## 3. Swapping In Custom Blender / `.glb` 3D Models
`scripts/models_3d.gd` automatically checks `res://assets/models/<name>.glb` before falling back to sculpted lathe-revolved geometry.
- Create folder `assets/models/`.
- Drop a custom `.glb` (for example `assets/models/kettle.glb`), re-open Godot to import, and it automatically replaces the procedural mesh!

---

## 4. Steam Direct Store Page Checklist
- Pay the $100 Steam Direct App Fee in your Steamworks Partner account.
- Prepare graphical store capsules:
  - Header Capsule: `920 × 430`
  - Small Capsule: `462 × 174`
  - Main Capsule: `1232 × 706`
  - Library Hero: `3840 × 1240` + Logo PNG
  - Minimum 5× `1920 × 1080` 16:9 gameplay screenshots (use **F5 Front Selfie** & **F4 Top-Down Tycoon** POVs!)
- Upload your `build/` folder via **SteamPipe (`steamcmd`)**.
- Publish your "Coming Soon" page at least **14 days** before launch.
