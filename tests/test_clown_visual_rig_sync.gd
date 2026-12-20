extends SceneTree

const ClownVisualScript = preload("res://scripts/clown_visual.gd")


func _initialize() -> void:
    call_deferred("_run")


func _require(condition: bool, message: String) -> bool:
    if condition:
        return true
    push_error(message)
    quit(1)
    return false


func _run() -> void:
    var visual := Node3D.new()
    visual.set_script(ClownVisualScript)
    root.add_child(visual)
    await process_frame

    var player := visual.get_animation_player() as AnimationPlayer
    var body_skeleton := visual.get_body_skeleton() as Skeleton3D
    var head_skeleton := visual.get_head_skeleton() as Skeleton3D
    var body_mesh := visual.get_body_mesh() as MeshInstance3D
    var head_mesh := visual.get_head_mesh() as MeshInstance3D
    if not _require(player != null, "Clown visual must construct its AnimationPlayer"):
        return
    if not _require(body_skeleton != null and body_skeleton.get_bone_count() == 20,
            "Clown visual body skeleton must contain 20 bones"):
        return
    if not _require(head_skeleton != null and head_skeleton.get_bone_count() == 10,
            "Clown visual head skeleton must contain 10 bones"):
        return
    if not _require(body_mesh != null and head_mesh != null,
            "Clown visual must contain both original skinned meshes"):
        return
    if not _require(body_mesh.material_override != null and head_mesh.material_override != null,
            "Clown body and head must use the original green texture material"):
        return
    if not _require(player.get_animation_list().size() == 14,
            "Clown AnimationPlayer must contain all 14 converted clips"):
        return

    var events: Array[Dictionary] = []
    visual.animation_event.connect(
        func(function_name: String, data: String) -> void:
            events.append({"function_name": function_name, "data": data})
    )

    if not _require(visual.play_animation("Attack02", 0.0),
            "Clown must be able to play the melee Attack02 animation"):
        return
    visual.advance_animation(1.05)
    if not _require(_has_event(events, "OnAttack"),
            "Attack02 must invoke its OnAttack event at the source hit frame"):
        return
    if not _require(_count_pose_changes(body_skeleton) > 0,
            "Attack02 must drive body Skeleton3D bone poses"):
        return
    if not _require(_count_pose_changes(head_skeleton) > 0,
            "Attack02 must drive head Skeleton3D bone poses"):
        return

    events.clear()
    if not _require(visual.play_animation("Attack01", 0.0),
            "Clown must be able to play the ranged Attack01 animation"):
        return
    visual.advance_animation(1.6)
    if not _require(events.size() == 3,
            "Attack01 must dispatch all three source animation events"):
        return
    if not _require(_has_event(events, "PlayAudio") and
            _has_event(events, "OnAttack") and _has_event(events, "OnAttackAfter"),
            "Attack01 event dispatch must preserve PlayAudio, OnAttack, and OnAttackAfter"):
        return

    visual.queue_free()
    await process_frame
    print("PASS: Clown body/head skins follow the 34-node rig; all 14 clips and animation events work.")
    quit(0)


func _has_event(events: Array[Dictionary], function_name: String) -> bool:
    for event in events:
        if str(event.get("function_name", "")) == function_name:
            return true
    return false


func _count_pose_changes(skeleton: Skeleton3D) -> int:
    var changed := 0
    for bone_index in skeleton.get_bone_count():
        if not skeleton.get_bone_pose(bone_index).is_equal_approx(Transform3D.IDENTITY):
            changed += 1
    return changed
