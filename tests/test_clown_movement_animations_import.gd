extends SceneTree

const WALK_SCENE := "res://assets/unity_import/animations/Zombie_Clown_Walk01.glb"
const WALK_REPORT := "res://assets/unity_import/animations/zombie_clown_walk01_pilot.json"
const ATTACK_SCENE := "res://assets/unity_import/animations/Zombie_Clown_Attack02.glb"
const ATTACK_REPORT := "res://assets/unity_import/animations/zombie_clown_attack02_pilot.json"


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    var has_walk := FileAccess.file_exists(WALK_SCENE)
    var has_attack := FileAccess.file_exists(ATTACK_SCENE)
    if not has_walk and not has_attack:
        print("SKIP: Clown animation GLBs have not been generated yet.")
        quit(0)
        return
    if not has_walk or not has_attack:
        push_error("Clown animation export is incomplete: Walk01 and Attack02 must be generated together.")
        quit(1)
        return
    if not _validate_clip(WALK_SCENE, WALK_REPORT, "Walk01", 20, 0.99, 60, 1500, 0):
        quit(1)
        return
    if not _validate_clip(ATTACK_SCENE, ATTACK_REPORT, "Attack02", 20, 1.56, 63, 3024, 1):
        quit(1)
        return
    print("PASS: Clown Walk01 and Attack02 imported with complete source path coverage.")
    quit(0)


func _validate_clip(
    scene_path: String,
    report_path: String,
    clip_name: String,
    minimum_tracks: int,
    minimum_duration: float,
    source_track_count: int,
    source_key_count: int,
    expected_event_count: int
) -> bool:
    if not FileAccess.file_exists(scene_path):
        push_error(clip_name + " animated GLB is missing: " + scene_path)
        return false
    if not FileAccess.file_exists(report_path):
        push_error(clip_name + " conversion report is missing: " + report_path)
        return false

    var packed := load(scene_path) as PackedScene
    if packed == null:
        push_error(clip_name + " GLB did not import as a PackedScene")
        return false
    var instance := packed.instantiate()
    var player := instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
    if player == null:
        push_error(clip_name + " GLB did not import an AnimationPlayer")
        instance.free()
        return false

    var animation: Animation
    for animation_name in player.get_animation_list():
        if str(animation_name) == clip_name:
            animation = player.get_animation(animation_name)
            break
    if animation == null:
        push_error("Imported AnimationPlayer is missing " + clip_name)
        instance.free()
        return false
    print("Clown " + clip_name + " diagnostics: tracks="
        + str(animation.get_track_count()) + " length=" + str(animation.length))
    var unique_track_paths: Dictionary = {}
    for track_index in range(animation.get_track_count()):
        var track_path := str(animation.track_get_path(track_index))
        var track_type := animation.track_get_type(track_index)
        var key_count := animation.track_get_key_count(track_index)
        print("  track ", track_index, " type=", track_type,
            " path=", track_path, " keys=", key_count)
        if not track_path.contains("Bip01"):
            push_error(clip_name + " has a track outside the Bip01 hierarchy: " + track_path)
            instance.free()
            return false
        unique_track_paths[track_path] = true
    if unique_track_paths.size() < minimum_tracks:
        push_error(clip_name + " imported too few distinct animated paths: "
            + str(unique_track_paths.size()))
        instance.free()
        return false
    if animation.length < minimum_duration:
        push_error(clip_name + " lost source duration: " + str(animation.length))
        instance.free()
        return false

    var report = JSON.parse_string(FileAccess.get_file_as_string(report_path))
    if not report is Dictionary:
        push_error(clip_name + " conversion report is invalid JSON")
        instance.free()
        return false
    if int(report.get("track_count", 0)) != source_track_count:
        push_error(clip_name + " report has unexpected source track count")
        instance.free()
        return false
    if int(report.get("animated_curve_count", 0)) + int(report.get("constant_curve_count", 0)) != source_track_count:
        push_error(clip_name + " source animated/constant curve accounting is incomplete")
        instance.free()
        return false
    if int(report.get("animated_curve_count", 0)) <= 0:
        push_error(clip_name + " source report contains no animated transform curves")
        instance.free()
        return false
    var animated_paths: Array = report.get("animated_paths", [])
    if int(report.get("animated_path_count", -1)) != animated_paths.size():
        push_error(clip_name + " report has an inconsistent animated path list")
        instance.free()
        return false
    # Godot may merge or discard effectively constant tracks during glTF import.
    # Every imported path must map to a source-animated path, but source paths
    # are not required to remain as separate Godot tracks.
    for imported_path in unique_track_paths.keys():
        var found_source_path := false
        for source_path in animated_paths:
            var expected_suffix := "Bip01_AnimationRoot/" + str(source_path)
            if str(imported_path).ends_with(expected_suffix):
                found_source_path = true
                break
        if not found_source_path:
            push_error(clip_name + " imported an unrecognized animation path: " + str(imported_path))
            instance.free()
            return false
    if int(report.get("source_key_count", 0)) != source_key_count:
        push_error(clip_name + " report has unexpected source key count")
        instance.free()
        return false
    if int(report.get("unbound_curve_count", 0)) != 0:
        push_error(clip_name + " report contains unbound transform curves")
        instance.free()
        return false
    if int(report.get("event_count", 0)) != expected_event_count:
        push_error(clip_name + " report has unexpected Unity event count")
        instance.free()
        return false

    var events: Array = report.get("events", [])
    if clip_name == "Attack02":
        if events.size() != 1 or str(events[0].get("function_name", "")) != "OnAttack":
            push_error("Attack02 did not preserve its OnAttack Unity event")
            instance.free()
            return false

    var root_bone := instance.find_child("Bip01", true, false)
    var head_bone := instance.find_child("Bip01 Head", true, false)
    var footsteps := instance.find_child("Bip01 Footsteps", true, false)
    if not root_bone is Node3D or not head_bone is Node3D or not footsteps is Node3D:
        push_error(clip_name + " rig is missing expected Bip01 hierarchy nodes")
        instance.free()
        return false

    print("PASS: Clown " + clip_name + " imported with "
        + str(animation.get_track_count()) + " Godot tracks, "
        + str(animation.length) + " seconds and "
        + str(events.size()) + " Unity events.")
    instance.free()
    return true
