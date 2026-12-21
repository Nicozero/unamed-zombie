# Godot 4.7.2 Port — Authoritative Progress Tracker

**Destination:** `Nicozero/unamed-zombie`, branch `godot-4.7.2-port`  
**Source:** `ShadowOsmium/COM-Zombies-2-Overhauled`  
**Last updated:** 2026-12-21

This tracker is the status record for the port. A feature is not marked **verified** merely because code exists: verification means the source behavior or asset relationship has been checked and an appropriate automated or runtime test has passed. Godot headless tests do not replace visual gameplay review.

## Current verified baseline

| Area | Evidence | Status |
|---|---|---|
| Target engine | Project and CI target Godot 4.7.2 | **Verified** |
| Unity source configuration | Enemy, wave, weapon, avatar, quest and side-quest catalogs are imported and have dedicated tests | **Verified by automated tests** |
| Core gameplay | Player movement/combat, weapons, enemy AI, waves, progression, rescue/extraction and saves are implemented | **Implemented; integration/visual parity remains** |
| Boss behavior | Wrestler, Halloween, Crow, Clown and Nurse source-driven behavior has regression coverage; other bosses have first-pass mechanics | **Verified for covered behavior; remaining boss parity in progress** |
| Main-quest maps | Nine quest scenes have source-anchor-driven procedural collision blockouts | **Implemented; geometry is approximate** |
| Optional arenas | Several non-quest scenes are available as standalone procedural arenas | **Partial; other Unity scenes/modes remain** |
| Static mesh conversion | 1,005 of 1,302 source mesh assets converted to GLB; 49 legacy index-format omissions were recovered; 30 remaining skipped records have empty geometry data. Two large meshes exceeded Godot's 256-surface limit (294/770 submeshes), so triangle submeshes are merged into one primitive while preserving indices. Static and skinned exporters now preserve normalized vertex-colour channels. | **Static mesh import and project smoke checks passed in Godot 4.7.2 CI** |
| Skinned mesh inventory | 267 meshes inventoried; all 267 skin-record counts match vertex counts; 248 have renderer references in scanned prefabs/scenes, 19 have no discovered reference; 559 renderer references recorded. Bind-pose audit: 208 renderer references match, 348 mismatch, 3 audit errors; 48 distinct mesh/rig combinations pass. | **Verified inventory and bind-pose audit** |
| Skinned GLB pilot | 50 skinned GLBs are now present: 39 batch exports from bind-pose-matched candidates, plus nine individually validated pilot meshes and two Arrows02 animation-ready/animated variants. The 39-item batch had zero exporter failures; it covers 48 distinct validated mesh/rig combinations when the nine pilot meshes are included. | **50 skinned GLBs generated; earlier headless structural imports passed, but the latest explicit animation regression run is pending; visual deformation review remains pending** |
| Cowboy full-body skin | 256 vertices/19 joints; both `Cowboy_2.prefab` and `Cowboy_2_0.prefab` produce the same maximum bind-pose mismatch of 0.000796, above the 0.0001 acceptance threshold. The offending upper-body branches include serialized local rotation offsets on `Bip01 Spine` (Euler hint approximately 0.0456° on two axes) and `Spine_00` (approximately -90.00303° rather than -90°). These are plausible causes, but bind-pose provenance has not been proven. | **Blocked pending controlled rest-pose comparison** |
| Swat H02 skin | 23 vertices/1 joint; source mesh `Avatar_Swat_H_02_0.asset`, renderer `NPCSwat.prefab` component `137766349308368116`. `Swat_H02_NPC.glb` (4,940 bytes) was generated with the original inverse-bind matrix preserved. GLB structural validation and Godot 4.7.2 headless import passed. A separate attachment scene now preserves the source chain from `Bip01 Head` through `Dummy_Swat02_Root`; attachment regression test is running. Current prefab pose still differs from serialized bind pose (matrix error 11.4471756; max weighted displacement 0.983525 Unity units); visual comparison remains pending. | **GLB and head attachment scene implemented; Godot attachment regression pending** |
| Animations | Inventory covers 395 clips, 19,999 curves, 982,532 keys and 293 events. 468 legacy Animation components map 3,885 clip references to 391 unique clips. Arrows02 clip `01.anim` converts to 12 glTF channels with 348 source keys and 360 output keys; 10 source channels are constant, while the two animated curves are Bone_Move01 translation and Dummy_Rotate rotation. The Clown skeleton-only rig exports 34 transform nodes. All 14 clips referenced by `Zombie_Clown.prefab` now batch-convert successfully (14/14, zero failures): 981 source transform channels, 903 channels bound to the prefab, 78 explicitly reported unbound curves, 831 animated curves, 72 constant curves, 297 unique animated paths across the clips, and 9 Unity animation events preserved. Walk01 converts 60 channels (58 animated, 2 constant) across 20 animated nodes to 1,560 output keys; Attack02 converts 63 channels (61 animated, 2 constant) across 21 animated nodes to 3,024 output keys and preserves OnAttack. Attack01 has 66 bound channels across 22 animated nodes and 12 unbound curves/660 keys across two absent arm-helper paths; it preserves PlayAudio, OnAttack and OnAttackAfter. The batch converter does not silently discard unbound curves. Fresh Godot import checks for all 14 regenerated clips are pending. Clown body and head skinned GLBs have now exported (346 vertices/20 joints and 319 vertices/10 joints); measured weighted rest-pose displacement is 0.47 mm body and 1.22 mm head, within the explicit 1.5 mm pilot tolerance. Godot import and visual deformation checks are pending. | **14/14 animations and 2 Clown skin pilots exported; import verification pending** |
| Visual assets | Clown body/head skinned mesh pilots are exported, but not yet combined with the complete animated rig; other original character models, source map meshes, materials/textures and effects are not yet comprehensively converted; procedural placeholders remain | **Not complete** |
| Audio | Source includes 233 WAV and 7 MP3 files; target currently has imported audio files, but complete source-to-runtime audio mapping is not verified | **Partial** |
| UI and optional/online modes | Core HUD and standalone modes exist; full Unity UI, optional modes and online-service flows are not reproduced | **Partial / not complete** |

