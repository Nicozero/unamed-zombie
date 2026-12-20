extends SceneTree

const UnityAssetRegistryScript = preload("res://scripts/unity_asset_registry.gd")

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var registry = UnityAssetRegistryScript.new()
    var cover_guid := "4e947d5f407caae43b5c5f15df885161"
    var menu_guid := "a6a44295d6159024e94e5289632b34eb"
    var mislabeled_box_guid := "8d209ec1d3cd02c49b5a10dc1d5c024d"

    var cover_path := registry.get_path_for_guid(cover_guid)
    if cover_path != "res://assets/unity_import/Assets/Resources/tui/textures/GameCoverUI_1024.png":
        push_error("Unity GUID registry must resolve the original title cover path.")
        quit(1)
        return
    if not registry.load_asset(cover_guid) is Texture2D:
        push_error("Unity GUID registry must load imported cover textures.")
        quit(1)
        return

    if registry.get_path_for_guid(menu_guid) != "res://assets/unity_import/Assets/AudioClip/Menu.mp3":
        push_error("Unity GUID registry must resolve the original menu soundtrack.")
        quit(1)
        return
    if not registry.load_asset(menu_guid) is AudioStream:
        push_error("Unity GUID registry must load imported audio resources.")
        quit(1)
        return

    var corrected_path := registry.get_path_for_guid(mislabeled_box_guid)
    if corrected_path != "res://assets/unity_import/Assets/Texture2D/box.jpg":
        push_error("Unity GUID registry must resolve corrected media extensions from the manifest.")
        quit(1)
        return
    if not registry.load_asset(mislabeled_box_guid) is Texture2D:
        push_error("Unity GUID registry must load JPEG content renamed from a PNG source.")
        quit(1)
        return

    var manual_materials := {
        "8229e1c3c937f77409cb0a96078ef685": {
            "source": "Assets/Material/Avatar_Swat_A_1.mat",
            "path": "res://assets/unity_import/materials/Swat_H01_NPC.tres",
        },
        "73241d970b3f73e4ca1afc7e01cac9a2": {
            "source": "Assets/Material/Avatar_Swat_A_02.mat",
            "path": "res://assets/unity_import/materials/Swat_H02_NPC.tres",
        },
        "11f4d2fcf001119498ffa09acdd4dc70": {
            "source": "Assets/Material/Box_02.mat",
            "path": "res://assets/unity_import/materials/Box_02.tres",
        },
    }
    for guid in manual_materials:
        var entry: Dictionary = manual_materials[guid]
        if registry.get_source_path(guid) != str(entry.source):
            push_error("Manual material GUID did not resolve to its original Unity source path: " + guid)
            quit(1)
            return
        if registry.get_path_for_guid(guid) != str(entry.path):
            push_error("Manual material GUID did not resolve to its converted Godot resource: " + guid)
            quit(1)
            return
        if not registry.load_asset(guid) is Material:
            push_error("Manual converted material could not be loaded: " + guid)
            quit(1)
            return

    if registry.get_unresolved_guids().is_empty():
        push_error("Unity GUID registry must expose unresolved references for conversion follow-up.")
        quit(1)
        return
    print("Unity asset registry checks passed: GUIDs resolve to imported Godot resources.")
    quit(0)
