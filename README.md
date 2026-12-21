# Chai Wala Simulator (3D)

A 3D Indian street-corner **Chai Wala Simulator** built in **Godot 4.8** (Vulkan `Forward+`), where you grow a roadside chai tapri into a full brick-and-teak Indian Chai Cafe.

## Quick Start (Clone & Play)

### Prerequisites
- **[Godot Engine 4.8+](https://godotengine.org/download)** (Standard / GDScript edition — no .NET required)
  - On Windows, you can install it in one command:
    ```powershell
    winget install GodotEngine.GodotEngine
    ```

### Clone & Run
```bash
git clone https://github.com/tanishqshah/chai-wala-simulator.git
cd chai-wala-simulator
```

- **Windows**: Double-click `play.bat` (or run `.\play.bat` in terminal). It auto-detects Godot, imports textures on first run, and launches the game.
- **macOS / Linux**: Run `chmod +x play.sh && ./play.sh`.
- **Godot Editor**: Open `project.godot` in Godot 4.8+ and press **F5**.

> **Note on older GPUs / laptops**: If your GPU does not support Vulkan `Forward+`, launch with `--rendering-method gl_compatibility` or switch Graphics to **Low / Medium** in the in-game Settings menu.

## Controls
- **`W A S D`**: Walk (`Shift` to sprint) | **Mouse**: Look around
- **`E` / Left-Click**: Interact (brew tea, pour chai, serve customers, wash dishes, buy supplies, unlock rooms)
- **`V` or `F1`–`F5`**: Switch between 5 POVs (First-Person, 3P Over-the-Shoulder, 3P Full Body, Top-Down Tycoon, Front Selfie) | **Mouse Scroll**: Zoom
- **`M`**: Kirana Store | **`U`**: Upgrades | **`B`**: Shop Themes, Name & Menu Pricing | **`C`**: Swap Character | **`Esc`**: Pause / Settings

## Features
- **5 Selectable Indian Chai Wala Characters**: *Raju*, *Meera Didi*, *Chacha Harish*, *Sardar Baljeet*, and *Kabir* — each with unique perks and a 3D studio turntable preview.
- **Hands-On Chai Brewing & Street Food**: Water Tap, Milk Fridge, Spice Shelf → Gas Stove Patila → **Hold-to-Pour Cutting Chai** mini-game; Cutting, Adrak, Elaichi, Masala, No-Sugar, Kulhad cups, Parle-G, Samosas, Bun Maska, Mumbai Vada Pav, Indori Poha, and Pakora Kadhai deep-frying.
- **Walkable Kirana Store, Brass Serving Tray & Dishwashing**: Order supply crates to your Delivery Pallet, stock your glass-door Milk Fridge & shelves, refill the Red LPG Gas Cylinder, carry 4 orders on a Brass Tray, and wash dirty glasses at the sink.
- **Locked Space Expansions & Staff**: Unlock 3 physically barricaded zones (*Seating Patio & Snack Wing*, *Extended Kitchen & Storage*, *Full Chai Cafe Lounge*), 20 upgrades, 5 wall paint themes, Diwali/Holi/IPL/Monsoon events, VIP Regulars, and 3 hireable animated 3D staff (*Chotu*, *Ramesh Bhaiya*, *Sunita*).
- **Vulkan `Forward+` Realism**: 44 PBR albedo/normal/roughness & Indian signage textures, SSAO contact shadows, soft directional shadows, 2× MSAA, sculpted organic 3D characters, Bajaj RE auto-rickshaws, vintage scooter, branching neem trees, and Steam integration (`GodotSteam` bridge + 15 achievements).

## Automated Validation & Steam Export
- **Run automated 10-test suite**: `godot --path . -- --validate`
- **Build standalone Windows `.exe`**: Run `build_windows.bat` (see [STEAM_RELEASE_GUIDE.md](STEAM_RELEASE_GUIDE.md) for Steamworks upload instructions).