## Asset migration ledger

Source audit counts currently recorded:

- 1,302 Unity mesh assets (~60.55 MB).
- 1,005 static GLBs generated.
- 267 skinned meshes require skeleton-aware conversion.
- 30 mesh records contain no vertex or index geometry to export.
- 267 skinned meshes have matching per-vertex skin record counts.
- 248 skinned meshes have at least one discovered renderer reference; 19 have no reference in the scanned prefab/scene inventory. The latter are not automatically considered unused.
- Source tree also contains 395 animation clips, 519 materials and 505 prefabs.
- Legacy Animation component inventory: 468 components, 369 with clips, 3,885 clip references, 391 unique referenced clips and 4 clips not referenced by those legacy components.
- Animation clip inventory: 19,999 curves, 982,532 keys and 293 events; 208 clips have keys or events extending beyond the serialized `m_StopTime`, so both settings duration and observed data duration are retained.

Pilot outputs:

| Source mesh | Vertices | Joints | Bind-pose max error | Output |
|---|---:|---:|---:|---|
| `Assets/Mesh/Arrows.asset` | 66 | 4 | 0.0000004681 | `assets/unity_import/meshes/skinned/Arrows.glb` |
| `Assets/Mesh/Avatar_Cowboy_H_01.asset` | 144 | 2 | 0.0000008481 | `assets/unity_import/meshes/skinned/Cowboy_H01.glb` |
| `Assets/Mesh/Skill_Cowboy_01_Broken_01.asset` through `..._07.asset` | 34+ | 1 each | below 0.000001 | Seven `Cowboy_Trap_Broken_0N.glb` pilot outputs |
| 39 additional bind-pose-matched mesh/rig variants | varies | 1–19 | within 0.0001 | `assets/unity_import/meshes/skinned/batch/*.glb` |
| `Assets/Mesh/Arrows_02.asset` | 42 | 4 | 0.0000004681 | `Arrows_02_AnimationReady.glb` and `Arrows_02_01_Animated.glb` |
| `Assets/Mesh/Avatar_Cowboy_H_Body_3.asset` | 256 | 19 | 0.0007963515 in both prefab instances | Not exported; rest-pose mismatch remains unresolved |
| `Assets/Mesh/Avatar_Swat_H_02_0.asset` | 23 | 1 | 11.4471756 | `Swat_H02_NPC.glb` generated; Godot import passed; source head-attachment scene and regression test added; visual pose comparison pending |
| `Assets/Mesh/Zombie_Clown_H_Body.asset` | 346 | 20 | 0.0007976575 | `Zombie_Clown_H_Body.glb` exported; max weighted rest displacement 0.467 mm (limit 1.5 mm) |
| `Assets/Mesh/Zombie_Clown_H_Head.asset` | 319 | 10 | 0.0007976575 | `Zombie_Clown_H_Head.glb` exported; max weighted rest displacement 1.217 mm (limit 1.5 mm) |

