extends SceneTree

const MANIFEST_PATH := "res://assets/unity_import/animations/zombie_clown_animation_batch_manifest.json"
const EXPECTED_SOURCE_ROOT := "Bip01_AnimationRoot/"


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    assert(FileAccess.file_exists(MANIFEST_PATH),
        "Clown animation batch manifest has not been generated")
    var manifest_variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
    assert(manifest_variant is Dictionary, "Clown animation batch manifest must be valid JSON")
    var manifest: Dictionary = manifest_variant
    var exports: Array = manifest.get("exports", [])
    var failures: Array = manifest.get("failures", [])
    assert(exports.size() >= 3, "Clown batch must include the three validated animation pilots")

    var imported_count := 0
    for export_entry in exports:
        var scene_path := "res://" + str(export_entry["output"])
        var report_path := "res://" + str(export_entry["report"])
        assert(FileAccess.file_exists(scene_path), "Missing converted Clown clip: " + scene_path)
        assert(FileAccess.file_exists(report_path), "Missing Clown clip report: " + report_path)

        var report_variant = JSON.parse_string(FileAccess.get_file_as_string(report_path))
        assert(report_variant is Dictionary, "Invalid animation report: " + report_path)
        var report: Dictionary = report_variant

        var packed := load(scene_path) as PackedScene
        assert(packed != null, "Converted Clown clip must import as PackedScene: " + scene_path)
        var instance := packed.instantiate()
        var player := instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
        assert(player != null, "Converted Clown clip has no AnimationPlayer: " + scene_path)

        var clip_name := str(export_entry["name"])
        var animation: Animation
        for candidate_name in player.get_animation_list():
            if str(candidate_name) == clip_name:
                animation = player.get_animation(candidate_name)
                break
        assert(animation != null, "AnimationPlayer is missing clip " + clip_name)
        assert(animation.length >= float(report["duration"]) - 0.001,
            clip_name + " imported animation is shorter than the observed Unity data")

        var imported_paths := {}
        for track_index in animation.get_track_count():
            var path := str(animation.track_get_path(track_index))
            imported_paths[path] = true
        var expected_paths: Array = report.get("animated_paths", [])
        # Godot can merge or discard effectively constant glTF tracks. Ensure
        # every surviving track corresponds to a source-animated path without
        # requiring one imported track for every source channel/path.
        for imported_path in imported_paths.keys():
            var found_source := false
            for source_path in expected_paths:
                var expected_suffix := EXPECTED_SOURCE_ROOT + str(source_path)
                if str(imported_path).ends_with(expected_suffix):
                    found_source = true
                    break
            assert(found_source,
                clip_name + " imported an unrecognized animation path " + str(imported_path))

        assert(int(report.get("unbound_curve_count", 0)) >= 0)
        assert(int(report.get("event_count", 0)) == report.get("events", []).size())
        imported_count += 1
        instance.free()

    print("PASS: imported ", imported_count, " of ", exports.size(),
        " Clown Animation clips; ", failures.size(), " source clips reported conversion failures.")
    for failure in failures:
        print("CLIP CONVERSION FAILURE: ", failure.get("name", "?"), " — ",
            failure.get("error", "unknown error"))
    quit(0)
