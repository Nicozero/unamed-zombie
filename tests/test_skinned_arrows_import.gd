extends SceneTree

const ASSET_PATH := "res://assets/unity_import/meshes/skinned/Arrows.glb"
const EXPECTED_BONES := ["Dummy_Root", "Dummy_Rotate", "Dummy_Move02", "Bone_Move01"]


func _initialize() -> void:
    if not FileAccess.file_exists(ASSET_PATH):
        print("SKIP: Arrows skinned GLB has not been generated yet.")
        quit(0)
        return

    var packed := load(ASSET_PATH) as PackedScene
    assert(packed != null, "Arrows GLB must import as a PackedScene")
    var instance := packed.instantiate()
    var skeletons: Array[Skeleton3D] = []
    var meshes: Array[MeshInstance3D] = []
    _collect_nodes(instance, skeletons, meshes)

    assert(skeletons.size() == 1, "Arrows GLB must import exactly one Skeleton3D")
    assert(meshes.size() == 1, "Arrows GLB must import exactly one MeshInstance3D")

    var skeleton := skeletons[0]
    assert(skeleton.get_bone_count() == EXPECTED_BONES.size(),
        "Imported skeleton must contain four renderer-ordered joints")
    var actual_names: Array[String] = []
    for bone_index in skeleton.get_bone_count():
        actual_names.append(skeleton.get_bone_name(bone_index))
    for expected_name in EXPECTED_BONES:
        assert(actual_names.has(expected_name),
            "Imported skeleton is missing joint: " + expected_name)

    var mesh_instance := meshes[0]
    assert(mesh_instance.mesh != null, "Arrows MeshInstance3D must contain a mesh")
    assert(mesh_instance.mesh.get_surface_count() > 0,
        "Arrows mesh must contain at least one surface")
    assert(mesh_instance.skin != null, "Arrows MeshInstance3D must have a Skin resource")

    print("PASS: Arrows GLB imported with four joints, a mesh surface, and a Skin resource.")
    instance.free()
    quit(0)


func _collect_nodes(node: Node, skeletons: Array[Skeleton3D],
        meshes: Array[MeshInstance3D]) -> void:
    if node is Skeleton3D:
        skeletons.append(node as Skeleton3D)
    if node is MeshInstance3D:
        meshes.append(node as MeshInstance3D)
    for child in node.get_children():
        _collect_nodes(child, skeletons, meshes)