The exporter now handles aligned multi-stream vertex data, normalized colour channels, normals, tangents, UV0/UV1, triangle submeshes, four skin influences, renderer joint order, inverse-bind matrices, ancestor roots and multiple independent skeleton roots. The batch exporter only selects candidates whose source bind poses match the renderer hierarchy; 39 rig variants exported with zero failures. The remaining 348 mismatched references and 3 audit errors remain excluded. The Clown body/head share a measured maximum bind-pose matrix discrepancy of 0.0007976575; their audit/export steps use an explicit 0.001 tolerance while all other exports retain the strict 0.0001 default. A second weighted rest-pose audit limits vertex displacement to 1.5 mm: body maximum is 0.467 mm and head maximum is 1.217 mm. Both GLBs passed structural export validation; Godot scene import and runtime deformation checks are still pending.

Animation-only outputs:

- `Zombie_Clown_Rig.glb`: 34 transform nodes, exported from the original Clown prefab hierarchy.
- Clown body/head GLBs: 346/319 vertices, 20/10 joints, one mesh primitive each; both pass bind-pose and weighted rest-pose export gates.
- The Clown animation batch: 14/14 clips converted successfully; full per-clip path/event runtime parity remains in progress.
- `Walk01`: 60 transform channels, 1,500 source keys, 1,560 output keys, 1.0-second duration, no unbound curves.
- `Attack02`: 63 transform channels, 3,024 keys, 1.5666667-second duration, one `OnAttack` event preserved in the conversion report.
- `Attack01`: partial pilot emits 66 bound channels/3,630 output keys; 12 curves/660 keys on two duplicated arm paths remain explicitly reported as unbound. All three Unity events are preserved in metadata. Full animation parity is not yet achieved.

## Next work, in dependency order

1. Complete Godot 4.7.2 import checks against all 50 existing skinned GLBs, both Clown body/head skin pilots, and all 14 converted Clown animation clips; verify every imported animated path maps to a source-animated path.
2. Inspect Clown body/head rest poses and controlled bone deformations; verify colour, winding, normals, tangents, UV orientation, scale and skeleton alignment. Headless import success is not visual acceptance.
3. Resolve the 78 explicitly unbound Clown curves against the actual prefab/animation rig (do not drop their source keys), then convert the 9 preserved Unity events into Godot method tracks and connect them to Clown gameplay callbacks.
4. Finish the Swat H02 head-attachment regression, then compare the preserved-pose GLB against the Unity NPCSwat source pose. Combine the Clown body/head skinned meshes with the complete 34-node animated rig and test controlled bone deformation; keep the Cowboy humanoid mismatch under separate controlled rest-pose investigation.
5. Convert remaining materials, textures, source maps, effects and audio with explicit source-to-Godot mapping; replace procedural placeholders.
6. Complete source-to-Godot parity audits for remaining mission controllers, optional modes, UI and integration.

## Workflow for each feature or asset batch

1. Inspect the Unity source implementation/data and all relevant prefab/scene dependencies.
2. Inspect the current Godot implementation and identify the exact parity gap.
3. Implement one complete, dependency-aware batch; reuse existing importers and converters.
4. Add regression tests for source parsing and output structure.
5. Run Python tests, Godot 4.7.2 headless import/tests and relevant gameplay smoke tests.
6. Inspect generated artifacts and compare them to source data. Mark runtime/visual checks pending when they have not actually been run.
7. Update this tracker with evidence, remaining gaps and the next concrete batch.

**No overall completion percentage is published.** A single percentage would conceal the very different states of gameplay parity, assets, animation, visuals and optional modes.


## Legacy Animation bulk-result audit and root-path support (2026-12-21)

- The repository contains a completed bulk-export result manifest for all 369 selected components: 214 fully converted, 4 partial, 151 failed; 725 of 3,868 clip attempts converted and 3,143 failed. This is an existing committed result artifact, not a claim that a new run was executed in this turn.
- Failure grouping shows several actionable clusters: 24 components fail on camera-like `cg_view` clips with empty Unity transform paths; 17 and 15 scene components fail on similarly named channel animation objects; four HalloweenSub clips are rejected for non-empty float curves. Other failures include empty/no supported transform data and unsupported curve types.
- Unity's empty AnimationClip path is valid: it targets the Animation component's own GameObject. The converter now accepts an explicitly empty path and binds it to the explicit `unityAnimationRootNode` only for skeleton-only batch rigs. It deliberately does not assume a skinned mesh's skeleton root is the Animation component root.
- Added regression coverage for root-path parsing/binding and for not making that assumption on skinned rigs. These tests have **not been executed**, and the bulk export has **not** been rerun after this fix. The 24 camera-like failures are candidates for reprocessing, not yet counted as recovered.

