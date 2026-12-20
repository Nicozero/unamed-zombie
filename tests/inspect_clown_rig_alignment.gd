extends SceneTree

const RIG_SCENE := "res://assets/unity_import/animations/Zombie_Clown_Walk01.glb"
const BODY_SCENE := "res://assets/unity_import/meshes/skinned/Zombie_Clown_H_Body.glb"
const HEAD_SCENE := "res://assets/unity_import/meshes/skinned/Zombie_Clown_H_Head.glb"


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    var rig_packed := load(RIG_SCENE) as PackedScene
    var body_packed := load(BODY_SCENE) as PackedScene
    var head_packed := load(HEAD_SCENE) as PackedScene
    if rig_packed == null or body_packed == null or head_packed == null:
        push_error("Clown rig/body/head GLB scenes must all import before alignment inspection")
        quit(1)
        return

    var rig := rig_packed.instantiate()
    var body := body_packed.instantiate()
    var head := head_packed.instantiate()
    root.add_child(rig)
    root.add_child(body)
    root.add_child(head)

    print("Clown rig root: ", rig.name, " transform=", rig.transform)
    var animation_player := rig.find_child("AnimationPlayer", true, false) as AnimationPlayer
    if animation_player != null:
        print("Clown AnimationPlayer: path=", rig.get_path_to(animation_player),
            " root_node=", animation_player.root_node,
            " animations=", animation_player.get_animation_list())
    else:
        print("Clown rig scene has no AnimationPlayer")

    var rig_root_bone := rig.find_child("Bip01", true, false) as Node3D
    var rig_spine := rig.find_child("Bip01 Spine", true, false) as Node3D
    print("Rig Bip01 local: ",
        rig_root_bone.transform if rig_root_bone != null else Transform3D.IDENTITY)
    print("Rig Bip01 Spine local: ",
        rig_spine.transform if rig_spine != null else Transform3D.IDENTITY)

    _inspect_skin("body", body, rig)
    _inspect_skin("head", head, rig)

    rig.free()
    body.free()
    head.free()
    print("PASS: Clown rig/skeleton alignment diagnostics completed.")
    quit(0)


func _inspect_skin(label: String, instance: Node, rig: Node) -> void:
    var skeletons: Array[Skeleton3D] = []
    var meshes: Array[MeshInstance3D] = []
    _collect_nodes(instance, skeletons, meshes)
    print("SKIN ", label, " scene_root=", instance.name,
        " root_transform=", (instance as Node3D).transform)
    if skeletons.size() != 1 or meshes.size() != 1:
        print("SKIN ", label, " unexpected node counts skeletons=", skeletons.size(),
            " meshes=", meshes.size())
        return
    var skeleton := skeletons[0]
    var mesh := meshes[0]
    print("SKIN ", label, " skeleton=", skeleton.name,
        " skeleton_transform=", skeleton.transform,
        " mesh=", mesh.name, " mesh_transform=", mesh.transform,
        " skin_bind_count=", mesh.skin.get_bind_count() if mesh.skin != null else -1)
    for bone_index in skeleton.get_bone_count():
        var bone_name := skeleton.get_bone_name(bone_index)
        var rig_node := rig.find_child(bone_name, true, false) as Node3D
        var parent_index := skeleton.get_bone_parent(bone_index)
        var parent_name := skeleton.get_bone_name(parent_index) if parent_index >= 0 else "<root>"
        if rig_node == null:
            print("BONE ", label, " missing in rig: ", bone_name)
            continue
        var rest := skeleton.get_bone_rest(bone_index)
        var local_difference := rest.origin.distance_to(rig_node.transform.origin)
        print("BONE ", label, " index=", bone_index, " name=", bone_name,
            " parent=", parent_name, " rig_parent=", rig_node.get_parent().name,
            " rest_origin=", rest.origin, " rig_local_origin=", rig_node.transform.origin,
            " origin_diff=", local_difference,
            " rest_basis=", rest.basis, " rig_local_basis=", rig_node.transform.basis)


func _collect_nodes(node: Node, skeletons: Array[Skeleton3D],
        meshes: Array[MeshInstance3D]) -> void:
    if node is Skeleton3D:
        skeletons.append(node as Skeleton3D)
    if node is MeshInstance3D:
        meshes.append(node as MeshInstance3D)
    for child in node.get_children():
        _collect_nodes(child, skeletons, meshes)
