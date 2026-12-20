# Unity skinned-mesh conversion audit

Branch: `godot-4.7.2-port`

## Current conversion baseline

The checked-in `assets/unity_import/meshes/conversion_manifest.json` after the legacy-format compatibility fixes reports:

| Result | Count |
|---|---:|
| Converted static meshes | 1,005 |
| Skipped meshes with skinning data | 267 |
| Skipped meshes with no serialized vertex/index payload | 30 |
| Total source mesh assets | 1,302 |

The 49 legacy meshes that were previously rejected for absent index-format and/or submesh base-vertex fields now convert. The GitHub asset-conversion workflow and Godot 4.7.2 headless validation workflow both passed for commit `f3c568619110d7cfbcf71b206d2efa8e28f2011f`.

The 30 empty-data records inspected include zero vertex count, zero data size, and empty index/vertex buffers. They should remain explicitly classified as empty source records rather than being represented by fabricated geometry.

## Source format findings

Inspection of source meshes `Assets/Mesh/Avatar_Cowboy_H_01.asset` and `Assets/Mesh/Avatar_Cowboy_H_02.asset` confirms that the skinning data is serialized in readable Unity YAML:

- `m_Skin` contains one record per vertex, with four `weight[n]` values and four `boneIndex[n]` values.
- `m_BindPose` contains the inverse-bind matrices.
- `m_VertexData` separately describes vertex channels and their streams. In the inspected Cowboy mesh, positions/normals are on stream 0 and UVs are on stream 1.
- Therefore, adding JOINTS_0/WEIGHTS_0 to the current static converter is not sufficient by itself: the converter must read the skin records and bind poses, support the mesh's actual vertex streams, and associate the mesh's bone indices with the correct skeleton.

Inspection of `Assets/PrefabInstance/Wrestler.prefab` found 16 SkinnedMeshRenderer components. Two have direct mesh references and explicit bone lists in the serialized prefab text; other entries include stripped/overridden component records. This confirms that the renderer/prefab relationship is part of the source mapping problem, not just the mesh file.

The source repository contains 395 `.anim` files and no `.fbx` or `.controller` files in the audited tree. Animation and rig extraction must consequently be based on the serialized Unity assets and prefab relationships actually present in the repository, not on an assumed FBX pipeline.

## Required implementation sequence

1. **Inventory mesh-to-renderer links.** Resolve each skinned mesh GUID through its `.meta` file and locate the corresponding SkinnedMeshRenderer references in prefabs/scenes. Preserve source GUIDs and fileIDs.
2. **Extract skeleton hierarchy.** Read each renderer's `m_Bones` and `m_RootBone` references, resolve them to Transform/GameObject records, and preserve parent-child order and local transforms.
3. **Parse skin data.** Parse exactly one four-influence skin record per vertex; validate counts, non-negative finite weights, bone-index bounds, and normalized weights. Preserve the source values and report invalid records instead of silently repairing them.
4. **Parse bind poses and coordinate conversion.** Read all 16 matrix elements for every bind pose. Establish and test the Unity-to-Godot handedness/axis conversion for both skeleton transforms and inverse-bind matrices.
5. **Support vertex streams.** Decode each stream using its own stride and channel offsets. Do not assume all vertex attributes are packed in stream 0.
6. **Emit a skinned glTF asset.** Add JOINTS_0 and WEIGHTS_0 attributes, a skin with inverseBindMatrices, and a node hierarchy whose joint indices match the emitted skeleton. Validate against a small known mesh before batch conversion.
7. **Convert animation clips.** Resolve each clip's animated transform paths against the extracted skeleton; preserve key times, interpolation, rotation/translation/scale channels, and events where the source data provides them.
8. **Batch and verify.** Convert one representative avatar and one boss first. Import them in Godot 4.7.2, inspect bind pose and animated deformation, then expand to all compatible assets. Keep every unsupported case in the manifest with a precise reason.

## Do not do

- Do not export skinned meshes as static geometry and call them converted.
- Do not invent skeleton bone names or map indices by guessed ordering.
- Do not discard bind poses or treat bone indices as scene node IDs.
- Do not mark a mesh converted until the generated skin references valid joints and the asset has passed structural validation.
- Do not silently normalize or clamp malformed source weights without recording the change.

## Next engineering target

Build a read-only inventory tool first: parse all 267 skipped mesh records and report per-file vertex count, skin record count, bind-pose count, maximum referenced bone index, vertex streams, and candidate renderer references. This creates a measurable compatibility matrix before the converter is extended.