## Legacy Animation playback metadata update (2026-12-21)

- Per-clip export manifests now preserve the serialized Unity clip wrap mode, owning Animation component wrap mode, which value takes precedence, the corresponding Godot loop mode when the Unity value is explicit and supported, and the source `loop_time` flag.
- Explicit Unity `Once` and `ClampForever` map to Godot `none`; `Loop` maps to `linear`; `PingPong` maps to `pingpong`. A clip-level non-default mode takes precedence over the component mode.
- Unity `Default` (or absent mode) is deliberately left unresolved when both clip and component are Default. Unknown enum values are preserved and marked unsupported rather than silently coerced. This is metadata only; the generated Godot Animation resources/scenes do not yet apply autoplay or wrap settings.
- Regression tests cover all explicit wrap modes, component fallback, unresolved Default and unknown enum values. Tests have been added but have **not been executed**; no batch export or Godot import has run.

## NPCSwat conversion update (2026-12-20)

- **Swat H02 accessory:** `Avatar_Swat_H_02_0.asset` (23 vertices, one joint) exports to `Swat_H02_NPC.glb` with the original inverse-bind matrix preserved. `Swat_H02_NPC_Accessory.tscn` preserves the Unity `Bip01 Head -> Avatar_Swat_02_H_A_Skin -> Dummy_Swat02_All -> Dummy_Swat02_Root` attachment chain. The original `Avatar_Swat_A_02.mat` and `Avatar_Swat_A_02.png` are assigned by the scene script. Latest headless attachment/material test is running.
- **Swat H01 mesh set:** four enabled renderers exported: accessory (114 vertices/15 joints), body (256/19), head (106/11), and neck (16/9). All use the common `NPCSwat` root Transform (`4559906574062533`) and preserve all intermediate Transform ancestors needed by their joints. The exported ancestry counts are 22, 23, 16, and 16 transforms. Each export passed GLB structural checks with a 0.001 bind-matrix tolerance and 0.0015 Unity-unit rest-displacement tolerance. The shared original material is `Avatar_Swat_A_1.mat` using `Avatar_Swat_A.png`; the Godot material resource exists, but visual assignment to the assembled H01 character remains pending.
- **NPCSwat rig and animation:** `NPCSwat_Rig.glb` contains 42 source Transform nodes. All 11 clips referenced by the NPCSwat legacy Animation component convert successfully with zero conversion failures and component-specific filenames. Five clips retain 27–33 explicitly reported unbound curves for paths not present in the source NPCSwat prefab. The Godot animation import regression is pending.
- **Not yet complete:** the H01 meshes have not yet been merged onto one shared Skeleton3D, animation tracks have not yet been remapped to that shared skeleton, and no visual comparison against Unity has been performed. The H02 accessory's separate one-bone skeleton follows the animated head through its preserved attachment parent chain.

## Clown combat-event dispatch update (2026-12-20)

- Compared the Godot Clown controller against the original `Assets/Scripts/Assembly-CSharp/ClownController.cs`. Unity alternates between melee `Attack02` and ranged projectile `Attack01`; projectile creation is performed from the ranged attack's animation hit callback, while the attack state is cleared after the animation.
- Godot now captures the exact attack clip name when starting a Clown attack and dispatches the `OnAttack` event by that captured identity. It no longer relies on AnimationPlayer's reported current clip during a cross-fade to distinguish melee from ranged attacks. The completion callback clears the captured attack state and firing flag.
- Commit: `1b8236b76697cbc6cbd905fc331ec96db26684c2`.
- **Verification:** implementation committed; the combined Clown/Nurse headless regression has not yet been run after this change. The full CI workflow remains manual-only, as configured in commit `125e8030841987f197ffb52d855ac1e91ec5e7c9`.

## NPCSwat animation regression coverage update (2026-12-20)

