# Migration notes

## Source architecture inspected
The Unity source is a Unity 2017.4.40f1 project. Relevant systems include:
- CharacterMotor: movement intent, grounded/jump state and directional speed handling.
- AssaultRifleController: automatic rifle fire, recoil/sight offset, ray-based hit detection and weapon animation hooks.
- CoMZ2.EnemyState: state factory covering idle, patrol, catching, shooting, injured, frozen, dead and boss-specific states.
- EnemyIdleState, EnemyPatrolState, EnemyAttackState, EnemyDeadState: state entry/exit and per-frame enemy behavior.
- GameDefine: shared game limits, save identifiers and mission tags.

## Godot mapping
| Unity | Godot port |
|---|---|
| CharacterMotor / CharacterController | CharacterBody3D |
| Physics.RaycastAll | PhysicsDirectSpaceState3D.intersect_ray |
| Animation / AnimationUtil | AnimationPlayer / AnimationTree |
| NavMeshAgent | NavigationAgent3D |
| Enemy state classes | Node/script state machine or AnimationTree |
| Prefabs | PackedScene |
| ScriptableObject configs | custom Resource classes |
| PlayerPrefs / save manager | ConfigFile or JSON under user:// |
| Unity UI | Control scene tree |
| Unity audio | AudioStreamPlayer3D |


## Weapon data extraction (2026-12-20)
Inspected upstream `Assets/Resources/config/WeaponCfg.txt`, `WeaponConfig.cs`, and `WeaponData.cs`. Added `scripts/weapon_catalog.gd` as a first-pass data translation for MP5, Winchester 1200, M16, XM-1014, AK-47, Gatling and FN2000, including fire interval, magazine, reserve ammo, spread/pellet count and unlock-day fields.

Important: the catalog is currently a data scaffold and is **not yet connected to player firing, weapon switching, shop ownership, or persistent upgrades**. Damage values for this initial pass are provisional interpretations of upstream `dmgRatio` and must be checked against the original damage calculation before claiming numerical parity. The upstream 1.4.1 changelog also contains balance changes that may supersede the base config.

## Work remaining
1. Convert the original player rig, weapon models and animation clips to glTF/GLB where licensing and source formats permit.
2. Implement weapon definitions, per-weapon fire cadence, recoil, spread, reload animation and hit effects.
3. Port the complete enemy state machine, special enemy types and boss phases.
4. Convert mission/day progression, endless mode balancing, rewards, shops, upgrades, character skills and save migration.
5. Rebuild menus/HUD and accessibility/input options for desktop and touch.
6. Replace the greybox arena with converted environments and collision/navigation data.
7. Replace placeholder meshes/materials with verified original assets; re-author unsupported shaders.
8. Test in the exact Godot 4.7.2 editor and export templates on Windows and Android.

## Important limitations
- The GitHub connector can read text source but cannot retrieve binary assets as file bytes.
- This initial commit intentionally does not copy Unity Library, imported cache, serialized scenes or third-party SDK binaries.
- The first playable slice is a systems prototype and is not a completed conversion.
