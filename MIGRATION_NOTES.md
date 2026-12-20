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

## Current port status

The Godot project now contains a playable systems port with source-derived configuration, weapon progression, enemy combat and boss skills, campaign/daily/endless/side-quest loops, NPC rescue/resource objectives, save data, imported audio and title-screen art. This is still a **partial conversion**, not a completed asset-and-animation port.

The latest Godot 4.7.2 headless CI run completed all 35 validation steps successfully:
- [CI run 50613010063](https://github.com/Nicozero/unamed-zombie/actions/runs/50613010063)
- It covers project import, title screen, Unity GUID registry, player/enemy audio, enemy and boss behavior, pickup drops and collection, source zombie melee animation-event timing, projectiles, NPC missions/navigation, avatar skills, progression, quests, weapons, side quests, and a gameplay-scene smoke test.
- This validates the tested Linux headless path; it does not validate Windows/Android exports or actual-device performance.

### Remaining conversion work

1. **Character and weapon assets:** convert Unity's serialized `.asset` meshes, skeletons, prefabs, and animation clips into Godot-compatible skinned GLB scenes. The source repository has no FBX/OBJ/GLB model files; its mesh data is stored in Unity YAML `.asset` files. The current enemy/player/weapon visuals are still procedural placeholders.
2. **Animation-driven behavior:** replace timer approximations with imported/re-authored player and enemy animation state machines, animation events, hit reactions, deaths, chainsaw special state, boss transitions, and weapon reload/fire-ready clips.
3. **Environment conversion:** replace the procedural greybox map builders with converted environment geometry, original materials/lightmaps, collision meshes, props, destructibles, and baked navigation for every supported map.
4. **Visual effects and presentation:** convert original blood, ice, break-apart, weapon muzzle/impact, boss-skill, UI, camera-shake, and screen-damage effects. Some effects currently use procedural stand-ins.
5. **Complete player-facing UI:** rebuild the original main menu, mission selection, character/weapon shops, upgrade screens, pause/result screens, HUD details, touch controls, and accessibility/input options. The current title screen and gameplay HUD are only a subset.
6. **Remaining gameplay parity:** finish unported special interactions and edge cases, including the chainsaw weapon path (not present in the imported active WeaponCfg table), destructible wood boxes, remaining mission/reward exceptions, and co-op/network PlayerID damage accounting.
7. **Release validation:** test exports and input/audio/performance on Windows and Android with the Godot 4.7.2 export templates, then perform full mission playthroughs and save migration checks.

### Asset-import boundary

The import workflow copies supported Unity textures and audio and builds a GUID manifest. It audits Unity `.prefab`, `.mat`, `.anim`, `.controller`, and `.asset` references, but does not automatically convert those serialized Unity objects into Godot scenes or animations. Passing headless CI therefore must not be described as completing the visual conversion.

## Enemy cash reward parity audit (2026-12-20)

The Unity source reward path is confirmed:
- `EnemyData` calculates `loot_cash = (int)(enemy_standard_reward * config.reward_ratio)`.
- `EnemyController.OnDead` awards that value through `GameSceneController.LootCash`.
- `LootCash` increments both the mission cash total and the persistent player cash balance.
- For main missions, `ResetMissionDifficulty` rescales the standard reward using the configured mission reward and the standard-enemy reward total. For daily/side missions it applies the configured daily/side reward ratio.
- The baseline side reward is calculated from `StandardMonster` parameters (`paraA`, `paraB`, `paraC`, `paraK`) and the day level; the total also depends on the configured standard-enemy count.

The current Godot implementation is **not yet equivalent**: `ZombieEnemy.setup` derives reward from `standard_dps * 2.0 * reward_ratio`, and applies an additional fixed boss multiplier. That couples cash to combat damage and does not reproduce the Unity reward configuration or mission-mode scaling.

Do not treat this as parity or silently tune it with guessed values. The source configuration values for `StandardMonster`, standard-enemy counts, mission reward ratios, and boss reward behavior must be brought into the Godot data layer first. Then calculate the standard reward per active mode/day, apply the enemy `reward_ratio`, and preserve Unity's integer truncation point. Also verify summoned-minion and boss reward rules against the complete Unity death path.

Implementation follow-up: the Godot catalog now parses the four `StandardMonster` parameters and `MissionMonsterReward` ratios. Standard enemies receive the side-mode baseline computed as `paraA * (dayLevel - paraB)^paraK + paraC`, multiplied by `ratioSide`; daily challenge spawns use the same baseline with `ratioDailyA`. `ZombieEnemy.setup` now multiplies that standard reward by the enemy `reward_ratio` and truncates to an integer, matching the verified Unity calculation. The old damage-derived reward and extra fixed 15x boss reward have been removed; boss payout now comes from the configured boss `reward_ratio`. Summoned minions with a configured zero reward therefore award zero cash.

Remaining reward parity gaps: crazy-daily selection (`ratioDailyB`), main-mission reward scaling from the mission difficulty tables, co-op reward scaling, and any special boss/death exclusions still need dedicated mode-by-mode verification. The Godot game currently uses the ordinary daily ratio for daily challenges because its mode model does not yet expose the original crazy-daily flag. The wave number is used as the side-mode day-level input in the current prototype. Exact Godot 4.7.2 editor/runtime validation remains outstanding; no engine execution is claimed.


## Crazy-daily enemy payout selection (2026-12-20)

Unity `ResetMissionDifficulty` applies `MissionMonsterReward.ratioDailyA` to ordinary daily missions and `ratioDailyB` when `GameData.is_crazy_daily` is true. The Godot daily-mode command now accepts `--crazy-daily`, and the enemy standard reward calculation selects the matching configured ratio. The flag is opt-in; ordinary daily mode remains on `ratioDailyA`.

This addresses only per-enemy cash payouts. It does not yet port the full daily mission selection/price/progression flow or mission-completion rewards. Main-mission reward scaling and co-op reward scaling remain separate gaps. Runtime validation under Godot 4.7.2 is still pending.

## Main-mission enemy reward scaling (2026-12-20)

Imported the original `MainQuestDifficultyCfg` table into `data/MainQuestDifficultyCfg.xml`. `EnemyCatalog` now parses its per-level `reward` values and the `StandardMonsterCount` curve already embedded in `EnemyCfg.xml`. For a main campaign mission with a matching difficulty row, the standard per-enemy payout is calculated as:

`main difficulty reward / configured standard enemy count × ratioSide`

This matches the algebra in Unity `GameSceneController.ResetMissionDifficulty`, which rescales the standard payout by `reward / enemy_standard_reward_total` before applying the mission reward ratio. The enemy's own `reward_ratio` and integer truncation are then applied by `ZombieEnemy.setup`.

The original main-mission code performs an exact dictionary lookup for `GameData.day_level` in `Main_Quest_Difficulty_Set`, rather than a nearest-lower-key fallback. The Godot helper now also requires an exact difficulty row and returns zero when it is missing or when no valid standard-enemy count exists. This is a source-derived implementation, but Godot 4.7.2 runtime validation and mission-by-mission comparison remain outstanding.

The `finishReward` field is exposed by the imported difficulty table for mission-selection reward previews. A source search found `GetMissionRewardCash` is called by `UIMapMissionPanelController.Show` to populate the map's reward preview; it is not called by the gameplay completion path. The Godot campaign therefore does not credit `finishReward` as extra cash when a boss or rescue mission completes.

## Side-quest completion reward and spawn parity correction (2026-12-20)

A follow-up audit found two prototype-only behaviors that were not supported by the inspected Unity reward path: side-quest completion granted a hardcoded `$500`, and side-quest rescue completion passed through the main-campaign `finishReward` calculation. Both were removed. The exact source side/daily completion reward formulas were subsequently located in `GameData.GetMissionRewardCash` and are implemented in the mission completion reward section below.

The standard-enemy reward selection is now shared by regular spawns and summoned minions. This prevents minions from silently falling back to the side reward in daily or main-campaign modes. Side-quest standard rewards now use the selected side-quest level rather than the mutable wave counter.

This correction was initially incomplete; the source `GameData.GetMissionRewardCash(...)` implementation and `MissionFinishReward` config have since been recovered and ported. See the mission completion reward section below. Godot 4.7.2 runtime validation remains outstanding.

## Standard weapon progression data import (2026-12-20)

Imported the original `StandardWeaponCfg` table and added catalog parsing for the standard weapon DPS, cash upgrade-price, and voucher upgrade-price curves. The source `WeaponData.ResetData` computes per-shot damage from `Standard_Weapon_Dps_Info[damage_level] * GetFrequencyWithLevel(damage_level) * config.damage_ratio`; the source config's DPS curve is now available through `WeaponCatalog.get_standard_weapon_dps(level)`. Price curves are also exposed for subsequent weapon upgrade work.

This is a data-layer step only. The current Godot player still uses a prototype hardcoded base damage and does not yet reproduce Unity's independent weapon damage/frequency/clip/range/stretch upgrade levels, currency types, or ammo purchase limits. Those gameplay behaviors must not be considered ported by this import. Godot 4.7.2 runtime validation remains outstanding.


## Weapon damage and fire-cadence formula integration (2026-12-20)

The player now consumes the imported StandardWeaponDps curve instead of the prototype's fixed 34-point damage constant. The Unity WeaponData.ResetData formula is reproduced for the current level-1 weapon state:

`damage_val = StandardWeaponDps[damage_level] × GetFrequencyWithLevel(damage_level) × damage_ratio`

The weapon frequency curve is interpolated from each weapon's source Frequency base and max values over its configured maximum level. The current fire cadence uses the independent frequency-level field, while damage uses the damage-level field, matching the source's separate progression tracks and its specific damage formula. Avatar damage scaling and combo scaling are applied after the catalog damage calculation.

This does not yet implement player-facing damage/frequency upgrades, persistence of those levels, or all weapon-property upgrade tracks. The port currently initializes these two weapon levels to 1. The exact Godot 4.7.2 runtime/editor check remains outstanding.


## Ammo inventory cap parity (2026-12-20)

The Unity WeaponData.BuyBulletShop path rejects a purchase when total ammunition plus the configured purchase amount would exceed 19,999. The Godot player now exposes the same capacity check, and the cash ammo-shop action checks capacity before charging the player. A full inventory therefore cannot consume cash for an ammo purchase that the source implementation would reject. The battle-ammo purchase path, its separate currency/price settings, and exact reload interruption/timing behavior are not yet ported.


## Weapon upgrade price curves (2026-12-20)

Added source-derived price calculation helpers for damage, firing-frequency, and magazine-capacity upgrades. They select the standard cash or voucher price curve according to each weapon's UpgradeCurrencyType, use the next upgrade level, and apply the weapon's upPriceRatio and track-specific upDamagePriceRatio, upFrequencyPriceRatio, or upClipPriceRatio. The helpers return zero at maximum level or for an unsupported track. Medicine damage and Shield clip special price formulas are now handled from the Ex configuration attributes; the current shipped WeaponCfg.xml does not contain these weapon types. These helpers are wired to per-weapon upgrade levels and the gameplay controls described below.


## Per-weapon upgrades (2026-12-20)

Added independent damage, frequency, and clip upgrade levels to each weapon's saved inventory record. Existing saves remain compatible: absent fields default to level 1. Damage upgrades recalculate source-derived shot damage, frequency upgrades recalculate the source frequency curve, and clip upgrades interpolate between the source Clip base/max values. The game now exposes O (damage), P (frequency), and C (clip) controls and charges the weapon's configured cash or voucher currency using the source-derived price helper. Voucher balances are persisted, but this port does not yet implement source voucher-earning flows; a new save therefore starts with zero vouchers unless a balance already exists. Currency type 3 (crystal) remains unsupported for weapon upgrades and is rejected rather than charged incorrectly. Medicine/Shield special price handling is implemented defensively for source-compatible configs. No Godot runtime/editor validation has been performed yet.


## Ammo purchase currencies and battle purchases (2026-12-20)

Imported the per-weapon shop and battle ammo currency types, battle ammo price, and battle ammo quantity ratio. V (shop) now charges the configured cash, voucher, or crystal balance and retains the source 19,999 total-ammo cap check before charging. N (battle) uses the battle-specific price/currency and multiplies the configured bullet quantity by battleButtleCountRatio; the Unity battle purchase path does not apply the shop's 19,999 capacity guard, so the port keeps that distinction. Cash, voucher, and crystal balances are persisted; voucher/crystal earning and purchase sources beyond these ammo/upgrade spends remain incomplete.


## Source XML battle ammo price spelling correction (2026-12-20)

The source WeaponCfg.xml uses the historical attribute spelling `bulletBalletPrice` (not `bulletBattletPrice`, despite the C# property name). The Godot parser now reads the exact XML attribute, preventing fallback prices from being silently used for battle ammo.


## Weapon range upgrades (2026-12-20)

Added the source range progression track: per-weapon range level is persisted, its price uses the standard cash/voucher curve and upRangePriceRatio, and the effective ray/targeting range interpolates from the WeaponCfg Range base to max over maxLevel. X upgrades the current weapon's range. The source stretch-level track is an accuracy/recoil mechanic, not a range upgrade. `WeaponData.ResetData` interpolates `stretchMaxRange` from its base to max value; `UpgradeStretchPrice` uses the standard cash/voucher curve and `upStretchPriceRatio`. `PlayerController` applies the interpolated value to the sight bead origin, while weapon controllers call `SightBead.Stretch(config.recoil)` and use `SightBead.GetFireOffset()` to perturb applicable shot rays. The Godot port now imports both stretch endpoints, the source recoil and standing sight offsets, persists the independent accuracy level, prices it with the source curve, and models recoil accumulation/recovery plus randomized screen-space aim offset. The upgraded stretch maximum caps recoil, matching the source `GameSceneController.SetSightBeadMaxStretch` wiring. The four-bead visual presentation is not yet represented. Z upgrades accuracy; X remains range. Do not conflate these tracks.


## Weapon purchase currency parity (2026-12-20)

The next-weapon purchase flow now reads each weapon's BuyCurrencyType and charges the matching cash, voucher, or crystal balance. The purchase flow chooses the lowest configured-price weapon among currently unlocked, unowned weapons that the player can afford in that weapon's own currency; if none are affordable, it reports the cheapest eligible weapon's required currency without deducting another balance. Ownership and the selected weapon are saved through the existing progression path. This is still a simplified keyboard purchase flow rather than the original shop UI.


## Weapon configuration regression checks (2026-12-20)

Extended `tests/test_weapon_catalog.gd` to verify the exact historical `bulletBalletPrice` XML spelling, battle ammo currency/quantity ratio, and source-derived damage/range upgrade price curves. These checks are part of the Godot 4.7.2 headless workflow; they have been added but have not yet been observed passing in CI.


## Accuracy and recoil progression (2026-12-20)

Imported `stretchMaxRange` base/max, `upStretchPriceRatio`, `stretchRange`, `stretchRangeRun`, and `Recoil` from the original weapon XML. Each weapon now saves an independent `stretch_level`; its upgrade price follows the same standard cash/voucher curve used by Unity `UpgradeStretchPrice`. The player interpolates the source stretch maximum by level, applies standing and running sight-origin offsets, and uses that maximum as the recoil cap, matching `GameSceneController.SetSightBeadMaxStretch`. Shot recoil accumulates after firing, recovers at 30 units/second, and applicable hitscan shots sample a randomized screen-space offset based on current sight displacement before the next recoil impulse. Z upgrades accuracy; X upgrades range. The four-bead visual UI remains unimplemented. The full Godot 4.7.2 headless CI suite passes on commit `127ceb7`.


## Side and daily mission reward previews (2026-12-20)

Imported `MissionFinishReward` cash ratios from `EnemyCfg.xml`. The source `GameData.GetMissionRewardCash` computes its baseline from the raw side-enemy standard reward multiplied by `GetStandaryEnemyCount(day_level)` (without applying the `MissionMonsterReward.ratioSide` enemy-kill multiplier). Side preview cash is `int(ratioSide * total / 1.5)` through day 35, then `int(total) * 2` above day 35, `* 3` above day 55, and `* 4` above day 85. The source results-panel call passes selector `2` for ordinary daily challenges and selector `1` for crazy daily challenges; `GetMissionRewardCash` maps selector 2 to `ratioDailyB` and selector 1 to `ratioDailyA`. Therefore daily preview cash uses `ratioDailyB` for ordinary daily challenges and `ratioDailyA` for crazy daily challenges, even though per-enemy daily payouts use the opposite A/B mapping from `ResetMissionDifficulty`.

The source `UIMapMissionPanelController.Show` calls `GetMissionRewardCash` to display these amounts on the map mission-selection panel. It does not itself credit the player's cash balance. The Godot catalog exposes these formulas for a future mission-selection reward preview, but side/daily completion and campaign completion do not add them to cash. Per-enemy `LootCash` remains the actual gameplay cash award and is persisted from daily/side runs without overwriting regular campaign progression. `tests/test_enemy_catalog.gd` covers the configured ratios and threshold branches. The full Godot 4.7.2 headless CI suite passes on commit `127ceb7`.


## Reload ammo transfer parity (2026-12-20)

Unity `PlayerController.WeaponReload` calls `WeaponData.Reload()` before entering the reload animation state. `WeaponData.Reload` immediately transfers up to the full clip capacity from the reserve total; it does not load shotguns one shell at a time. The Godot player now performs the same immediate transfer for every weapon, then blocks firing during 85% of its configured reload duration to reflect the source `IsReloading` animation threshold. The transfer is extracted into `_transfer_reload_ammo()` and covered by `tests/test_weapon_progression.gd`. Weapon-specific reload animations, RPG animation-lock checks, and avatar reload-speed animation scaling remain unimplemented. The full Godot 4.7.2 headless CI suite passes on commit `127ceb7`.


## Avatar reload speed and RPG firing lock (2026-12-20)

The original `AvatarData.ResetData` assigns `reload_speed_val` directly from each avatar's `reloadRatio`, and `WeaponController.ResetReloadAniSpeed` applies that value to the reload animation speed. The Godot reload duration now divides the configured base duration by the selected avatar's `reloadRatio`; it retains the source 85% animation-progress threshold for the reload state. The source `RPGController` starts a one-second shooting-animation lock after firing, and `PlayerController.CanStartReload` rejects reload while that lock is active or while the prior reload animation is below its 85% completion threshold. The Godot player now models the one-second RPG lock and rejects duplicate/ineligible reload requests. Regression checks cover avatar reload scaling, the RPG lock, and repeated reload rejection. The full Godot 4.7.2 headless CI suite passes on commit `127ceb7`.


## Boss stat ratios and Boomer self-destruction (2026-12-20)

The original `EnemyData.InitData` computes enemy health, damage, movement speed, and cash from the shared mission baselines multiplied by each enemy's `hpRatio`, `damRatio`, `walkSpeed`, and `rewardRatio`. It does not apply a second generic boss multiplier. Godot now keeps boss identity for boss behavior/visuals but uses only those imported source values. The original `BoomerController.CheckHit` calls `OnBoom` and enters its dead state without calling `EnemyController.OnDead`; therefore a Boomer that self-destructs does not run player-kill cash/drop/kill bookkeeping. Godot now distinguishes player-caused kills from self-destruction in the death signal, only crediting kill count and cash for the former. Regression checks cover boss ratios and Boomer self-destruction. The full Godot 4.7.2 headless CI suite passes on commit `127ceb7`.


## Boomer movement and kill-source bookkeeping (2026-12-20)

`BoomerController.RandomRunAnimation` chooses between its normal run animation and a speed-up variant; the latter sets navigation speed to `move_speed * speedUpRatio`. Godot now makes the same one-time 50/50 selection for Boomer archetypes using the imported `speedUpRatio`. The source `EnemyController.OnDead` requires a `PlayerController` attacker before it registers a player kill or calls `LootCash`; Boomer self-destruction uses `OnBoom` instead, and charmed/enemy attackers likewise are not player kills. The Godot death signal now carries a player-kill flag, and gameplay only increments player kills, grants cash, and shows the cash popup when that flag is true. Tests cover boss source ratios, Boomer's two movement speeds, self-destruction, and zombie-on-zombie kills. The full Godot 4.7.2 headless CI suite passes on commit `127ceb7`.


## Boomer explosion targeting (2026-12-20)

The original `BoomerController.CheckHit` applies explosion damage to every eligible target inside `explodeRange`, rather than only the Boomer's current target. Normal Boomers hit player-side targets; enchanted Boomers hit nearby ordinary enemies and exclude other enchanted enemies. Godot now queries the corresponding player/zombie groups, applies damage to every in-range target, and uses a physics ray to respect blocking geometry when a 3D world is available. The original normal-Boomer loop also calls `OnHit` on NPC and Guardian Force objects. Guardian Force `OnHit`/`OnDead` are empty, but `FollowerController` and `WorkerController` override NPC `OnHit` and reduce `NPCData.cur_hp`. Godot now imports `NPCCfg` follower/worker speed and HP ratios, gives the rescue follower source-scaled health and movement, registers it in the NPC group, and lets normal Boomer blasts damage it. Regression coverage verifies NPC-first targeting for Hostage enemies and normal Boomer NPC damage, in addition to enchanted/charmed target-set differences, explosion radius, and obstruction checks.


## Boss half-health phase versus summon skills (2026-12-20)

A closer source audit found that `BossHalfHpState` only plays the half-health animation/effect and returns to idle. FatCook's `SummonTimerBoomer` is a separate animation event, while Halloween's `OnReplicationCast` summons minions during its replication skill. Crossing 50% health alone therefore does not summon minions. Godot keeps `trigger_boss_summon()` as the shared dispatch entry point, but normal gameplay now invokes it from timer-driven emulation of the source animation events: FatCook Skill02 at 0.7667 seconds and Halloween replication at 50% of its one-second clip. The original visual clips and animation playback remain unimported; the gameplay event timings and minion requests are implemented and tested separately.


## Runtime validation and boss summon dispatch (2026-12-20)

The Godot 4.7.2 headless workflow passes end-to-end, including source catalog tests, combo progression, campaign tests, weapon configuration and progression, side-quest tests, and the gameplay runtime smoke test. Runtime coverage verifies all four FatCook/Halloween summon variants and confirms that the boss summon signal creates and registers the requested minion nodes. Normal gameplay emulates the source animation-event timestamps in the state logic and dispatches through `trigger_boss_summon()`; actual Unity clip playback and imported event tracks remain unimplemented.


## NPC combat and hostage priority (2026-12-20)

The source `EnemyController.FindTargetPlayer` selects the nearest NPC first for `EnemyAttackPriority.Hostage`, falling back to players only when no NPC is available. All 27 imported enemy configs currently specify `Hostage`. The port imports that field, refreshes zombie target selection, and targets the NPC group before the player group. Source `NPCCfg` follower and worker values are imported through `NpcCatalog`; the rescue follower uses the source 1.8 movement speed and twice the selected avatar's max-health capacity, follows at the source stop-distance threshold, and accepts damage. Its movement now runs in `_physics_process`, uses ray obstruction checks to steer along a blocking surface, and uses `move_and_slide` so collision geometry prevents it from walking through walls. This is an obstacle-avoidance approximation, not yet Unity NavMesh parity. The normal Boomer blast includes NPCs, matching `BoomerController.CheckHit`. Tests verify catalog values, Hostage target priority, NPC damage, and follower detouring around a blocking wall.


## Rescue follower obstacle steering and Unity navigation audit (2026-12-20)

The rescue follower no longer teleports along a straight vector in `_process`. It now receives its target from the game loop and performs movement in `_physics_process`. A ray from the follower to its target detects an intervening obstacle; the follower selects a clear tangent direction along the obstacle and moves with `CharacterBody3D.move_and_slide`, retaining the source 1.8 speed and squared stop-distance threshold of 2. A dedicated headless test places a blocking wall between follower and target and verifies that the follower reaches around it without penetrating the wall.

The Unity `ControllerNavPath` source was inspected. It updates its `NavMeshAgent` destination every 0.25 seconds when the agent is enabled and on the NavMesh, disables automatic off-mesh traversal, and contains custom jump traversal with a 2-unit jump height. The Unity repository contains per-scene binary `NavMesh.asset` files for the campaign maps, including COM2_ZERO_1, COM2_EASY_1, Junkyard, Depot, Church, and the lab arenas. These binary Unity navigation assets have not yet been decoded or converted into Godot `NavigationMesh` resources. Therefore the current tangent steering does not reproduce global path routing, navigation around multiple connected obstacles, or off-mesh jumps. Those remain explicit navigation parity tasks.

Godot 4.7.2 CI passes on commit `f70b9ca8fc7d9bcd37a8ce15aaf5e4b7eb1be06c`, including the new NPC obstacle-steering test and the full gameplay runtime smoke test. Workflow: https://github.com/Nicozero/unamed-zombie/actions/runs/50566699974.


## Resource-recovery side quest and worker NPC (2026-12-20)

The source side-quest mode mapping identifies mode 3 as Npc_Resources (recover supplies), not a one-time supply-cache pickup. The old cache interaction has been replaced with the source worker loop. EnemyWaveNpcCfg.txt is imported as data/EnemyWaveNpcCfg.xml; the Godot catalog preserves all 28 WaveNpc entries, the level-threshold selection rules (including both level-9999 endless entries), and the source 3-second line / 4-second wave intervals.

The worker uses the imported NPCCfg values (speed 3.2 and HP ratio 2), picks up at the resource anchor, returns at half speed while carrying, and delivers two resources before the mission completes. It is registered in the NPC target group and can be killed by Hostage-priority enemies. Resource-wave spawning uses the source enemy type/count/spawn entries, a 0.3-second per-enemy interval, a 3-second delay between spawn lines, and an eight-enemy active cap. The resource spawner starts after the source 1-second startup delay, then selects waves continuously: each enemy spawns at 0.3-second intervals, each spawn line is followed by the 3-second line interval, and each full wave is followed by the 4-second wave interval. This loop continues independently of whether earlier enemies are cleared, while pausing new spawns whenever eight enemies are alive.

Unity scene anchors were extracted from the source Npc_Res_Spawn, Npc_Res_Resource, and Npc_Res_Home tags and added to the Godot map data for all four maps used by resource side quests: Church, Depot, Junkyard, and COM2_KILL_3. Tests verify all twelve anchor positions, source wave selection, worker stats, resource delivery, objective completion, and the integrated Church resource side quest. The resource worker currently uses the same collision-aware steering approximation as the rescue follower; exact Unity NavMesh routing and off-mesh jump traversal remain outstanding, especially for elevated routes such as the Depot drop-off.

The full Godot 4.7.2 CI suite passes on commit 9ea5f50788562b376bd2e13c767cbee2cc4b41df. Workflow: https://github.com/Nicozero/unamed-zombie/actions/runs/50567542051.


## Runtime navigation bake and NavigationAgent path following (2026-12-20)

The port now creates a Godot NavigationRegion3D for each active gameplay map before wave spawning. RuntimeNavigationBuilder parses the map's layer-1 static collision geometry into NavigationMeshSourceGeometryData3D and bakes a navigation mesh with an NPC-sized agent radius/height. RescueFollower owns a NavigationAgent3D and refreshes its target every 0.25 seconds, matching the Unity ControllerNavPath destination update cadence. When a usable path is present it follows the agent's next waypoint with CharacterBody3D movement and floor gravity; when a path is not yet available it falls back to collision-aware tangent steering. The runtime test confirms the Church map bake produces polygons and that the resource worker can query a route from its spawn to the supply pickup.

This is a Godot-side navigation bake from the converted collision blockout, not a direct conversion of Unity's binary NavMesh.asset data. Exact Unity navmesh topology, custom off-mesh jump traversal (source jump height 2), and complete route parity on all map elevations remain outstanding. The resource-route integration test verifies that each of the four maps has connected worker-spawn-to-pickup and pickup-to-home paths, with every anchor snapping to the baked navigation surface within 1 world unit.

The full Godot 4.7.2 CI suite passes on commit 5030c6ee116ca3b41c0e71e7c6dbfc2286e50e97. Workflow: https://github.com/Nicozero/unamed-zombie/actions/runs/50567923696.


Enemy movement on NPC-enabled maps now uses the same NavigationAgent3D route when a baked region is available, refreshing its destination at the source 0.25-second cadence and retaining the obstacle-ray steering fallback when no path is available. The runtime test also verifies that an enemy obtains a path on the baked Church map. Runtime baking is requested on every active gameplay map, so enemy and NPC agents can use navigation on any map where the converted collision blockout produces a usable mesh.


## Navigation bake coverage expanded to all active maps (2026-12-20)

RuntimeNavigationBuilder is now invoked when each gameplay wave starts, not only when a rescue/resource NPC is created. This makes NavigationAgent pathfinding available to enemies on ordinary campaign, daily, side-quest, and standalone maps whenever their imported collision geometry produces a usable mesh. The existing full Godot 4.7.2 suite passes after this change on commit b1726556b6fb1bcfa572eff51267e1cc1c21fa40. Workflow: https://github.com/Nicozero/unamed-zombie/actions/runs/50568151593.


## Depot elevated resource route geometry (2026-12-20)

The Depot resource-home anchor is elevated. The original map's six terrace meshes (terrace_01 through terrace_06) were therefore imported from the Unity Mesh assets, including vertex and triangle-index data, and added to the Godot Depot map builder. Their rendered mesh uses the imported triangles; a convex collision hull is used for stable static collision and navigation baking. The resource-route test now validates both path segments and anchor-to-navmesh snap distances (maximum 1 unit) on Church, Depot, Junkyard, and COM2_KILL_3. The Depot elevated drop-off is now connected in the baked navigation path test.

The full Godot 4.7.2 suite passes on commit b12abe50aa1777bb3db0c666583e2b3ac73a8043. Workflow: https://github.com/Nicozero/unamed-zombie/actions/runs/50568770599.


The gameplay smoke test now also advances the live Church resource worker for 60 physics frames and verifies that its distance to the supply pickup decreases while following the baked NavigationAgent path. The full Godot 4.7.2 CI suite passes on commit 0b6fe174b5ffa989abb18fd4a468c755753dbc92. Workflow: https://github.com/Nicozero/unamed-zombie/actions/runs/50568946061.


The resource spawner was corrected to mirror the source controller's continuous coroutine loop rather than waiting for the previous wave to be cleared. It uses the first selected wave after the one-second startup delay, chooses another random wave after each 4-second wave interval, waits 0.3 seconds after each enemy spawn plus the 3-second line interval, and enforces the eight-enemy cap by retrying after one second. The live Church smoke test verifies that the worker advances along its baked path while the first resource wave begins. Full Godot 4.7.2 CI passes on commit 6d6d1d00500ac46acf27b8cc29b267b6f804210b. Workflow: https://github.com/Nicozero/unamed-zombie/actions/runs/50569209834.


## Boss summon animation event timing (2026-12-20)

FatCook's source Skill02 animation clip calls SummonTimerBoomer at 0.7667 seconds. The summon state is selected only after the half-health phase and when the source `CouldEnterMiantuanState` gate is met: target distance is greater than `comboViewRange` and at most `miantuanViewRange` (10–12 units normal, 15–20 elite). Both summon and Miantuan states disable the shared `enable_miantuanAttack` flag; `Dologic` restores it only after `CDMiantuan` (12 seconds normal, 10 elite). Godot now uses the same shared cooldown and resets it on summon-state entry, preventing repeated summons after an incorrect short delay. The animation-event timer emits the normal/elite BoomerTimer summon request at the source event time (8 normal or 12 elite).

Halloween's Zombie_Hook_Demon_Attack02_01 clip is also 1.0 second; HalloweenReplicationState calls OnReplicationCast at 50 percent. The port dispatches normal/elite HalloweenSub summons at 0.5 seconds (2 normal or 3 elite) and reads the source replicationCDTime from EnemyCfg (25 seconds normal, 30 seconds elite). These are timer-driven event dispatches; the full Unity boss animation clips and visual animation playback are not yet imported. FatCook's subsequent Skill03 miantuan-throw event is also ported: 1.4 seconds into Skill03 it emits three Miantuan projectiles, matching the source 10-unit speed, 4-second lifetime, and 180-second player movement lock. The projectiles raycast against the player and map collision while ignoring other enemies and NPCs. The full visual Unity boss animation clips are still not imported; the event timings are reproduced with timers.

A dedicated Godot 4.7.2 test verifies the normal and elite summon types/counts, FatCook's exact event timing/range gate, Halloween's 50-percent event, and both replication cooldown values. Full CI passes on commit 08972b14812fdd6045a0f6f02a232ae72a111f13. Workflow: https://github.com/Nicozero/unamed-zombie/actions/runs/50569657177.


The gameplay smoke test validates the imported Church, Depot, Junkyard, and COM2_KILL_3 worker routes, and the boss animation test covers the Miantuan follow-up projectile event and player movement lock. Full Godot 4.7.2 CI passes on commit 79bf2e3b37af0851a38a06e7c69eefda998bea0c. Workflow: https://github.com/Nicozero/unamed-zombie/actions/runs/50570852894.


The Miantuan projectile now has a dedicated headless collision test: it travels toward a player body, ray-detects the hit, applies the 180-second movement lock, and despawns. The full Godot 4.7.2 CI suite passes on commit 19d867cf9957690d541eea5931f539a8e147cdea. Workflow: https://github.com/Nicozero/unamed-zombie/actions/runs/50570948500.


## Avatar skill damage parity correction (2026-12-20)

A source audit of `SkillData.ResetData` and the five `SkillController` implementations found two combat discrepancies in the first Godot skill pass. Unity computes skill damage as `baseDamage * damagePara^(level - 1)`, rather than linearly interpolating the displayed base/max values. It also computes Whirlwind's damage per pulse as `damage_val / life_time * frequency_val`; at level 1 this is 11.25 damage per pulse (90 / 4 * 0.5), not 90. The Godot skill stat resolver now applies the source exponential curve to damage and linear level interpolation to the other skill stats. Whirlwind uses the source per-pulse formula. Skill damage is no longer multiplied by the avatar's weapon-damage multiplier, because the source skill controllers pass the configured SkillData damage directly to enemy hit handling. Tests cover level-1 and level-20 Whirlwind/Grenade damage and the level-1 Whirlwind pulse amount.


## Enchant targeting and permanent conversion (2026-12-20)

The source Doctor skill is not a nearest-target radius charm. `DoctorController.EnchantFire` raycasts along the player's aim, converts up to two eligible enemies, and the ordered whitelist in `GameConfig.Skill_Enchant_Monster_List` unlocks one additional enemy type per skill level (the first two at level 1). The Godot implementation now uses the same 12-entry source whitelist and level gate, checks visibility along the camera aim ray, selects at most two aimed targets, and permanently charms them. Bosses and enemy types outside the unlocked whitelist are excluded. The permanent charm path has no automatic timeout, matching `EnemyController.EnchantMonster`; the existing timed charm method remains available for other gameplay effects. Catalog tests verify the level-1 and max-level whitelist boundaries.


## Baseball Robot projectile parity (2026-12-20)

The source `BaseballRobotController` fires a real projectile at the nearest uncharmed enemy with line of sight, checks/reacquires its target at 0.1-second intervals, and uses projectile speed 35 and lifetime 5 seconds. Its per-baseball damage is `skill_damage / skill_lifetime * skill_frequency`, not the full skill damage on every firing interval. The Godot turret now emits ray-tested baseball projectiles with those source speed/lifetime values, source per-shot damage, a 0.1-second target refresh, nearest-visible-enemy selection, and the configured firing interval. A dedicated headless test validates the source damage calculation and actual projectile collision against an enemy body.



Follow-up: the source `BaseballProjectile` calls enemy `OnHit` with the owning `PlayerController` as the attacker. Godot now passes the player owner separately from the turret collision-exclusion reference, so the victim's hate table and player-kill accounting identify the actual owner rather than the temporary turret node. The Baseball Robot projectile regression test checks this attribution.

## Scarecrow guardian lifecycle and taunt parity (2026-12-20)

The source Scarecrow guardian has no timed lifetime. It taunts nearby non-enchanted enemies on birth and every `frequency_val` seconds, remains attackable until its imported HP is depleted, then removes its hate targets and explodes for the skill's configured damage within a fixed 5-unit radius with line-of-sight checks. The Godot decoy no longer expires after five seconds or uses a temporary taunt. It now persists until destroyed, applies persistent guardian taunts, and deals the configured death burst. Zombie target handling restores its previous target when the decoy is destroyed. A headless test checks taunt acquisition, persistent guardian state, and death-burst damage.


## Swat skill grenade ballistic flight and blast (2026-12-20)

The source `SwatController.SpawnGrenade` launches the skill grenade with 12 units/second horizontal speed and a calculated upward velocity so its nominal flight covers 10 horizontal units under Unity gravity. The source grenade is a ballistic projectile and detonates on collision; its blast applies the full skill damage to each living, non-enchanted enemy inside the configured radius when line of sight is clear. The Godot skill no longer tweens a marker to a fixed point and applies an immediate radius hit. It now launches a gravity-driven projectile, ray-tests collision, and performs a full-damage line-of-sight blast. A dedicated headless test checks the actual enemy collision and splash damage.


## Crazy Daily source wave and two-loop completion (2026-12-20)

The Unity daily controller selects a separate `EnemyWaveCrazyDailyCfg` when Crazy Daily is enabled and repeats its complete wave list twice. The Godot port previously reused ordinary daily compositions and ended after one clear. The separate 26-level Crazy Daily configuration is now imported and selected through the daily wave catalog. Crazy Daily tracks two complete assaults, resets the spawn cursor for the second pass, and only awards completion after both assaults are cleared. Tests verify all 26 crazy waves and the level-1 elite composition/count.


The daily spawner also now respects the source IntervalCfg values: 1 second between individual spawns, 1 second between normal daily spawn groups, and 3 seconds between Crazy Daily groups. Both modes enforce the source 12-live-enemy cap, pausing for 2 seconds while full. The imported wave and line interval values are covered by the catalog test.

Crazy Daily's second assault now starts after the source CrazyDaily wave interval (1 second), rather than using the generic 3-second intermission.


## Cleaner side-quest spawn scaling (2026-12-20)

Source `CleanerMissionController` uses the normal wave table but scales each spawn entry independently with `ceil(count * clamp(0.2 + dayLevel / 300, 0.3, 0.4))`. It caps live enemies at 8, spawns each enemy every 0.2 seconds, and waits half the normal line interval between spawn entries. Side-quest mode 1 now uses that scaled wave instead of the unscaled campaign wave, applies the 8-enemy cap and source cadence, and imports the normal wave/line intervals. Tests validate the normal interval values and level-1 scaled counts.


## Boss mission spawn order and repeating support waves (2026-12-20)

Source `BossMissionController` creates the boss first, then spawns its configured support wave while the boss remains alive. Support spawning pauses at 8 live enemies, uses 0.3-second per-enemy cadence, 8-second line gaps, and repeats the support wave after the 3-second wave interval until the boss dies. The Godot port now prepends the boss at the map's boss spawn, applies those cap/cadence values, repeats its imported support wave, and cancels future support spawns when the boss is defeated. Boss interval values are imported and tested.


## Time Alive side-quest objective and wave loop (2026-12-20)

Source `TimeAliveMissionController` sets mission time to 60 seconds plus 10 seconds per 15 levels, requires `20 + floor(level / 2)` player kills, and reduces per-enemy spawn delay from 1.0 seconds to a 0.3-second floor as level rises. It continuously chooses the normal wave composition, waits the configured line/wave intervals, and caps live enemies at 16. Side-quest mode 2 now uses those parameters, waits the source 4.5-second objective intro, repeats the normal wave while the timer is active, tracks player-attributed kills, and fails if the kill target is missed when time expires. Tests cover level 1, 15, and 50 parameter boundaries.


## Endless enemy wave tiers (2026-12-20)

The source `EndlessMissionController` uses a separate `EnemyWaveEndlessCfg`, not the normal-wave 9999 fallback. The Godot data set now imports all 15 configured Endless tiers (day 30 through 100), their grave spawn types, and the 6-second wave / 1-second line intervals. `EnemyCatalog.get_endless_wave(day)` selects the nearest configured tier at or above the requested day, falling back to the highest lower tier beyond the final entry. Tests cover the day-30 composition and day-31 next-tier selection.


## Endless survival mode loop (2026-12-20)

An optional `--mode=endless` entry point now uses the imported Endless wave tiers. It starts at day 30, advances five day-levels every 45 seconds, scales the non-boss live-enemy cap from 12 by four per tier, and scales the normal spawn interval by `max(0.02, 0.75 * 0.9^tierIndex)`. Each spawn randomly selects one configured enemy entry from the selected day tier. Exact boss-day entries spawn each unique boss type once, three seconds apart, and Endless bosses receive the source 2.5x HP multiplier while remaining outside the normal-enemy cap. Tests cover day-30/day-35 cap and spawn-rate values. Loot/drop parity and exact Endless UI presentation remain outstanding.


## Haoke rock projectile and summon skill (2026-12-20)

The source `HaokeController.CheckHit` launches a ballistic rock at speed 12, using the target-centroid distance to calculate its upward velocity, with a 2-unit blast radius and damage scaled by `summonDmgRatio`. Haoke can enter the summon state within `summonRange` when outside normal attack range and with clear line of sight; it uses `summonCDTime`. The Godot boss now follows those range/cooldown gates and emits a rock projectile at the attack event. The projectile uses the source ballistic trajectory and applies its blast damage to the player and NPCs with line-of-sight checks. A headless test validates direct collision and splash damage. The tank state now uses the source jump impulse, rush-speed ratio, 2-second movement window, and tank damage ratio; exact animation event timing remains approximate.


## Shark missile, dive, and rush parity (2026-12-20)

Shark bosses now prioritize the source dive skill, then homing missile, then rush. Dive uses imported range/cooldown/speed/time/damage values and applies its radius damage at the end of the submerged charge. Missile uses the source 20-unit speed, 5-second active lifetime, 720-degree-per-second homing turn, and imported missile damage ratio; it damages player/NPC collisions and ignores enemy bodies. Rush now uses the per-variant imported speed, range/minimum range, cooldown, and damage ratio. A headless test verifies the homing missile's player collision and damage.


## Shark and Haoke state parity follow-up (2026-12-20)

A direct comparison with `SharkDiveState`, `SharkRushState`, `HaokeRushState`, `HaokeTankState`, and their controllers produced several corrections:

- Boss skill cooldowns tick in the main physics path before target-null and frozen-state early returns, matching the source `Dologic` update. Regression coverage exercises the real frozen/no-target path for Haoke and Shark.
- Shark rush now captures the source `rush_target`, follows the navigation agent toward that position, and ends on source arrival distance (less than 1 unit) or the two-second safety timeout. The source two-second rest phase is retained.
- Shark's rush and dive area damage now includes the Scarecrow `GuardianForce` target group as well as players, NPCs, and enchanted enemies.
- Shark missile collision now uses a 0.3-unit spherical sweep and a 0.4-unit overlap check for the locked target, rather than a zero-width ray. Its effective lifetime is capped at the source `SharkProjectile.maxLifetime` of five seconds; the controller's `life = 10` assignment does not override that class-level maximum.
- The Scarecrow decoy is registered as a GuardianForce so boss area attacks can interact with it.

Godot 4.7.2 CI passes on commit `fd8923a8ab89b45295a1a8b22e9193119ad3bac0`, including the full 28-step validation workflow: https://github.com/Nicozero/unamed-zombie/actions/runs/50589299545.

The original Unity models, textures, animation clips, VFX and audio are still not imported. The destination currently remains a systems/gameplay prototype with procedural placeholder meshes; visual asset conversion is a separate outstanding stage.


## Normal Zombie melee target parity (2026-12-20)

The Unity `ZombieController.CheckHit` animation event checks the attack collider against every relevant target collider, rather than applying damage only to the currently selected target. The Godot implementation now resolves the melee impact against all nearby visible targets in the corresponding source groups:

- Normal zombies can hit overlapping players, NPCs, and GuardianForce entities.
- Charmed zombies route melee damage to uncharmed enemies in `Enemy_Set`, excluding other charmed enemies.
- The overlap approximation uses a Godot head-height distance check without an extra line-of-sight gate, matching the source collider-overlap behavior more closely; exact Unity bone-collider bounds and animation-event playback still depend on the not-yet-imported character rigs and clips.

Regression coverage checks multi-target normal melee and charmed-versus-uncharmed enemy routing. The full Godot 4.7.2 CI workflow passes on commit `958627bd38780a267099e88a3353b8e05c4506d0`, including all 28 validation steps: https://github.com/Nicozero/unamed-zombie/actions/runs/50590749361.


## Haoke tank navigation parity (2026-12-20)

Haoke's tank state now captures the source `tank_target`, assigns it to the Godot `NavigationAgent3D`, and follows the next path position at the imported `rushSpeedRatio`. It retains the source one-unit arrival check, two-second movement timeout, and configured `tankDmgRatio`. A headless regression verifies that entering the tank state sets the agent destination to the captured target.

The full Godot 4.7.2 workflow passes on commit `9b69c4c45d7b391ca561f9a104cf41c8beb9c20d`: https://github.com/Nicozero/unamed-zombie/actions/runs/50590903528.


Haoke's tank completion now also applies the source `OnTankSkillOver` backwards/upward velocity-change impulse (`-forward * 5 + up * 7`) when the target is reached or the two-second charge window expires. A headless regression verifies both NavigationAgent destination capture and the completion impulse. Full Godot 4.7.2 CI passes on commit `8c2a3a68d4c08a46bcde6310d4d2aa323c66b7df`: https://github.com/Nicozero/unamed-zombie/actions/runs/50591013054.


## Wrestler Wind and Bellow source-hit parity (2026-12-20)

A full execution-path check of `WrestlerWindState.OnEnterState` and `WrestlerController` confirms that the state field's two-second initializer is overwritten by `max_wind_time = wrestler.wind_time`, and the controller loads `wind_time` from `Ex_conf["windTime"]`. Both normal and elite Wrestler configs set `windTime="3"`, so the active Wind phase is three seconds. Godot uses that configured value; the 0.9-second startup and one-second exit animation are timed separately.

The target damage routing is also aligned:
- Both Wind and Bellow affect players, NPCs, GuardianForce entities, and enchanted enemies.
- Bellow applies its configured damage ratio to all four groups.
- Wind applies its ratio to players/NPCs, but uses the unscaled base damage for GuardianForce and enchanted enemies, matching the C# branches.

New regressions cover the Wind duration, Bellow GuardianForce damage, and Wind's different damage scaling. The full Godot 4.7.2 workflow passes on commit `5c502e0e979f70d0bbcbbc5c4885808c1f5f5c16`: https://github.com/Nicozero/unamed-zombie/actions/runs/50591292730.


Wrestler Rush's active charge now also requests movement through the NavigationAgent path toward its target, matching the source `OnWrestlerRushReady` navigation-speed/path behavior instead of relying only on a straight-line vector. The regression verifies the rush destination as well as the configured two-times speed. The complete 28-step Godot 4.7.2 workflow passes on commit `89cc8e1b00439b75a5f2ccdbe4bc8d4e1aff9612`: https://github.com/Nicozero/unamed-zombie/actions/runs/50591419651.


## Unity asset migration tooling (2026-12-20)

Added `tools/import_unity_assets.py` and `ASSET_IMPORT.md`. The script copies supported texture, audio, font, and model formats from a local Unity source checkout into `assets/unity_import/Assets/`, preserves relative paths, maps Unity sidecar GUIDs, and audits GUID references in materials, prefabs, animation clips, controllers, scenes, and serialized assets. It supports `--dry-run` and writes a JSON manifest with unresolved GUID references.

This is an import aid, not a Unity scene converter: prefabs/scenes, materials, animation state machines, and serialized mesh assets still require reconstruction as Godot scenes/resources. The Unity source checkout is read-only.

A Python unit test now validates GUID extraction, unresolved-reference reporting, file copying, and manifest output in CI. The complete pipeline now has 29 steps and passes on commit `9c895a8902edcd8f8c7542eaca86616ee1fbf54e`: https://github.com/Nicozero/unamed-zombie/actions/runs/50591778717.


## First Unity media import completed (2026-12-20)

The import workflow successfully copied 685 source assets into `assets/unity_import/Assets/`: 445 PNG textures and 240 audio files, totaling 220,761,125 bytes. The generated manifest maps imported sidecar GUIDs and records 25 unresolved GUID references for later material/prefab/animation investigation. The import commit is `2dc174bcf4e307066712cd562e86ed40b5849580`.

The Unity media is now present in the destination repository, but is not yet wired into gameplay scenes/materials/audio buses. Unity prefabs, materials, animation clips/controllers, and serialized mesh data still require conversion.


## Imported title screen integrated (2026-12-20)

The default project entry scene is now `scenes/title.tscn`. It uses the imported `GameCoverUI_1024.png` as the cover background and loops the original `Menu.mp3` soundtrack. Start opens the existing gameplay scene; Options displays the converted keyboard/mouse controls; Back and Quit are wired. The original gameplay scene remains `scenes/main.tscn`.

A new headless title-screen test verifies the imported texture/music resources and button navigation. The complete 30-step Godot 4.7.2 pipeline passes on commit `f67e0a6cd88d815efbd26f8fd29106d004287851`: https://github.com/Nicozero/unamed-zombie/actions/runs/50592411188.


## Original weapon and reload audio wired (2026-12-20)

Player firing and reload now use the imported Unity audio clips. Weapon type selects the matching rifle, shotgun, pistol, Gatling, RPG, ion cannon, cryo gun, laser, or grenade sound; reload selects the corresponding rifle/shotgun/RPG/laser/grenade clip. Playback uses a four-channel `AudioStreamPlayer3D` pool attached to the player so rapid fire does not continually cut off one audio player.

A new headless regression verifies every mapped sound path exists and the player audio pool loads a source clip. The complete 31-step Godot 4.7.2 workflow passes on commit `9287e5cc8c7eeaeb8511353bc987445e2e58ce99`: https://github.com/Nicozero/unamed-zombie/actions/runs/50592670208.


## Enemy and boss voice audio wired (2026-12-20)

Imported source voice clips are now used for generic Zombie and Hook attacks, plus Wrestler Bellow/attacks, Haoke attacks/damage, FatCook attacks/damage, Clown, Nurse, and Crow attacks. A positional voice player and per-enemy cooldown/cache prevent repeated sound creation and excessive voice overlap. The new headless test verifies the expected source clips load for each supported enemy type.

The full Godot 4.7.2 workflow now passes all 32 steps, including asset import, title screen, weapon/reload audio, enemy voice audio, all gameplay tests, and the gameplay smoke test. Passing commit: `e7f79f3a8b9e92b78f2e8adf95a0a9d26a28d6d4`; run: https://github.com/Nicozero/unamed-zombie/actions/runs/50592934776.


## Media signature repair and bullet impacts (2026-12-20)

The asset importer now inspects file signatures and corrects mislabeled media extensions. It found 26 Unity texture files stored as JPEG data but named `.png`; these are now imported with `.jpg` destinations and recorded in the manifest, avoiding Godot PNG decode errors. The GUID map still points back to each original Unity source path.

Player hits now play imported surface-aware impact sounds: body, wood, metal, or dirt. The player audio regression checks these mappings and their resources. Godot 4.7.2 re-imports the corrected media and the full 32-step workflow passes on commit `7129f39abc71be471527aaf392022180e0361a20`: https://github.com/Nicozero/unamed-zombie/actions/runs/50593458491.


## Runtime Unity GUID registry (2026-12-20)

Added `scripts/unity_asset_registry.gd`, which reads the generated manifest and resolves original Unity GUIDs to the corrected Godot resource paths. It can load imported resources directly, exposes source paths, and reports unresolved GUIDs. The title screen now resolves its cover texture and menu soundtrack through their original Unity GUIDs rather than relying only on hardcoded file paths. The registry test also verifies a misnamed source PNG resolves to its corrected JPEG destination.

The complete Godot 4.7.2 workflow passes all 33 steps on commit `a475b6b5438b640c1678690edc51e61cf04adcfa`: https://github.com/Nicozero/unamed-zombie/actions/runs/50593750223.


## Wrestler Rush lifecycle parity follow-up (2026-12-20)

A full pass through `WrestlerController.cs`, `WrestlerRushState.cs`, `HaokeRushTriger.cs`, and the Wrestler prefab corrected several Rush lifecycle details:

- `WrestlerController` explicitly loads `rush_time` from `Ex_conf["rushTime"]`; `WrestlerRushState.OnEnterState` copies that value into `max_rush_time`. The Wrestler configs set it to 6 seconds. The one-second field initializer is only a default, not the active configured timeout.
- `OnWrestlerRushReady` enables `Dummy01` and sets navigation speed to `move_speed * rushSpeedRatio`. The prefab confirms a trigger `SphereCollider` with radius 2 and local center `(0, 1, 0)`. Its callback hits PLAYER/NPC colliders on trigger entry through `OnRushTarget`, which applies `damage_val * rush_dmg_ratio`.
- The trigger remains enabled through the jump and `Rush_05`; it is disabled by `OnWrestlerRushOver` when the state exits. Godot now tracks overlap transitions so a target is not hit repeatedly while staying inside, but can be hit again after leaving and re-entering, including during landing/recovery.
- When `CheckJumpAlmostFinish` becomes true, Unity starts `Rush_05` immediately while the remaining jump timer continues. The one-second recovery animation and remaining jump time overlap; Godot now exits the almost-finished path when that one-second animation interval completes instead of serializing both durations.
- Regression coverage checks configured timeout, trigger entry/re-entry, trigger activity during landing/recovery, and the concurrent Rush_05 timing.

The full Godot 4.7.2 workflow passes on commit `8e4d079291b51b608c0f8289be382957b81cf699`, including the Wrestler skill test and gameplay-scene smoke test: https://github.com/Nicozero/unamed-zombie/actions/runs/50598750631.


## Clown alternating special-attack reset parity (2026-12-20)

The Unity `ClownController.DetermineNormalState` alternates into its projectile special after a melee attack, but clears `is_enter_special_attack` whenever the target is no longer inside `specailAttackRange`. The Godot reset previously lived only in the in-range movement branch, so a target that moved beyond the general view range could leave the special mode latched and receive a special projectile immediately on returning. The reset now runs before the general view-range branch, and `tests/test_clown_nurse_attacks.gd` exercises the beyond-view-range case through the physics update.


## Enemy hit, freeze, and death state parity (2026-12-20)

Audited Unity `EnemyController.OnHit`, `EnemyInjuredState`, `EnemyFrozenState`, `EnemyData.OnInjured`, `ZombieController.OnDead`, and the Freeze/FreezeBurst sound-event prefabs.

- The default Unity `Damage01` clip is one second, and `EnemyInjuredState` returns to idle at 90% playback. Direct player weapon hits now use a 0.9-second movement lock; generic skill damage remains on the separate damage path. Rifle/hitscan, laser, and primary explosive weapon hits are routed through the weapon-aware damage entry point.
- Ice Gun hits now apply damage and, if the target survives, enter or refresh the frozen state for the configured duration. A follow-up Ice Gun hit does not restart an already-active frozen timer because Unity SetState ignores a request for the current state type; a normal weapon/skill hit interrupts freezing, runs the ice-break effect, and enters the 0.9-second injured state. The freeze timer continues even with no target, boss cooldowns continue ticking, and movement speed is restored when the state exits.
- The source `Freeze` sound-event prefab maps to `Weap_freeze_hit01.wav`; `FreezeBurst` maps to `Weap_freeze_burst01.wav`. Both imported sounds are now played on their matching state transitions.
- A procedural ice shell and break particles represent the source `ice_skin_obj` / `ice_body_broken_obj` until the Unity prefab and animation conversion is complete. Lethal Ice Gun hits play the freeze-burst sound and trigger the ice-break particles.
- Death removes collision and target-group membership immediately but retains the corpse for the source three-second `ZombieController.RemoveOnTime` interval. Death/reward signals still fire immediately so mission counts and payouts do not wait for corpse cleanup.

Regression checks cover non-positive damage, the default hit-reaction interval, targetless freeze expiry, freeze-hit audio, lethal/non-lethal Ice Gun behavior, frozen death exit, ice-break presentation, one-shot death events, collision/group removal, and three-second corpse cleanup.

Still outstanding in this subsystem: actual Unity injury/death animation playback, Clown/Nurse randomized injury clip selection, original ice-skin/body-break meshes, chainsaw-specific injured state, blood/head/body breakup effects, and co-op attacker/hatred bookkeeping. The procedural effects and timing locks are gameplay approximations, not replacements for the original rig animation system.


## Weapon handling parity follow-up (2026-12-20)

Audited Unity `WeaponConfig`, `WeaponData`, `WeaponController`, `ShotGunController`, and `PlayerController.ResetMotorSpeed`.

- Imported weapon config now includes `moveSpeedDrag`, `AfterFireTime`, `AutoLock`, and `infinityAmmo` in addition to existing fire interval, magazine, recoil, stretch, and range fields. Infinite-ammo behavior is supported, although all currently imported primary weapons are configured with it disabled.
- Player forward speed now subtracts the equipped weapon's drag. Sideways and backward movement use the source 0.8 and 0.5 ratios relative to forward speed. This is especially noticeable on Gatling/RPG weapons.
- Unity's Winchester/Xm1014 behavior is a 60-degree forward cone check against all enemies in range, not eight random pellets. Godot now uses the same cone and full per-enemy damage, with world-obstacle line-of-sight checks and no enemy-to-enemy blocking.
- Gatlin's source config spelling is `Gatlin`; its recoil fire direction is now handled with the other automatic weapons.

Regression tests verify imported movement drag/weapon flags, directional speed ratios, shotgun cone boundaries, and full damage per target. Weapon reload still transfers ammo immediately and uses the source 85% interrupt threshold. All audited Unity upper-body reload clips are one second long; Godot now uses that one-second clip duration divided by the imported avatar `reload_ratio`, matching `WeaponController.ResetReloadAniSpeed`.

Still outstanding: original per-weapon animation/after-fire state playback, fire-ready animation timing, weapon-specific hit/VFX and reload clip durations, and the full Unity weapon rig/model conversion.

## Enemy threat and hate-target parity (2026-12-20)

Audited Unity `EnemyController.FindTargetPlayer`, `CheckTargetPlayer`, `SetTargetPlayer`, `UpdataHateSet`, `OnHit`, and `GameConfig.monster_hatred_ratio`.

The source seeds a newly selected target with hate 1, adds incoming weapon damage to the attacker's hate, and checks the highest-hate target every two seconds. The source config sets `monster_hatred_ratio=0`, so the per-frame player-hate decay formula has no effect in this configuration. Godot now tracks the selected target's initial hate, records the attacking player on weapon hits, cleans invalid targets, and switches to the highest-hate valid attacker at the source check cadence. Permanent charm clears the previous hate set before selecting another zombie, matching `EnemyController.EnchantMonster`.

Direct hitscan, Ice Gun, laser, player explosive weapons, Swat skill grenades, and player radial skills now pass attacker identity into the same hate table. Any damage call with a valid attacker also enters the source 0.9-second default injured-state window; this includes skill and enemy-on-enemy hits, not just direct firearms. Regression coverage verifies initial NPC hate, target retention while that hate remains highest, switching to the attacking player, and hit reactions for both player skills and non-player attackers.

## Whirlwind skill timing and state lock (2026-12-20)

Audited Unity `SkillWhirlwinController.OnSkilllogic` and `PlayerWhirlwindState`. The source accumulates time and applies a damage pulse only after each configured `frequency`; it does not apply an immediate hit on state entry. Godot now schedules pulses at `frequency, 2*frequency, ...` through the skill lifetime, including the final boundary tick when it aligns. Damage still uses `total_damage / life_time * frequency`, matching the source formula, and the radius check uses player/enemy centroids with a strict less-than comparison.

The Unity Whirlwind state is non-interruptible. Godot now blocks firing, reloading, skill activation, and weapon switching until the Whirlwind duration ends, and hides/restores the equipped weapon during the skill. The source hits charmed enemies too; Godot no longer filters them out. Regression checks verify pulse timestamps, action locks, and charmed-target damage.

## Timed avatar skill states (2026-12-20)

Audited `PlayerGrenadeState`, `PlayerEnchantState`, `PlayerScarecrowState`, `PlayerBaseballRobotState`, their animation clips, and `PlayerAnimationEvent`. Godot now reproduces the source state locks and event timing: Swat grenade spawns at 0.533333 seconds and exits at 85%; Doctor enchant fires at 0.033333 seconds and exits at 95%; Cowboy Scarecrow and Mike Baseball Robot deploy immediately, hold movement through 85%, and then restore movement. Baseball Robot firing begins at the state exit, matching `ActiveRobot()`. These states hide the equipped weapon and block firing, reloading, weapon switching, and other skills until exit. Whirlwind remains its own duration-based state. Regression checks verify the source event/exit timing and movement lock. Doctor Enchant now mirrors Unity's `Physics.RaycastAll` on the enemy layer: it selects the first two eligible enemies along the aim ray without treating walls or an intervening enemy as a single-hit blocker. Tests cover two aligned targets with a world obstacle between them.

 The source also damages wood boxes with a separate wall-blocking check; the current Godot port has no wood-box gameplay entity yet.

This brings the single-player attacker/target bookkeeping closer to Unity. Full network co-op PlayerID accounting, remote-hit replication, and all non-weapon skill/guardian `AddHateTarget` call paths remain separate work.


## Scarecrow hate-taunt integration (2026-12-20)

Unity `ScarecrowController.TauntMonster` calls `EnemyController.AddHateTarget(this, 1000f)` for every enemy in range, and `OnScarecrowTriger` removes that target from each enemy's hate set when the decoy is destroyed. Godot's permanent decoy taunt now adds the same 1000 hate value. When the decoy disappears, the existing invalid-target cleanup removes its stale hate entry and restores the previous valid target. Regression coverage checks the 1000-point threat and target restoration on decoy destruction.


## Charmed enemy attacker attribution (2026-12-20)

A follow-up damage-call audit found that charmed enemies damaged other enemies without passing the attacking enemy as the hit source. Unity's enemy `OnHit` records the attacking `ObjectController` in `hatred_set` and enters the injured state. Godot's shared melee damage path now passes the attacking `ZombieEnemy` as the attacker, so the victim records its hate value and applies the same 0.9-second reaction. Regression coverage verifies damage, attacker attribution, and injury timing.


## Player death stop-fire parity (2026-12-20)

Unity `PlayerController.OnDead` calls `StopFire()` before entering the dead state. Godot now stops every channel in its four-player weapon audio pool when lethal damage occurs, clears reload and active skill flags, clamps health to zero, and then emits the death signal. This prevents automatic weapon audio from continuing after the player has died. The player audio regression test verifies that all pooled channels stop.


## Enemy-local weapon impact audio (2026-12-20)

Unity `EnemyController.OnHit` calls `OnHitSound(weapon)` for every valid weapon hit. Assault rifle, pistol, shotgun, and machine-gun hits play the imported `BulletHitBody01` event; Baseball hits play `BluntHitBody01`. Godot now plays those effects from a dedicated 3D audio player on the enemy, and suppresses the previous player-origin duplicate for direct hitscan impacts. Regression checks verify both source event mappings. Other weapon types remain silent here, matching the inspected Unity mapping.


## RPG firing-lock damage immunity (2026-12-20)

Unity `PlayerController.OnHit` rejects incoming hits while `EnableControll()` is false, including the `IDLE_SHOOT_LOCK_STATE` used during the RPG firing lock. Godot now applies the same guard while `rpg_shoot_lock_remaining` is active, and rejects non-positive damage. A player regression test verifies that health is unchanged during this lock.


## NPC injury-state movement lock (2026-12-20)

Audited Unity `NPCController`, `NPCInjuredState`, `WorkerController.OnHit`, and the source `Damage01` / `Take_Damage01` clips. The default NPC damage clip is one second; `NPCInjuredState` exits at 95% playback and disables path catching while it plays. Godot's rescue followers and resource workers now stop steering for 0.95 seconds after a surviving hit, then resume their route. Worker pickup/carry transitions are also held during this reaction so a hit cannot silently trigger a resource pickup through the interrupted state. Lethal damage clears the injury timer and keeps the NPC stationary in its dead state.

Regression coverage verifies the exact injury duration, paused movement, resumed navigation, and blocked/resumed resource pickup. Original NPC hit/death animation playback remains part of the outstanding rig/animation conversion.


## Follower fear-state parity follow-up (2026-12-20)

The Unity `FollowerController.OnHit` path has a 50/50 choice between the NPC injured state and `NPCFearState`; the latter stops navigation for five seconds. This differs from `WorkerController.OnHit`, which uses the injured state and does not enter fear. Godot rescue followers now choose between a 0.95-second injury reaction and a five-second fear pause, while resource workers explicitly disable fear. Repeated hits during an active injury/fear state do not restart that state's timer, matching the source state guards. Tests force both follower branches and verify the worker-only injury behavior.


## Enemy repeated-hit injury-state parity (2026-12-20)

A review of Unity `EnemyController.OnHit` and `EnemyInjuredState` found that additional hits while already injured update damage, hatred, and the last-hit time but do not re-enter `INJURED_STATE`; the current Damage01 animation continues rather than restarting. Godot now only starts its 0.9-second injury lock when the enemy is not already in that state. Regression coverage advances the first reaction, applies another hit, and verifies the remaining timer is preserved.


## Enemy pickup drop and collection loop (2026-12-20)

Unity `EnemyController.OnDead` calls the pickup manager for HP and primary-ammo drops on player-attributed kills; Endless adds crystal and gold rolls. The source drop chances are 0.5% HP, 0.75% ammo, 1% crystal, and 1.25% gold, with ammo chance halved in Endless. `GameItemController` heals by twice max HP (clamped to max), adds the current weapon's configured bullet package, grants 2,500 cash for Gold, and one crystal for Crystal.

Godot now rolls those source chances when a player kills an enemy, spawns collectible 3D pickup areas at the corpse position, and applies the matching health/ammo/cash/crystal reward when the player collects one. Charmed/enemy-caused deaths and Boomer self-destruction do not generate player drops. Pickup objects are removed after one collection. The source Unity item meshes and add-item VFX remain unconverted; these are functional placeholder pickups. A new CI test verifies default and Endless probabilities, forced item-roll coverage, and one-shot collection.


## Standard Zombie melee animation-event timing (2026-12-20)

Mapped the actual `Zombie.prefab` Animation component GUIDs to `Assets/AnimationClip/4/Attack01.anim`, `Assets/AnimationClip/0/Attack02.anim`, and `Assets/AnimationClip/0/Attack03.anim`. `ZombieController.RandomAttackAnimation` chooses these three variants uniformly. Their `OnAttack` event offsets are respectively 1.0, 0.43333334, and 0.36666667 seconds; all three clips are one second long. Unity `FireUpdate` exits the attack state at 90% clip playback and the after-attack state waits for the clip to finish.

Godot standard Zombies now choose the same three timing variants, apply melee damage at the corresponding source event, play the attack voice at its imported clip event offset, and hold movement for the one-second attack clip. The configured 1.6-second attack frequency starts at attack-state entry, not at the later hit event. Taking damage or being frozen/dead cancels the pending attack event. This is gameplay timing parity; the original rig animation itself is still unconverted.

A new Godot 4.7.2 CI test verifies all three hit offsets, the cooldown start, the no-early-hit window, and the one-second state lock.


## Original pickup mesh conversion (2026-12-20)

Converted the original Unity static meshes `weapon_medicine.asset`, `Ammo_Large.asset`, `money.asset`, and `crystal.asset` into Godot-importable OBJ meshes. The conversion preserves source vertex positions, normals, UVs, and triangle indices, and applies the Unity-to-Godot forward-axis/winding conversion. World pickups now use these original mesh shapes with simple category-tinted materials and normalized display scale; the old sphere remains only as a fallback if a mesh fails to load. The original Unity materials, textures, glow/light child objects, and pickup VFX are still outstanding. The pickup CI test now verifies all four imported meshes load with non-empty surfaces.


## Rescue follower death gating (2026-12-20)

The Unity `FollowerController.OnHit` path moves a follower into `NPCStateType.Dead` when its HP reaches zero, and `DetermineState` explicitly keeps dead followers out of the normal rescue/follow state flow. Godot's campaign interaction previously checked only that the follower node existed and was nearby, so a dead survivor could still be marked as rescued. The interaction now rejects dead followers and reports `SURVIVOR DOWN`. The campaign runtime test kills the spawned survivor, verifies rescue is rejected, respawns the test fixture, and then verifies a living survivor can still be rescued and extracted.


## Resource worker animation-state timing (2026-12-20)

The Unity `NPCTakeResState` and `NPCPutDownResState` each wait until 95% of their corresponding animation has played before calling `FinishTakeUp` or `FinishPutDown`. Both source clips (`TakeUp01` and `PutDown01`) have a one-second stop time, so the state transition occurs at 0.95 seconds. Godot's resource worker previously picked up and delivered immediately on reaching each endpoint. It now models both interaction states and their 0.95-second completion gate. Unity `WorkerController.OnHit` also excludes TakeUp and PutDown from the normal injured-state replacement; Godot now preserves those interactions when non-lethal damage is received. Regression tests cover delayed pickup/delivery and hit behavior during both states.


## Boss death-state callback timing (2026-12-20)

Unity `EnemyDeadState` does not finish a boss mission at the instant HP reaches zero. It invokes `OnBossDead` on state entry, `OnBossDeadHalf` when the `Death01` animation reaches 30%, and `OnBossDeadEnd` when it reaches 100%. The default `Death01` clip has a one-second stop time; `OnBossDeadEnd` is what calls `GameSceneController.OnBossDeadOver` and completes a boss mission. Godot now exposes matching 30% and 100% boss-death callbacks and defers campaign/side-boss completion until the latter. This models state timing; the original skinned death animation, camera attachment, and slow-motion cinematic remain part of the unconverted presentation assets.