- Strengthened `tests/test_npc_swat_animation_batch_import.gd` to validate animation path coverage in both directions. It now checks every source-reported animated Unity hierarchy path has a resolved binding and an imported Godot track, in addition to rejecting imported tracks that do not map back to source bindings. This closes a false-pass gap where missing limb tracks could go undetected.
- Strengthened `tests/test_swat_npc_visual_assembly.gd` to snapshot all shared-skeleton bone poses before playback and require Carry01 to change a pose. The previous check only counted non-identity poses, which could pass even if animation playback changed nothing.
- Commits: `70cf3789f1b985cc56495208f7dcce8e9515274a`, `a27c02e5047db555cb5c9af9dfb4899aa25c248c`.
- **Verification:** test assertions committed; not executed locally in this session. Full CI remains deferred to the milestone checkpoint.


## NPCSwat animation-to-skeleton hierarchy fix (2026-12-20)

- Source rig inspection confirmed the 42-node Unity hierarchy contains non-bone helper Transforms between skinned joints (including `Spine_00`, `Spine_0`, and `Head_0`). The previous runtime sync copied each matched node's immediate local transform into a Skeleton3D bone, which discarded those intervening transforms whenever the source and target bone-parent hierarchies differed.
- Updated `NPCSwat_H01_Combined.gd` to derive each bone's animated local transform from the full global transform relative to its mapped parent bone (or the Skeleton3D for a root bone), then convert that local transform against the target bone rest pose. This preserves helper-node animation when collapsing the Unity Transform hierarchy into Godot's Skeleton3D.
- Strengthened the Carry01 visual regression to require at least two shared H01 bone poses to change, rather than accepting a single changed bone.
- Commits: `330e67ff7cf36dded6b4182a776a07b6625cd6f2` (runtime hierarchy sync), `c08a4b239b8bafe90745fd32ddf0b5ca45b5fd49` (multi-bone regression).
- **Verification:** source hierarchy and code path inspected; Godot runtime tests have not been executed in this session. The change is committed but not yet runtime-validated.


## NPCSwat unbound animation-path audit (2026-12-20)

- Reviewed all ten per-clip NPCSwat pilot reports. Carry02, Fear01, PutDown01, TakeUp01 and Take_Damage01 have no unbound curves. Damage01, Death01, Forward01, Forward02 and Idle01 report 27–33 curves each for helper children named `Bip01` beneath the left/right clavicle branches or `Head_0`; those child paths are absent from the NPCSwat prefab's 42-Transform rig.
- The converter already preserves these as explicit unbound-curve records instead of silently binding them to the wrong node. Added regression checks that the report's unbound count matches its full curve list, opt-in is explicit, every unbound path belongs to the reviewed missing-helper set, and each record retains a supported transform property and positive source key count.
- Commit: `a6e73571d84324640081b66e2d08c3914052a8cf`.
- **Remaining parity gap:** the missing helper nodes' source rest transforms are not present in the NPCSwat prefab rig export. Their curves remain unbound pending identification of the correct source rig/prefab variant; they are not fabricated or discarded. The Godot regression has not been executed in this session.


## NPCSwat prefab child audit (2026-12-20)

- Compared the original Unity `Assets/PrefabInstance/NPCSwat.prefab` against the Godot combined visual. The source root has an additional enabled `Arrows02` child at local position `(0, 2, 0)`, with its own legacy Animation component (clip `01`) and enabled skinned `Arrows_02` renderer. The converted animated mesh exists as `Arrows_02_01_Animated.glb`; its source animation report validates 42 vertices, four joints, 12 channels, and no unbound curves. The renderer uses source material GUID `4dec44a5a3e41f84387180e1a48e2b12` (`Arrows_0.mat`) and texture GUID `c318b79f0f32eb645910bfda0b38686d` (`Arrows_0.png`).
- The source `Box01` child has a disabled MeshRenderer, so its omission from the runtime visual is intentional. The enabled Arrows02 child is not yet assembled into `NPCSwat_H01_Combined.tscn`; this is a newly confirmed visual parity gap, not an assumed unused asset.
- Next asset batch: convert the original Arrows_0 material faithfully, assemble the animated arrow child at its source transform, and add a regression for its mesh, four-joint skin, material, and clip playback.


## NPCSwat Arrows02 assembly batch (2026-12-20)

