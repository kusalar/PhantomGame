# PHANTOM PROTOCOL — Competition Submission & Release Package

## 1. Official Game Description & Synopsis
**Year 2089.** Megacorporations control the world's digital infrastructure, and **NEXUS Corporation** secretly operates **Project AEGIS**—an advanced neural intelligence program designed to predict and manipulate human decisions. You are **PHANTOM**, an elite cyber-operative infiltrating NEXUS facilities across a connected three-mission stealth campaign to steal the NEXUS Data Core, survive an underground lockdown, and decide the fate of Project AEGIS at the top of NEXUS Tower.

## 2. Genre & Key Features
- **Genre**: Third-Person Cyberpunk Stealth Action
- **3-Mission Connected Campaign**: *GHOST IN THE GRID* → *DEAD SIGNAL* → *THE NEXUS TOWER*
- **7+ State Squad AI**: Vision cones, raycast LOS, signal-based noise hearing, enemy memory, repeat-hiding search prioritization, squad LKP radio sharing, flanking, and capped reinforcements
- **Interactive Hacking Minigame**: Randomized, guaranteed-solvable circuit-routing puzzles (`EASY` / `NORMAL` / `HARD`) unlocking doors and disabling cameras
- **Stealth & Tactical Tools**: Rear stealth takedowns, EMP pulse (`F`), throwable distraction decoys (`Q`), power control panels, hiding lockers, and 3 difficulty levels (`RECRUIT`, `OPERATIVE`, `NIGHTMARE`)
- **Branching Consequences & 3 Endings**: *GHOST PROTOCOL*, *SYSTEM COLLAPSE*, and *THE NEW ORDER*

## 3. Controls
- **WASD**: Move | **Mouse**: Camera Orbit
- **Shift**: Sprint | **Ctrl / C**: Crouch | **Space**: Jump
- **E**: Interact (Hack Terminal / Stealth Takedown / Power Panel / Talk to NPC)
- **Q**: Throw Distraction Decoy | **F**: EMP Pulse
- **Esc**: Pause Menu | **Tab**: Skip Dialogue / Cinematics

## 4. Target System Requirements
- **OS**: Windows 10 / 11 (64-bit)
- **CPU**: Intel Core i3-1115G4 or equivalent
- **RAM**: 8 GB minimum (12 GB tested)
- **GPU**: Intel UHD Integrated Graphics (OpenGL / GL Compatibility)
- **Resolution**: 1280 × 720

## 5. Development Technology & Licenses
- **Engine**: Godot 4.8 (`GL Compatibility` renderer, Jolt Physics, GDScript)
- **3D Models, Shaders & UI**: Original procedural meshes, `StandardMaterial3D`, and custom 2D shaders
- **Audio**: 14 original synthesized `.wav` files in `assets/sounds/` (CC0 / Self-Authored)

## 6. Screenshot Capture Checklist
1. Main Menu with animated cyberpunk grid & Mission Select
2. Mission 1 (*GHOST IN THE GRID*): PHANTOM crouched behind cover watching guard vision cones
3. Hacking Minigame: Active circuit-routing puzzle with glowing cyan signal path
4. Mission 2 (*DEAD SIGNAL*): Emergency-red underground research facility & `PowerPanel`
5. Mission 3 (*THE NEXUS TOWER*): Cool-cyan corporate atrium & `CentralCoreTerminal` choice

## 7. 60–90 Second Gameplay Trailer Storyboard
- **0:00–0:12**: Title card (*YEAR 2089 // PROJECT AEGIS*) + Mission 1 alley infiltration pan
- **0:12–0:28**: Stealth crouch, decoy throw (`Q`), rear takedown (`E`), and EMP pulse (`F`)
- **0:28–0:44**: Circuit-routing hacking minigame solving and unlocking the security gate
- **0:44–0:60**: Mission 2 emergency-red lockdown escape + guard squad investigation
- **0:60–0:78**: Mission 3 NEXUS Tower atrium + `CentralCoreTerminal` final choice + *PHANTOM PROTOCOL* logo

## 8. Repeatable Manual FPS & Performance Testing Procedure
1. Launch `Godot_v4.8-stable_win64.exe --path "D:\PHANTOM PROTOCOL"` at `1280×720`.
2. Open **Editor → Monitor** (or enable FPS printout) and play each mission for 60 seconds:
   - Record **Average FPS**, **Lowest FPS**, and **Static Memory** in Mission 1, Mission 2, and Mission 3.
3. Verify `GL Compatibility` is active and `multi_bounce_occlusion` is disabled in `project.godot`.
