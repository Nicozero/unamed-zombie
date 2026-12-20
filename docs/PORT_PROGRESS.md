# Godot 4.7.2 Port — Authoritative Progress Tracker

**Destination:** `Nicozero/unamed-zombie`, branch `godot-4.7.2-port`  
**Source:** `ShadowOsmium/COM-Zombies-2-Overhauled`  
**Last updated:** 2026-12-20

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
| Static mesh conversion | 1,005 of 1,302 source mesh assets converted to GLB; 49 legacy index-format omissions were recovered; 30 remaining skipped records have empty geometry data | **Verified conversion batch** |
| Skinned mesh inventory | 267 meshes inventoried; all 267 skin-record counts match vertex counts; 248 have renderer references in scanned prefabs/scenes, 19 have no discovered reference; 559 renderer references recorded | **Verified inventory** |
| Skinned GLB pilot | Arrows (66 vertices/4 joints) and Cowboy H01 (144 vertices/2 joints) exported; bind-pose hierarchy errors below 0.000001 | **Exporter structural validation passed; Godot import test pending** |
| Cowboy full-body skin | 256 vertices/19 joints; first prefab instance has maximum bind-pose mismatch 0.000796, above the 0.0001 acceptance threshold. The alternate `Cowboy_2_0.prefab` audit produced the same per-joint errors, so choosing the duplicate prefab instance does not resolve it. The offending upper-body branches include serialized local rotation offsets on `Bip01 Spine` (Euler hint approximately 0.0456° on two axes) and `Spine_00` (approximately -90.00303° rather than -90°). These are plausible causes of the small matrix discrepancy, but bind-pose provenance has not yet been proven. Keep the mesh blocked pending a controlled rest-pose comparison; do not relax the tolerance merely to force export. | **Blocked pending bind-pose provenance/rest-pose comparison** |
| Animations | Source contains 395 animation clips; original animation conversion/reconstruction is not complete | **Not complete** |
| Visual assets | Original character models, source map meshes, materials/textures and effects are not yet comprehensively converted; procedural placeholders remain | **Not complete** |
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

Pilot outputs:

| Source mesh | Vertices | Joints | Bind-pose max error | Output |
|---|---:|---:|---:|---|
| `Assets/Mesh/Arrows.asset` | 66 | 4 | 0.0000004681 | `assets/unity_import/meshes/skinned/Arrows.glb` |
| `Assets/Mesh/Avatar_Cowboy_H_01.asset` | 144 | 2 | 0.0000008481 | `assets/unity_import/meshes/skinned/Cowboy_H01.glb` |
| `Assets/Mesh/Avatar_Cowboy_H_Body_3.asset` | 256 | 19 | 0.0007963515 in `Cowboy_2.prefab` | Not exported; both prefab instances have the same small mismatch |

The exporter currently converts vertex streams, normals, tangents, UV channels, indices, skin weights/joints, joint hierarchy and inverse bind matrices for the validated pilot format. It is not yet approved for batch conversion of all 267 skinned meshes.

## Next work, in dependency order

1. Investigate why both Cowboy prefab instances produce the same 0.000796 bind-pose discrepancy for a subset of the 19 joints. Inspect prefab overrides and source mesh bind-pose provenance; do not relax the tolerance to hide a mismatch.
2. Run the Godot 4.7.2 import checks for both generated GLBs. Confirm imported Skeleton3D, joint names, MeshInstance3D, Skin and surfaces. Then add a controlled deformation/rest-pose check.
3. Inspect the generated meshes in Godot for winding, normals, tangents, UV orientation, scale and skeleton alignment. Structural GLB validity alone is insufficient.
4. Expand exporter tests and source-format coverage before enabling conversion of more skinned meshes. Preserve source renderer joint order and actual Transform hierarchy; reject unresolved or inconsistent bind poses.
5. Group remaining skinned meshes by rig/renderer pattern and convert validated groups, not all assets blindly.
6. Build the animation/rig conversion path from serialized Unity animation clips and prefab Transform hierarchies; no FBX/controller pipeline is assumed.
7. Continue the remaining model/material/texture/VFX/audio migration and replace procedural visual placeholders.
8. Complete source-to-Godot parity audits for remaining mission controllers, optional modes, UI and integration.

## Workflow for each feature or asset batch

1. Inspect the Unity source implementation/data and all relevant prefab/scene dependencies.
2. Inspect the current Godot implementation and identify the exact parity gap.
3. Implement one complete, dependency-aware batch; reuse existing importers and converters.
4. Add regression tests for source parsing and output structure.
5. Run Python tests, Godot 4.7.2 headless import/tests and relevant gameplay smoke tests.
6. Inspect generated artifacts and compare them to source data. Mark runtime/visual checks pending when they have not actually been run.
7. Update this tracker with evidence, remaining gaps and the next concrete batch.

**No overall completion percentage is published.** A single percentage would conceal the very different states of gameplay parity, assets, animation, visuals and optional modes.
