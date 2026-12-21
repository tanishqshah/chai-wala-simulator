# Chai Wala Simulator (3D)

A 3D Indian street-corner **Chai Wala Simulator** built in **Godot 4.8** (Vulkan `Forward+`), where you grow a roadside chai tapri into a full brick-and-teak Indian Chai Cafe.

## Features
- **First-Person & 5 Switchable Camera POVs** (`V` / `F1`–`F5` + scroll wheel zoom): First-Person, 3P Over-the-Shoulder, 3P Full Body, Top-Down Tycoon (with automatic roof cutaway), and Front Selfie.
- **5 Selectable Indian Chai Wala Characters**: *Raju*, *Meera Didi*, *Chacha Harish*, *Sardar Baljeet*, and *Kabir* — each with unique gameplay perks and a live 3D studio turntable preview.
- **Hands-On Chai Brewing & Street Food**:
  - Manual ingredient prep (Water Tap, Milk Fridge, Spice Shelf) → Gas Stove Patila → **Hold-to-Pour Cutting Chai** mini-game.
  - Cutting Chai, Adrak, Elaichi, Masala, No-Sugar, Kulhad clay cups, plus Parle-G, Samosas, Bun Maska, Mumbai Vada Pav, Indori Poha, and deep-fried Pakoras in an iron Kadhai.
  - Brass Serving Tray (carry up to 4 items), dirty glass washing at the sink, and Red LPG Gas Cylinder refills.
- **Walkable Kirana Store & Supply Crates**: Walk next door to *Raju's Kirana & Dairy* (or press `M`), order supplies onto the Delivery Pallet, and manually restock your Milk Fridge & shelves.
- **Locked Space Expansions & Staff**: Unlock 3 physically barricaded wings (*Seating Patio & Snack Wing*, *Extended Kitchen & Storage*, *Full Chai Cafe Lounge*), 20 upgrades, 5 wall paint themes, dynamic menu pricing, Diwali/Holi/IPL/Monsoon events, VIP Regulars, and 3 hireable 3D staff (*Chotu*, *Ramesh Bhaiya*, *Sunita*).
- **Vulkan `Forward+` Realism**: 44 PBR albedo/normal/roughness maps & Indian signage textures, SSAO contact shadows, soft directional shadows, 2× MSAA, sculpted organic 3D characters, animated Bajaj RE auto-rickshaws, vintage scooter, branching neem trees, and Steam integration (`GodotSteam` bridge + 15 achievements).

## Running & Building
- **Play directly**: Run `play.bat` or open `project.godot` in **Godot 4.8+**.
- **Automated validation**: Run `Godot_v4.8-stable_win64_console.exe --path . -- --validate`.
- **Windows / Steam export**: See [STEAM_RELEASE_GUIDE.md](STEAM_RELEASE_GUIDE.md) and `build_windows.bat`.
