# COM Zombies 2 — Godot 4.7.2 Port

This repository contains the first native Godot migration slice for the Unity project [COM-Zombies-2-Overhauled](https://github.com/ShadowOsmium/COM-Zombies-2-Overhauled).

## Engine
- **Target:** Godot 4.7.2
- **Language:** GDScript
- **Renderer:** GL Compatibility

## Current playable migration slice
- Third-person character movement and camera look
- Source-derived weapon catalog scaffold (MP5, Winchester 1200, M16, XM-1014, AK-47, Gatling and FN2000) in `scripts/weapon_catalog.gd`
- Hitscan rifle foundation with magazine, reserve ammo and reload
- Zombie chase/attack AI and damage/death handling
- Wave spawning, kill tracking and basic HUD
- Greybox arena generated at runtime (no imported Unity binaries)

## Controls
| Action | Control |
|---|---|
| Move | WASD |
| Aim | Mouse |
| Fire | Left mouse button |
| Reload | R |
| Jump | Space |
| Release cursor | Escape |

## Open the project
1. Install Godot 4.7.2.
2. Import this repository's project.godot.
3. Run scenes/main.tscn (or press F6/F5 in the editor).

## Migration status
This is a **first playable foundation, not a complete 1:1 conversion**. The source project contains thousands of Unity assets and hundreds of C# scripts. Unity scenes, prefabs, animation controllers, shaders, mobile SDK integrations, multiplayer, progression, mission variants and boss logic still need dedicated conversion and testing. Unity asset files are not directly executable in Godot.

See MIGRATION_NOTES.md for the porting map and next steps.

## Source attribution and license
The source repository identifies its code under the MIT License. This initial Godot implementation is a migration scaffold based on documented gameplay concepts and inspected architecture. The upstream license notice is retained in LICENSE; original game art, audio and other third-party content must be checked separately before redistribution.

Upstream: https://github.com/ShadowOsmium/COM-Zombies-2-Overhauled
