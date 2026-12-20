# COM Zombies 2 — Godot 4.7.2 Port

A native Godot reimplementation of the Unity project [COM-Zombies-2-Overhauled](https://github.com/ShadowOsmium/COM-Zombies-2-Overhauled).

## Target
- Godot 4.7.2
- GDScript
- 3D desktop gameplay prototype (keyboard and mouse)
- Original enemy, normal-wave, weapon, avatar, skill, main-quest and side-quest tuning XML are preserved under `data/` and parsed by dedicated catalogs
- COM2 Easy 1, COM2 ZERO 1, COM2 NORMAL 1/2/3, Junkyard, Depot, Church and both Lab Boss scenes' spawn anchors are extracted from the Unity scene hierarchy, including player, grave, zombie nests and mission NPC/home markers
- COM2 Easy 1, COM2 ZERO 1, COM2 NORMAL 1/2/3, Junkyard, Depot, Church and Lab Boss 01/02 maps use source transform anchors with procedural collision blockouts; Junkyard includes 17 nests and 110 selected prop anchors; Depot includes 16 nests and 11 container/building anchors; Church includes 22 nests and 108 graveyard/structure anchors; COM2 ZERO 1 includes 6 nests, rescue/player/home anchors and a two-level sewage-yard blockout; COM2 NORMAL 1 and 2 include 6 nests each and sewer/channel blockouts; COM2 NORMAL 3 includes 8 nests and an elevated northern platform with an access ramp; Lab Boss 01/02 include 11/10 nests and dedicated player/boss spawn anchors. Dimensions remain approximations rather than imported Unity mesh bounds

## Current gameplay foundation
- Third-person over-the-shoulder camera with mouse look
- WASD movement and jump
- Held automatic fire, hitscan and special weapon attacks, magazine management and reload
- Enemy archetypes driven by the original `EnemyCfg.txt` tuning values, with raycast-based obstacle steering during pursuit
- Zombie, nurse, boomer and clown attack patterns (melee, ranged spit/throw, and suicide explosion)
- Original normal mission and campaign boss-wave and daily challenge compositions from `EnemyWaveNormalCfg.txt`, `EnemyWaveBossCfg.txt` and `EnemyWaveDailyCfg.txt`, including endless fallback entries
- Weapon shop imports source prices, display names, unlock days, magazine sizes, damage ratios, fire intervals and ammunition prices
- Original five avatar definitions and five avatar skills are imported with level caps, base/max HP, speed, damage, armor, skill cooldown/lifetime/damage/range, unlock values, combo bonuses and avatar battle-count progression; catalog data is validated by a dedicated headless test
- Cash rewards from kills; buy eligible weapons with B, equip owned weapons with 1–9, and buy reserve ammo with V
- MP5 magazine capacity, starting ammunition and fire interval are initialized from the original `WeaponCfg.txt`
- Original weapon `ComboBase` gains on successful hits, with source 10/20/30 thresholds, 40-point cap, base/FAST/STRONG/SUPERMAN decay rates, retained highest tier until the meter empties, and three imported damage/fire-rate buffs; combo tier and meter are shown in the HUD
- Increasing mission waves, enemy health/damage/reward scaling and HUD
- Boss wave milestones and first-pass FatCook, Halloween, Haoke, Shark and Wrestler mechanics
- All ten original main-quest milestones imported; boss missions use their matching source campaign boss-wave compositions alongside the quest boss, while rescue objectives run in the wave loop
- Source side-quest schedule (35 orders), spare side-quest pool (50 orders), and HP/damage difficulty tiers imported into a dedicated catalog parser; the standalone side-quest runner supports the source objective categories with placeholder supply props and first-pass rewards
- Rescue NPC interaction, survivor-follow behavior and extraction objective
- Campaign completion cash and configured weapon unlock rewards
- Procedural weapon silhouettes rebuild when equipping rifles and shotguns
- RPG, M32, PGM and IonCannon use moving projectile attacks; explosive weapons use source-configured blast radii
- Laser uses a piercing beam, while IceGun freezes multiple enemies in its forward cone using the source-configured duration
- Automatic save/restore for wave, kills, cash, health, owned weapons, ammo inventories and completed campaign milestones

## Controls
| Action | Input |
|---|---|
| Move | WASD |
| Look | Mouse |
| Fire | Hold left mouse button |
| Avatar skill | F (uses the selected character's configured skill and cooldown) |
| Combo buffs | Build combo by landing hits; Fast / Strong / Super unlock at 10 / 20 / 30 points |
| Upgrade avatar skill | U (spends cash; saves level per character) |
| Upgrade avatar level | L (also raises HP and damage levels) |
| Upgrade HP / damage / armor | H / J / K (cash-funded, per-character) |
| Reload | R |
| Jump | Space |
| Buy next eligible weapon | B |
| Equip owned weapon slots | 1–9 |
| Buy reserve ammunition | V |
| Release mouse | Escape; click to recapture |
| Rescue / extract | E |

## Run
Open this repository in Godot 4.7.2 and run `res://scenes/main.tscn`. Choose one of the five imported character stat profiles at launch with `--avatar=Human`, `--avatar=Mike`, `--avatar=Cowboy`, `--avatar=Swat` or `--avatar=Doctor`. The runtime applies imported avatar progression curves. Press L to purchase an avatar level (raising HP and damage levels as in the source logic); H, J and K purchase HP, damage and armor levels independently. U upgrades the character skill, and F activates it. Avatar and skill levels are saved per character. HP, damage, armor and avatar-level prices use formulas from the source AvatarData.cs; skill pricing remains an inferred curve. Original animations, VFX and audio are not fully reproduced.

The imported Daily Challenge data can be played as a standalone single-challenge run from a terminal:

```sh
godot --path . -- --mode=daily --daily-level=1
```

Play an imported side-quest entry (1–35), or choose an entry from the 50-entry spare pool with `--side-quest-spare`:

```sh
godot --path . -- --mode=side-quest --side-quest-level=1
godot --path . -- --mode=side-quest --side-quest-level=30
godot --path . -- --mode=side-quest --side-quest-level=50 --side-quest-spare
```

Side-quest mode currently implements clear-area (mode 1), timed survival (mode 2), supply recovery (mode 3), survivor rescue/extraction (mode 4), boss elimination (mode 5), and clear-area handling for main-mission entries (mode 8). Supply recovery uses a temporary crate placeholder; rewards and survival duration are first-pass approximations, not the original online side-quest economy or scaling.

Select the additional source arenas directly for standalone wave play:

```sh
godot --path . -- --map=easy2
godot --path . -- --map=easy3
godot --path . -- --map=hard1
godot --path . -- --map=kill1
godot --path . -- --map=kill2
godot --path . -- --map=kill3
godot --path . -- --map=kill4
godot --path . -- --map=kill5
godot --path . -- --map=kill6
godot --path . -- --map=labdefend1
godot --path . -- --map=labdefend2
godot --path . -- --map=labkill1
godot --path . -- --map=labkill2
godot --path . -- --map=labkill3
godot --path . -- --map=street
godot --path . -- --map=tutorial
```

Choose a level from 1 to 26 with `--daily-level`. This mode loads that source-configured daily wave and ends when its enemies are defeated; it is a first-pass standalone mode, not the original daily rotation, reward or online-service flow.

## Headless data check
Run from a terminal with Godot 4.7.2 installed:

```sh
godot --headless --path . --script res://tests/test_enemy_catalog.gd
godot --headless --path . --script res://tests/test_weapon_catalog.gd
godot --headless --path . --script res://tests/test_avatar_catalog.gd
godot --headless --path . --script res://tests/test_quest_catalog.gd
godot --headless --path . --script res://tests/test_side_quest_catalog.gd
godot --headless --path . --script res://tests/test_game_runtime.gd
```

## Porting status

See the [authoritative port progress tracker](docs/PORT_PROGRESS.md) for verified workstream status, asset-conversion counts, blockers and the next implementation steps.
This remains an incremental reimplementation, not a feature-complete recreation of every Unity mode. Enemy, normal-wave, campaign boss-wave, daily challenge, endless boss-wave, weapon, avatar, skill, main-quest and side-quest configuration is imported; core endless-wave combat, first-pass boss abilities, rescue/boss campaign objectives, weapon purchases/rewards and persistent progress are implemented. The COM2 Easy 1 map is the default gameplay arena, and COM2 ZERO 1, COM2 NORMAL 1/2/3, Junkyard, Depot, Church and Lab Boss 01/02 are loaded for their campaign missions (COM2 ZERO 1 level 2; COM2 NORMAL 1 level 9, NORMAL 2 level 14, NORMAL 3 level 19; Junkyard levels 3 and 20; Depot level 6; Church level 12; Lab Boss 02 level 25 and Lab Boss 01 level 35). All nine distinct Unity scenes referenced by the ten main-quest milestones now have procedural blockouts. COM2 EASY 2, COM2 EASY 3, COM2 HARD 1 and COM2 KILL 1–6, Lab Defend 01/02, Lab Kill 01/02/03 the Street city arena and GameTutorial scene are also available as standalone wave arenas via `--map=kill1` through `--map=kill6`, `--map=labdefend1`, `--map=labdefend2` and `--map=labkill1` through `--map=labkill3`; other non-quest Unity scenes and optional game-mode maps remain unconverted. Rescue interaction and several boss abilities are functional first-pass approximations, not exact reproductions of the Unity mission controllers and animation timelines.

## Conversion notes
Unity `.asset`, `.prefab`, `.unity`, `.anim` and `.mat` files are not directly loadable in Godot. Gameplay behavior is being reimplemented in GDScript; scene geometry, models, textures, animation and audio require separate conversion or replacement. The current map structures, survivor and weapon models use procedural placeholder meshes. Original character models, source map meshes, animation clips, textures, effects and audio have not yet been converted.

## Attribution and licensing
The source repository includes an MIT license. The original enemy and wave configuration files were ported from that repository. See [LICENSE](LICENSE). Third-party Call of Mini Zombies 2 art, audio, names and other game assets may have separate rights and are not included in this prototype.

## Special-enemy parity work

The Godot port now includes source-driven behavior and regression coverage for:

- **Wrestler:** Bellow/Wind timing, Rush charge, jump preparation and trajectory, landing recovery, half-health phase, and radius-based Rush trigger hits.
- **Halloween:** WindSword's three-projectile spread and animation event, replication timing, summoned minion lifetime, minion WindSword, and boss-relative minion health scaling.
- **Crow:** Rush speed, travel duration, hit radius, and re-enable delay.
- **Clown:** separate melee and special ranges, ballistic special projectile, and blast radius.
- **Nurse:** ballistic spit attack and the timed vomit-skill animation sequence.

Godot headless regression tests cover these behaviors and run in the Godot 4.7.2 headless checks workflow. Animation and particle presentation that depends on original Unity assets remains subject to Godot-side visual reconstruction; gameplay timing and damage behavior are tested separately.
