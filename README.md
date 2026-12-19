# COM Zombies 2 — Godot 4.7.2 Port

A native Godot reimplementation of the Unity project [COM-Zombies-2-Overhauled](https://github.com/ShadowOsmium/COM-Zombies-2-Overhauled).

## Target
- Godot 4.7.2
- GDScript
- 3D desktop gameplay prototype (keyboard and mouse)
- Original enemy, normal-wave and weapon tuning XML are preserved under `data/` and parsed at runtime
- COM2 Easy 1 player/grave/nest spawn markers are extracted from the original Unity scene
- Procedural COM2 Easy 1 landmarks now render the grave, all ten nest markers, perimeter collision walls and additional concrete cover (geometry is a clearly marked placeholder reconstruction, not imported Unity meshes)

## Current gameplay foundation
- Third-person over-the-shoulder camera with mouse look
- WASD movement and jump
- Held automatic fire, hitscan weapon, magazine and reload
- Enemy archetypes driven by the original `EnemyCfg.txt` tuning values
- Zombie, nurse, boomer and clown attack patterns (melee, ranged spit/throw, and suicide explosion)
- Original normal mission wave compositions from `EnemyWaveNormalCfg.txt`, including endless fallback entries
- Weapon shop imports source prices, display names, unlock days, magazine sizes, damage ratios, fire intervals and ammunition prices
- Cash rewards from kills; buy eligible weapons with B, equip owned weapons with 1–9, and buy reserve ammo with V
- MP5 magazine capacity, starting ammunition and fire interval are initialized from the original `WeaponCfg.txt`
- Increasing mission waves, enemy health/damage/reward scaling and HUD

## Controls
| Action | Input |
|---|---|
| Move | WASD |
| Look | Mouse |
| Fire | Hold left mouse button |
| Reload | R |
| Jump | Space |
| Buy next eligible weapon | B |
| Equip owned weapon slots | 1–9 |
| Buy reserve ammunition | V |
| Release mouse | Escape; click to recapture |

## Run
Open this repository in Godot 4.7.2 and run `res://scenes/main.tscn`.

## Headless data check
Run from a terminal with Godot 4.7.2 installed:

```sh
godot --headless --path . --script res://tests/test_enemy_catalog.gd
godot --headless --path . --script res://tests/test_weapon_catalog.gd
godot --headless --path . --script res://tests/test_game_runtime.gd
```

## Porting status
This is an incremental port, not a claim that every Unity feature has already been recreated. The source contains hundreds of gameplay scripts and Unity scenes. The current branch establishes the runtime foundation and converts enemy, normal-wave and weapon tuning data, plus spawn markers for the COM2 Easy 1 scene. Next work includes per-weapon upgrade progression, ammo pickups, player state/animation logic, mission objectives, boss-specific mechanics, accurate source-mesh map reconstruction, audio and asset migration.

## Conversion notes
Unity `.asset`, `.prefab`, `.unity`, `.anim` and `.mat` files are not directly loadable in Godot. Gameplay behavior is being reimplemented in GDScript; scene geometry, models, textures, animation and audio require separate conversion or replacement. The current arena and characters use procedural placeholder meshes.

## Attribution and licensing
The source repository includes an MIT license. The original enemy and wave configuration files were ported from that repository. See [LICENSE](LICENSE). Third-party Call of Mini Zombies 2 art, audio, names and other game assets may have separate rights and are not included in this prototype.
