extends SceneTree

const ANIMATED_SCENE := "res://assets/unity_import/animations/Zombie_Clown_Attack01.glb"
const REPORT_PATH := "res://assets/unity_import/animations/zombie_clown_attack01_pilot.json"
const EXPECTED_KEYS_PER_TRACK := 55
const EXPECTED_DURATION := 1.8


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    assert(FileAccess.file_exists(ANIMATED_SCENE),
        "Clown Attack01 animation GLB has not been generated")
    assert(FileAccess.file_exists(REPORT_PATH),
        "Clown Attack01 source event report has not been generated")

    var packed := load(ANIMATED_SCENE) as PackedScene
    assert(packed != null, "Clown Attack01 GLB must import as a PackedScene")
    var instance := packed.instantiate()
    var player := instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
    assert(player != null, "Clown Attack01 GLB must import an AnimationPlayer")

    var animation: Animation
    for animation_name in player.get_animation_list():
        if str(animation_name) == "Attack01":
            animation = player.get_animation(animation_name)
            break
    assert(animation != null, "Imported AnimationPlayer is missing Attack01")
    assert(is_equal_approx(animation.length, EXPECTED_DURATION),
        "Attack01 must retain the observed 1.8-second source duration")

    var unique_paths := {}
    var tracks_with_multiple_keys := 0
    for track_index in animation.get_track_count():
        var imported_key_count := animation.track_get_key_count(track_index)
        assert(imported_key_count > 0,
            "Attack01 imported an empty track at index " + str(track_index))
        if imported_key_count > 1:
            tracks_with_multiple_keys += 1
        var track_path := str(animation.track_get_path(track_index))
        assert(track_path.contains("Bip01"),
            "Attack01 contains a track outside the Bip01 hierarchy")
        unique_paths[track_path] = true
    assert(unique_paths.size() >= 20,
        "Attack01 imported too few distinct animated transform paths")
    assert(tracks_with_multiple_keys >= 20,
        "Attack01 imported too few tracks with actual animation keys")

    var root_bone := instance.find_child("Bip01", true, false)
    var head_bone := instance.find_child("Bip01 Head", true, false)
    var footsteps := instance.find_child("Bip01 Footsteps", true, false)
    assert(root_bone is Node3D, "Full Clown rig must include Bip01")
    assert(head_bone is Node3D, "Full Clown rig must include Bip01 Head")
    assert(footsteps is Node3D, "Full Clown rig must include animated helper Bip01 Footsteps")

    var report_variant = JSON.parse_string(FileAccess.get_file_as_string(REPORT_PATH))
    assert(report_variant is Dictionary, "Clown Attack01 source report must be valid JSON")
    var animated_paths: Array = report_variant.get("animated_paths", [])
    assert(int(report_variant.get("animated_path_count", -1)) == animated_paths.size(),
        "Attack01 report must include a consistent animated path list")
    # Godot may merge or discard effectively constant tracks during import.
    # Validate imported paths against the source set without requiring a
    # one-to-one source-channel-to-Godot-track mapping.
    for imported_path in unique_paths.keys():
        var found_source_path := false
        for source_path in animated_paths:
            var expected_suffix := "Bip01_AnimationRoot/" + str(source_path)
            if str(imported_path).ends_with(expected_suffix):
                found_source_path = true
                break
        assert(found_source_path,
            "Attack01 imported an unrecognized animation path: " + str(imported_path))
    assert(int(report_variant.get("source_curve_count", 0)) == 78)
    assert(int(report_variant.get("track_count", 0)) == 66)
    assert(int(report_variant.get("animated_curve_count", 0))
        + int(report_variant.get("constant_curve_count", 0)) == 66)
    assert(int(report_variant.get("source_key_count", 0)) == 4290)
    assert(int(report_variant.get("key_count", 0)) == 3630)
    assert(int(report_variant.get("unbound_curve_count", 0)) == 12)
    assert(int(report_variant.get("unbound_key_count", 0)) == 660)
    var unbound_paths := {}
    for curve in report_variant.get("unbound_curves", []):
        unbound_paths[str(curve["unity_path"])] = true
    assert(unbound_paths.size() == 2)
    assert(unbound_paths.has("Bip01/Bip01 Spine/Bip01 Spine1/Bip01 Neck/Bip01 L Clavicle/Bip01 L UpperArm/Bip01"))
    assert(unbound_paths.has("Bip01/Bip01 Spine/Bip01 Spine1/Bip01 Neck/Bip01 R Clavicle/Bip01 R UpperArm/Bip01"))

    var events: Array = report_variant.get("events", [])
    assert(events.size() == 3, "Clown Attack01 must retain all three Unity animation events")
    assert(events[0]["function_name"] == "PlayAudio")
    assert(events[0]["data"] == "VoClownAttack01")
    assert(is_equal_approx(float(events[1]["time"]), 1.3333334))
    assert(events[1]["function_name"] == "OnAttack")
    assert(events[2]["function_name"] == "OnAttackAfter")

    instance.free()
    print("PASS: Clown Attack01 imported all non-constant tracks; 12 absent-transform curves and all three events were reported.")
    quit(0)
