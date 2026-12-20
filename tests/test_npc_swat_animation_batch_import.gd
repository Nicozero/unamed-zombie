extends SceneTree

const MANIFEST_PATH := "res://assets/unity_import/animations/npc_swat_animation_batch_manifest.json"
const EXPECTED_SOURCE_ROOT := "Bip01_AnimationRoot/"


func _initialize() -> void:
    call_deferred("_run")


func _require(condition: bool, message: String) -> bool:
    if condition:
        return true
    push_error(message)
    quit(1)
    return false


func _run() -> void:
    if not _require(FileAccess.file_exists(MANIFEST_PATH),
            "NPCSwat animation batch manifest has not been generated"):
        return
    var manifest_variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
    if not _require(manifest_variant is Dictionary,
            "NPCSwat animation batch manifest must be valid JSON"):
        return
    var manifest: Dictionary = manifest_variant
    var exports: Array = manifest.get("exports", [])
    var failures: Array = manifest.get("failures", [])
    if not _require(exports.size() == 11,
            "NPCSwat batch must contain all 11 source Animation component clips"):
        return
    if not _require(failures.is_empty(),
            "NPCSwat animation conversion reported source clip failures: " + str(failures)):
        return

    var rig_path := "res://" + str(manifest.get("skeleton_glb", ""))
    if not _require(FileAccess.file_exists(rig_path),
            "Missing full NPCSwat animation rig: " + rig_path):
        return
    var rig_scene := load(rig_path) as PackedScene
    if not _require(rig_scene != null, "NPCSwat rig must import as PackedScene"):
        return
    var rig_instance := rig_scene.instantiate()
    for required_node in ["Bip01", "Spine_00", "Spine_0", "Head_0",
            "Avatar_Swat_02_H_A_Skin", "Dummy_Swat02_Root", "Bone_Swat02_C"]:
        if not _require(rig_instance.find_child(required_node, true, false) != null,
                "NPCSwat animation rig is missing source Transform " + required_node):
            rig_instance.free()
            return
    rig_instance.free()

    var imported_count := 0
    for export_entry in exports:
        var clip_name := str(export_entry["name"])
        print("CHECK: importing NPCSwat animation ", clip_name)
        var scene_path := "res://" + str(export_entry["output"])
        var report_path := "res://" + str(export_entry["report"])
        if not _require(FileAccess.file_exists(scene_path),
                "Missing converted NPCSwat clip: " + scene_path):
            return
        if not _require(FileAccess.file_exists(report_path),
                "Missing NPCSwat clip report: " + report_path):
            return

        var report_variant = JSON.parse_string(FileAccess.get_file_as_string(report_path))
        if not _require(report_variant is Dictionary,
                "Invalid animation report: " + report_path):
            return
        var report: Dictionary = report_variant
        var unbound_curves: Array = report.get("unbound_curves", [])
        if not _require(unbound_curves.size() == int(report.get("unbound_curve_count", -1)),
                clip_name + " unbound curve count does not match its explicit source report"):
            return
        if not _require(unbound_curves.is_empty() or bool(report.get("allow_unbound_curves", false)),
                clip_name + " contains unbound curves without explicit opt-in"):
            return
        for unbound in unbound_curves:
            var unbound_path := str(unbound.get("unity_path", ""))
            var known_missing_helper := unbound_path.ends_with("/Bip01 L Clavicle/Bip01") or \
                unbound_path.ends_with("/Bip01 R Clavicle/Bip01") or \
                unbound_path.ends_with("/Head_0/Bip01")
            if not _require(known_missing_helper,
                    clip_name + " has an unreviewed unbound source hierarchy path: " + unbound_path):
                return
            if not _require(["translation", "rotation", "scale"].has(str(unbound.get("target_path", ""))) and
                    int(unbound.get("source_key_count", 0)) > 0,
                    clip_name + " unbound curve is missing its property or source key audit"):
                return

        var packed := load(scene_path) as PackedScene
        if not _require(packed != null,
                "Converted NPCSwat clip must import as PackedScene: " + scene_path):
            return
        var instance := packed.instantiate()
        var player := instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
        if not _require(player != null,
                "Converted NPCSwat clip has no AnimationPlayer: " + scene_path):
            instance.free()
            return

        var animation: Animation
        for candidate_name in player.get_animation_list():
            if str(candidate_name) == clip_name:
                animation = player.get_animation(candidate_name)
                break
        if not _require(animation != null,
                "AnimationPlayer is missing clip " + clip_name):
            instance.free()
            return
        if not _require(absf(animation.length - float(report["duration"])) <= 0.001,
                clip_name + " imported animation duration differs from its original Unity clip"):
            instance.free()
            return

        var imported_paths := {}
        for track_index in animation.get_track_count():
            var path := str(animation.track_get_path(track_index))
            imported_paths[path] = true
        # Godot may retain a source-bound path even when its source curves
        # are constant and therefore absent from animated_paths. Validate
        # imported tracks against all converter-resolved node bindings.
        var source_bindings: Array = report.get("node_path_bindings", [])
        var source_paths := {}
        for binding in source_bindings:
            source_paths[str(binding.get("unity_path", ""))] = true
        for imported_path in imported_paths.keys():
            var found_source := false
            for source_path in source_paths.keys():
                var expected_suffix := EXPECTED_SOURCE_ROOT + str(source_path)
                if str(imported_path).ends_with(expected_suffix):
                    found_source = true
                    break
            if not _require(found_source,
                    clip_name + " imported an unrecognized animation path " + str(imported_path)):
                instance.free()
                return

        # Check both directions: no unexpected imported tracks AND no missing
        # source-animated paths. The previous one-way check could pass when a
        # valid but important limb track was silently absent from the GLB.
        var animated_paths: Array = report.get("animated_paths", [])
        if not _require(animated_paths.size() == int(report.get("animated_path_count", -1)),
                clip_name + " animated path count does not match its source report"):
            instance.free()
            return
        for source_path_value in animated_paths:
            var source_path := str(source_path_value)
            if not _require(source_paths.has(source_path),
                    clip_name + " source animated path has no resolved GLB binding: " + source_path):
                instance.free()
                return
            var expected_suffix := EXPECTED_SOURCE_ROOT + source_path
            var found_imported_track := false
            for imported_path in imported_paths.keys():
                if str(imported_path).ends_with(expected_suffix):
                    found_imported_track = true
                    break
            if not _require(found_imported_track,
                    clip_name + " is missing imported tracks for source-animated path " + source_path):
                instance.free()
                return

        var events: Array = report.get("events", [])
        if not _require(int(report.get("event_count", 0)) == events.size(),
                clip_name + " event count does not match its preserved event metadata"):
            instance.free()
            return
        imported_count += 1
        print("PASS: ", clip_name, " — ", animation.get_track_count(),
            " imported tracks, ", imported_paths.size(), " distinct paths, ",
            events.size(), " preserved source events.")
        instance.free()

    if not _require(imported_count == exports.size(),
            "Not every converted NPCSwat clip passed import validation"):
        return
    print("PASS: imported all ", imported_count,
        " NPCSwat Animation clips; 0 conversion failures.")
    quit(0)