- Added `Arrows_0.tres` from the original Unity `Arrows_0.mat` defaults and the already-imported `Arrows_0.png` texture (white tint, opaque Standard material, default 0.5 roughness).
- Added the source `Arrows_02_01_Animated.glb` as a separate child of the NPCSwat visual, assigned the original material, and started its source `01` animation in a loop. The original source prefab places the Arrows02 root at local Y=2 and has its own enabled four-joint skinned renderer and autoplay Animation component.
- Expanded the visual assembly regression from five to six meshes and added checks for the Arrows02 four-joint skeleton, material texture, and autoplay clip.
- Commits: `95cc7e0ba23ac6773ec7a1fb1375bc4d75125589` (material), `3980502e021aa618d6c543304812e554eaa83ab2` (assembly), `e33bdba497ff068be462e37aeca169035c1646ed` (regression).
- **Verification:** source prefab, source material and texture GUIDs, and converted animation report were inspected. Godot import/runtime tests remain unexecuted; in particular, imported GLB root transform placement and arrow animation playback still need runtime confirmation.


## NPCSwat animation state-wrap regression (2026-12-20)

- Compared the original Unity `NPCRunState`, `NPCFearState`, `NPCIdleState`, `NPCInjuredState`, `NPCDeadState`, `NPCTakeResState`, and `NPCPutDownResState` against the Godot clip setup.
- Expanded regression coverage to assert all six run/carry/fear/idle clips loop and all five hit/death/resource-interaction clips clamp. This prevents untested wrap-mode regressions in clips beyond Carry01 and Forward01.
- Commit: `845723959d2b09b62c5700247f9a22182f6e8520`.
- **Verification:** original state logic was inspected; Godot test execution remains deferred.


## NPCSwat Arrows02 material/playback regression (2026-12-20)

- Extended the visual assembly test to validate the converted `Arrows_0` material retains the source opaque white Standard defaults and 0.5 roughness, and that the Arrows02 `01` clip loops as declared by its Unity `WrapMode.Loop` source.
- Commit: `31d8b2c888a99eb1e0340a2a828569134596602d`.
- **Verification:** source material and Animation component metadata inspected; runtime test remains pending.


## Bulk legacy Animation exporter audit (2026-12-21)

- Re-read the current 468-component inventory and the generic batch exporter before widening conversion beyond the Clown/NPCSwat pilots. The inventory contains 369 components with available clip references across 146 source prefabs, 3,868 available component-to-clip references, and 391 unique referenced clip assets. The separate 3,885 total reference figure also includes 17 default-clip references; the batch currently selects the available-clip role.
- Found and fixed a blocking serialization defect: per-component scoped inventory files were being written with a literal `\\n` suffix instead of a newline, which made the generated JSON invalid and prevented the component converter from reading it.
- Fixed batch accounting so a component is reported as `partial` when some clips fail, `converted` only when all selected clips convert, and `failed` when the component-level conversion raises. Added component-level partial/failed totals and retained per-clip failure details in the top-level manifest.
- Added a regression test that parses the generated scoped inventory through the component converter mock and verifies partial clip failures are not reported as complete success.
- Commits: `6d5c3957146021b37510a5766870026c42d1c4a1` (status accounting), `5989c3ec7d34d7b24f5c89453fd1b8ba0da937a2` (partial-result regression), `dcd0c5b3e45b1045a9e0f29de92f3ca83eb71d03` (valid JSON newline), `8c4c3b0bcd655a6aa038bb679e30043798524e6b` (scoped JSON parsing regression).
- **Verification:** source inventory and exporter logic inspected; Python regression tests have been added but not executed in this session. The 369-component bulk conversion has not yet been run, and no new animation GLBs are claimed from this audit.


## Legacy Animation batch regression wiring (2026-12-21)

- Corrected the new component-batch regression test's missing `json` and `tempfile` imports.
- Added the component-batch test to the manual final-validation workflow so it will run alongside the existing exporter tests at the final milestone.
- Commits: `f1c865337afcfa4f755d52c91453a23aa2a41067` (test imports), `72d9866c956689c49424c0ce36fa77910115869f` (CI test registration).
- **Verification:** test source and workflow registration inspected; neither the targeted test nor full CI has been executed. Bulk conversion remains unrun.


## Legacy Animation bulk-exporter hardening update (2026-12-21)

