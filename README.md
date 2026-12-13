# PHANTOM PROTOCOL

A third-person cyberpunk stealth action campaign built in **Godot 4.8** (`GL Compatibility`, `1280×720`) for the Starfield Labs Ultimate AI Game Hackathon.

## Campaign Overview
**Year 2089.** NEXUS Corporation secretly operates **Project AEGIS**, a neural intelligence program designed to predict and manipulate human decisions. Play as **PHANTOM** across three connected missions:
1. **GHOST IN THE GRID** — Infiltrate Sector-04 and steal the NEXUS Data Core.
2. **DEAD SIGNAL** — Escape the locked-down underground research facility (security adapts to your Mission 1 outcome).
3. **THE NEXUS TOWER** — Infiltrate Corporate HQ and choose one of three endings: *GHOST PROTOCOL*, *SYSTEM COLLAPSE*, or *THE NEW ORDER*.

## Controls
- **WASD**: Move | **Mouse**: Camera Orbit
- **Shift**: Sprint | **Ctrl / C**: Crouch | **Space**: Jump
- **E**: Interact (Hack Terminal / Stealth Takedown / Power Panel / Talk to NPC)
- **Q**: Throw Distraction Decoy | **F**: EMP Pulse
- **Esc**: Pause Menu | **Tab**: Skip Dialogue / Cinematics

## Running from Godot 4.8
```powershell
& "C:\Users\HP\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe" --path "d:\PHANTOM PROTOCOL"
```

## Exporting Windows Release Build
1. Open the project in Godot 4.8.
2. Go to **Editor → Manage Export Templates** and install **4.8.stable** templates.
3. Run **Project → Export → Windows Desktop** to generate `build/PHANTOM_PROTOCOL.exe` and `build/PHANTOM_PROTOCOL.pck`, then copy them into `release/`.

## System Requirements
- **Tested Hardware**: Intel Core i3-1115G4, 12 GB RAM, Intel UHD Integrated Graphics, Windows 10/11 (64-bit)
- **Estimated Minimum**: Dual-core 64-bit CPU, 8 GB RAM, OpenGL 3.3 / GL Compatibility GPU, 1280×720 display
