extends SceneTree

const SCENE_PATH := "res://assets/unity_import/meshes/skinned/NPCSwat_H01_Combined.tscn"
const H01_MATERIAL: StandardMaterial3D = preload(
    "res://assets/unity_import/materials/Swat_H01_NPC.tres"
)
const H02_MATERIAL: StandardMaterial3D = preload(
    "res://assets/unity_import/materials/Swat_H02_NPC.tres"
)
const ARROWS_MATERIAL: StandardMaterial3D = preload(
    "res://assets/unity_import/materials/Arrows_0.tres"
)


func _initialize() -> void:
    var packed := load(SCENE_PATH) as PackedScene
    if packed == null:
        push_error("NPCSwat combined visual scene must load")
        quit(1)
        return

    var instance := packed.instantiate()
    root.add_child(instance)
    await process_frame

    var main_skeleton := _find_skeleton(instance)
    if main_skeleton == null:
        push_error("NPCSwat combined visual must contain its main Skeleton3D")
        quit(1)
        return
    if main_skeleton.get_bone_count() < 19 or main_skeleton.find_bone("Bip01 Head") < 0:
        push_error("NPCSwat main skeleton is missing its full H01 rig")
        quit(1)
        return

    var animation_player := instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
    if animation_player == null or animation_player.get_animation_list().size() != 11:
        push_error("NPCSwat combined visual must expose all 11 source Animation clips")
        quit(1)
        return
    for clip_name in animation_player.get_animation_list():
        var source_length := float(instance.call("get_source_animation_length", clip_name))
        var combined_animation := animation_player.get_animation(clip_name)
        if source_length <= 0.0 or combined_animation == null or not is_equal_approx(combined_animation.length, source_length):
            push_error("NPCSwat runtime animation length must match its original Unity clip: " + str(clip_name))
            quit(1)
            return
    var looping_source_states: Array[StringName] = [
        &"Carry01", &"Carry02", &"Fear01", &"Forward01", &"Forward02", &"Idle01"
    ]
    for clip_name in looping_source_states:
        if animation_player.get_animation(clip_name).loop_mode != Animation.LOOP_LINEAR:
            push_error("NPCSwat locomotion, idle, and fear states must loop like their original Unity states: " + str(clip_name))
            quit(1)
            return
    var clamped_source_states: Array[StringName] = [
        &"Damage01", &"Death01", &"PutDown01", &"Take_Damage01", &"TakeUp01"
    ]
    for clip_name in clamped_source_states:
        if animation_player.get_animation(clip_name).loop_mode != Animation.LOOP_NONE:
            push_error("NPCSwat hit, death, and resource interaction states must clamp: " + str(clip_name))
            quit(1)
            return
    if not instance.has_method("play_animation") or not instance.has_method("advance_animation"):
        push_error("NPCSwat combined visual must expose animation playback controls")
        quit(1)
        return
    var pose_before: Array[Transform3D] = []
    for bone_index in main_skeleton.get_bone_count():
        pose_before.append(main_skeleton.get_bone_pose(bone_index))
    if not bool(instance.call("play_animation", "Carry01", 0.0)):
        push_error("NPCSwat must be able to play the source Carry01 animation")
        quit(1)
        return
    instance.call("advance_animation", 0.5)
    var changed_bones := _count_changed_bones(main_skeleton, pose_before)
    if changed_bones < 2:
        push_error("NPCSwat Carry01 must propagate animation through multiple shared H01 bones; changed " + str(changed_bones))
        quit(1)
        return
    animation_player.stop()

    if H01_MATERIAL.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or H02_MATERIAL.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
        push_error("NPCSwat Unity Standard materials must remain opaque like their source materials.")
        quit(1)
        return
    if not is_equal_approx(H01_MATERIAL.roughness, 0.5) or not is_equal_approx(H02_MATERIAL.roughness, 0.5):
        push_error("NPCSwat Unity Standard materials must preserve the source default 0.5 smoothness.")
        quit(1)
        return

    if ARROWS_MATERIAL.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or not is_equal_approx(ARROWS_MATERIAL.roughness, 0.5) or not ARROWS_MATERIAL.albedo_color.is_equal_approx(Color.WHITE):
        push_error("NPCSwat Arrows_0 material must preserve the original opaque white Standard material defaults.")
        quit(1)
        return

    var meshes: Array[MeshInstance3D] = []
    _collect_meshes(instance, meshes)
    if meshes.size() != 6:
        push_error("NPCSwat combined visual must contain four H01 meshes, one H02 accessory, and the animated Arrows02 mesh")
        quit(1)
        return

    var h01_count := 0
    var h02_count := 0
    var arrows_count := 0
    var h02_mesh: MeshInstance3D
    for mesh in meshes:
        if mesh.mesh == null or mesh.mesh.get_surface_count() == 0 or mesh.skin == null:
            push_error("Every NPCSwat mesh must have geometry and a Skin resource")
            quit(1)
            return
        if mesh.material_override == H01_MATERIAL:
            h01_count += 1
            var linked_skeleton := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
            if linked_skeleton != main_skeleton:
                push_error("Every H01 mesh must use the shared NPCSwat Skeleton3D")
                quit(1)
                return
        elif mesh.material_override == H02_MATERIAL:
            h02_count += 1
            h02_mesh = mesh
        elif mesh.material_override is StandardMaterial3D and mesh.material_override.albedo_texture != null and mesh.material_override.albedo_texture.resource_path.ends_with("/Arrows_0.png"):
            arrows_count += 1
        else:
            push_error("NPCSwat mesh is missing its original Unity material")
            quit(1)
            return

    if h01_count != 4 or h02_count != 1 or arrows_count != 1:
        push_error("NPCSwat visual material assignment counts are incorrect")
        quit(1)
        return

    var arrows_root := instance.get_node_or_null("NPCSwat_Arrows02") as Node3D
    if arrows_root == null:
        push_error("NPCSwat prefab's animated Arrows02 child must be assembled")
        quit(1)
        return
    var arrows_skeleton := _find_skeleton(arrows_root)
    var arrows_player := arrows_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
    if arrows_skeleton == null or arrows_skeleton.get_bone_count() != 4:
        push_error("NPCSwat Arrows02 must preserve its original four-joint skin")
        quit(1)
        return
    if arrows_player == null or not arrows_player.has_animation("01") or arrows_player.current_animation != "01":
        push_error("NPCSwat Arrows02 must autoplay its source animation 01")
        quit(1)
        return
    if arrows_player.get_animation("01").loop_mode != Animation.LOOP_LINEAR:
        push_error("NPCSwat Arrows02 clip 01 must loop like its Unity WrapMode.Loop source")
        quit(1)
        return

    var attachment := main_skeleton.get_node_or_null("H02_Head_Attachment") as BoneAttachment3D
    if attachment == null or attachment.bone_name != "Bip01 Head":
        push_error("H02 accessory must attach to the animated Bip01 Head bone")
        quit(1)
        return

    if h02_mesh == null or not attachment.is_ancestor_of(h02_mesh):
        push_error("H02 skinned mesh must remain beneath the animated head attachment")
        quit(1)
        return

    var accessory_skeleton := _find_skeleton(attachment)
    if accessory_skeleton == null or accessory_skeleton.get_bone_count() != 1:
        push_error("H02 accessory must retain its separate one-bone skeleton")
        quit(1)
        return
    if accessory_skeleton.get_bone_name(0) != "Bone_Swat02_C":
        push_error("H02 accessory joint must match the Unity source")
        quit(1)
        return

    var head_bone := main_skeleton.find_bone("Bip01 Head")
    var original_head_position := main_skeleton.get_bone_pose_position(head_bone)
    var accessory_before := h02_mesh.global_position
    main_skeleton.set_bone_pose_position(
        head_bone, original_head_position + Vector3(0.15, 0.0, 0.0)
    )
    main_skeleton.force_update_all_bone_transforms()
    await process_frame
    var accessory_after := h02_mesh.global_position
    if accessory_before.distance_to(accessory_after) < 0.05:
        push_error("H02 accessory must follow runtime movement of the Bip01 Head bone")
        quit(1)
        return

    main_skeleton.set_bone_pose_position(head_bone, original_head_position)
    main_skeleton.force_update_all_bone_transforms()
    await process_frame

    print("PASS: NPCSwat combines four H01 meshes, the H02 accessory, and animated Arrows02; plays all 11 source clips; and preserves source material and head attachment relationships.")
    instance.free()
    quit(0)


func _find_skeleton(node: Node) -> Skeleton3D:
    if node is Skeleton3D:
        return node as Skeleton3D
    for child in node.get_children():
        var found := _find_skeleton(child)
        if found != null:
            return found
    return null


func _count_changed_bones(skeleton: Skeleton3D, previous_poses: Array[Transform3D]) -> int:
    if previous_poses.size() != skeleton.get_bone_count():
        return 0
    var changed := 0
    for bone_index in skeleton.get_bone_count():
        if not skeleton.get_bone_pose(bone_index).is_equal_approx(previous_poses[bone_index]):
            changed += 1
    return changed


func _collect_meshes(node: Node, output: Array[MeshInstance3D]) -> void:
    if node is MeshInstance3D:
        output.append(node as MeshInstance3D)
    for child in node.get_children():
        _collect_meshes(child, output)