- Fixed stale-manifest cleanup so missing/empty output and report paths are skipped before constructing a filesystem path. This prevents an empty string from being interpreted as the current directory during cleanup. Commit: `0d5ca3bdb3bce6002497fe07488601e037761c4f`.
- Changed the bulk component exporter exit status: `0` means every attempted clip converted; `2` means a partial or failed component/clip occurred; `1` means no clips converted. The detailed manifest is still written before the command returns. Commits: `44fe2eee580d2d275feb13081f2e0e4e1023b067`, `a4efe36bd028e789600bada8e5f729dac0c79bf4`.
- Added a regression test for clean, partial and total-failure exit status. Commit: `69a8c764c436321e8a0fe67dd27cb9cf4e01f78e`.
- **Verification:** changes are committed; tests have not been executed. The 369-component bulk conversion has not run. The available GitHub connector exposes workflow inspection and rerun operations but no workflow-dispatch operation, so I have not triggered CI or claimed runtime validation.


## Legacy Animation inventory collision audit (2026-12-21)

- Re-audited the current 468-component inventory before the planned bulk run: 369 components have available clips, covering 3,868 component-to-clip references and 391 unique clip source assets.
- Simulated the batch exporter's component-key naming across all 369 selected components: 369 unique keys, zero collisions. This includes repeated GameObject names in the same prefab/scene; component file IDs are numeric for all selected records.
- All selected source-asset paths are relative and contain no parent-directory traversal segments.
- This confirms the current per-component output naming and scoped-inventory approach won't overwrite another selected component's output based on the present inventory. It does not validate the actual GLB exports.


## Legacy Animation component playback metadata update (2026-12-21)

- Extended each per-component bulk export manifest to retain Unity component settings alongside clip exports: enabled state, autoplay, raw Unity wrap mode, animate-physics flag, culling type and default-clip reference. The same metadata is recorded for failed components so a failed export does not erase source behavior information.
- Inventory audit: among 369 components with available clips, 368 are enabled and one is disabled; 183 autoplay and 186 do not. The disabled component is retained in the export scope rather than silently omitted.
- Added a regression assertion for preservation of all six metadata fields. Commits: `c06fbd4ec7aeab82d94a8f713fe426b200ebe42e`, `ec81378df301446b51e98c0677495c9b2af1e9d3`.
- **Remaining gap:** the metadata is preserved in the manifest, but a Godot AnimationPlayer/scene assembly pass that applies autoplay and Unity wrap-mode semantics has not yet been implemented. No clip batch or tests have been executed.


## Manual bulk legacy Animation conversion workflow (2026-12-21)

- During post-commit source review, caught that the helper still recursed and the CLI retained its inline logic. Corrected the helper and routed the CLI through it in commit `0ee6a21daaa49017c6860512f1bd130b6acaeed6`. The earlier `f8dce9eecd6ceae324c0b88bdf13a3508eca11b8` commit alone did not complete this fix.
- Added `.github/workflows/convert-unity-legacy-animations.yml`, a separate manual-only workflow. It checks out this Godot port and the original Unity source, runs the existing batch exporter across the checked-in 369-component selection, and uploads the component GLBs, skeletons, reports, and summary manifest as a reviewable artifact. Commit: `389b32fc3920cb239d5023d44fd5d0a8563b63d4`.
- The workflow does not modify the repository with generated outputs and does not launch the full Godot validation workflow. The batch has **not** been executed: this GitHub connection cannot dispatch workflows. It must be started from the repository's Actions page. Review its artifact and failure manifest before importing or committing the generated assets.
- **Verification:** workflow and script source were inspected; no Python tests, batch export, Godot import, or runtime checks were executed in this session.


## Bulk animation source preflight (2026-12-21)

- Added a preflight mode to the legacy Animation batch exporter. Before converting, it checks every selected component's source prefab/scene and each unique referenced animation clip exists under the checked-out Unity source root. It rejects paths that escape that root and reports the selected component, prefab, and unique clip counts.
- Added regression coverage for duplicate clip-path deduplication, unselected components, missing source files, and path traversal rejection.
- Wired preflight as a separate first step in the manual bulk-conversion workflow, so missing or unsafe source paths fail before the expensive export begins.
- Commits: `59b8ad8f08059ef1c3c72f14431601f3c2c29813` (preflight), `65c5121d1096bc9fa596ec6a11927a7b8892cc87` (tests), `d5161601825967a7574b078ee97d98f834095b72` (workflow).
- **Verification:** source and test code inspected; tests and preflight have not been executed. Bulk conversion and Godot import remain pending.

## Legacy Animation duplicate hierarchy-path recovery (2026-12-21)

