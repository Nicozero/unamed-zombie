# Unity asset import helper

The Godot gameplay port currently uses procedural placeholder meshes. The original Unity repository contains textures, audio, materials, prefabs, and animation data that need a separate asset migration pass.

The helper copies file formats Godot can import directly, preserves their Unity `Assets/` subfolder layout, and creates a GUID manifest for later material/prefab/animation reconstruction. It does not pretend Unity YAML files are Godot resources.

## Run it

Clone both repositories locally, then run these commands from the Godot project root:

```sh
python3 tools/import_unity_assets.py --source /path/to/COM-Zombies-2-Overhauled --dry-run
python3 tools/import_unity_assets.py --source /path/to/COM-Zombies-2-Overhauled
```

The copy destination defaults to `assets/unity_import/`. It can be changed with `--destination`.

The script copies supported textures, audio, fonts, and model files, then writes `assets/unity_import/unity_asset_manifest.json`. The manifest records copied file paths, sizes, sidecar GUIDs, Unity reference-file counts, the GUID-to-source-path index, and unresolved GUID references.

## What still needs manual conversion

- Unity `.prefab` and `.unity` scene files must be rebuilt as Godot scenes.
- Unity `.mat` materials need Godot materials/shaders and texture references.
- Unity `.anim` and `.controller` files need AnimationPlayer/AnimationTree tracks and state machines.
- Unity serialized `.asset` mesh data and component references are only inventoried; they are not converted into Godot meshes or nodes.
- `.blend` import requires Blender to be installed and configured for Godot. FBX/OBJ/DAE/glTF support depends on the installed Godot importers.

Run the Godot editor after copying so it can import supported source files and generate its `.godot/imported` cache. Keep the Unity source checkout unchanged; the helper only reads it.

## Current branch import status

The first automated import has already been committed to this branch: 445 PNG textures and 240 audio files (685 files, 220,761,125 bytes) are present under `assets/unity_import/Assets/`. The generated manifest reports 25 unresolved Unity GUIDs. The cover artwork and menu soundtrack are wired into the default title screen. Player weapon firing, reload, and body/wood/metal/dirt bullet impacts use imported clips. Enemy and boss voice clips are used for several common attack/special events. Remaining audio and textures still need to be assigned to more enemy actions, HUD elements, materials, animation systems, and audio buses.


## GUID-based resource lookup

The project now includes `scripts/unity_asset_registry.gd`. It resolves original Unity GUIDs through `unity_asset_manifest.json` to the actual imported Godot paths, including files whose extensions were corrected from their binary signatures. Use this registry when rebuilding materials, prefabs, and scene references so source GUIDs remain traceable.