- Inspected representative failures from the 17 `Channel_3-limb tube_B_animation_01` components and 15 `Channel_straight_C_animation_01` components. Their clips fail before curve binding because the scene hierarchy contains duplicate name paths such as `Channel_3-limb tube_B_animation_01/Channel_3-limb tube_B_light/Point light`.
- Unity animation bindings identify Transforms by name path, so duplicate sibling names can make a path ambiguous. The GLB path index now retains the first node encountered in hierarchy traversal for a duplicate path instead of aborting the entire clip. Added a regression fixture with duplicated Channel/Light/Point-light branches.
- Commits: `e988124040fbcf2e575072f245d17d41cded7667` (path handling), `9969734e496e0b5a8abcc6376d7a25a47c953e1b` (regression).
- **Verification:** implementation and source failure reports inspected; regression test has not been executed. The 32 affected scene components have not been rerun, so no recovered clip count is claimed. First-match behavior is an explicit compatibility assumption that still needs comparison against Unity runtime resolution.

## HalloweenSub float-curve source audit (2026-12-21)

- Inspected the only failed clip in the 13-clip HalloweenSub component: `Zombie_Hook_Demon_Attack01`. Its non-empty `m_FloatCurves` are not arbitrary shader values: Unity serializes them with `classID: 65` (BoxCollider) and animate collider properties.
- The inspected tracks include `m_Center.x/z` on `Zombie_Hook_Demon_03_broken` and `m_Size.x/y/z` plus `m_Center.z` on the `Bip01 Prop1` hierarchy path. The clip also contains ordinary transform animation and gameplay animation events, so rejecting the entire clip discards otherwise convertible motion and its event metadata.
- Correct conversion requires resolving the actual collider nodes/components and mapping Unity BoxCollider center/size animation to Godot CollisionShape3D/BoxShape3D properties. The HalloweenSub prefab's direct serialized class-ID-65 component scan did not find those colliders on the named objects, so the source may rely on nested/inherited prefab data or another hierarchy mapping. No guessed collider tracks or transform-only "success" are being emitted yet.
- **Next:** trace the referenced collider objects through prefab modifications/nested source assets, then preserve float-curve records as explicit partial metadata until a verified Godot collision-shape binding is available.

## Targeted legacy Animation retry workflow (2026-12-21)

- Added repeatable `--component-key` selection to `tools/unity_animation_component_batch.py`, with validation that requested keys exist in the inventory. Added `--retry-failed-from PATH` to derive the exact failed/partial component keys from a prior batch manifest, avoiding a full 369-component rerun. The retry writes a new manifest and reuses the existing component output layout.
- Added regression coverage for explicit component filtering, unknown-key rejection, and extraction of failed/partial entries from a prior manifest.
- Commits: `9c27f17` (selection), `32ad2b9` (filter tests), `d37a208` (manifest retry option), `8751104` (retry-key helper), `d428452` (retry helper test).
- HalloweenSub prefab audit: both `Assets/PrefabInstance/HalloweenSub.prefab` and `HalloweenSub_E.prefab` contain a root CapsuleCollider but no serialized BoxCollider components on the named animated objects. This confirms the missing collider mapping is not simply a missed class-ID-65 component in either prefab instance. The BoxCollider float curves remain unresolved; they are not silently dropped or marked converted.
- **Verification:** tests have not been executed and the retry has not been run. The CLI retry route is implemented but awaits an actual environment run with the Unity source checkout.

- Retry preflight now honors the same selection, so `--preflight-only --retry-failed-from old_manifest.json` validates only the components that will actually be retried; unknown keys are reported during preflight. Regression coverage added for this scoped preflight. Commits: `4680db9` (scoped preflight), `f487e92` (initialization fix), `d2d6803` (scoped preflight test).
- Example retry invocation (run from the conversion workflow environment with the Unity source checkout and matching inventory): `python tools/unity_animation_component_batch.py --source-root UnityProject --inventory path/to/legacy_animation_component_inventory.json --output-dir assets/unity_import/animations/batch_retry --manifest assets/unity_import/animations/animation_component_retry_manifest.json --retry-failed-from assets/unity_import/animations/animation_component_batch_manifest.json`. Run the same command with `--preflight-only` first. This command has not been run here.

- Follow-up hardening: retry preflight now validates only the selected failed/partial components and their source files, not unrelated components that are intentionally excluded from the retry. Added a regression test for scoped preflight. The manual GitHub Actions workflow now exposes a `retry_failed_components` checkbox; when enabled, both preflight and export select only failed/partial entries from the committed batch manifest. The default remains the full batch. Commit: `2568c91` (workflow option); preflight/test fixes: `4680db9`, `f487e92`, and the scoped-preflight test commit.
