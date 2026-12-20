extends SceneTree

const PILOTS := [
    {
        "name": "Clown body",
        "scene": "res://assets/unity_import/meshes/skinned/Zombie_Clown_H_Body.glb",
        "report": "res://assets/unity_import/meshes/zombie_clown_body_pilot.json",
        "expected_bones": 20,
    },
    {
        "name": "Clown head",
        "scene": "res://assets/unity_import/meshes/skinned/Zombie_Clown_H_Head.glb",
        "report": "res://assets/unity_import/meshes/zombie_clown_head_pilot.json",
        "expected_bones": 10,
    },
]


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    for pilot in PILOTS:
        _validate_pilot(pilot)
    print("PASS: Clown body and head skinned GLBs imported with their renderer bone sets.")
    quit(0)


func _validate_pilot(pilot: Dictionary) -> void:
    var scene_path := str(pilot["scene"])
    var report_path := str(pilot["report"])
    assert(FileAccess.file_exists(scene_path), "Missing " + str(pilot["name"]) + " GLB")
    assert(FileAccess.file_exists(report_path), "Missing " + str(pilot["name"]) + " audit report")

    var report_variant = JSON.parse_string(FileAccess.get_file_as_string(report_path))
    assert(report_variant is Dictionary, str(pilot["name"]) + " report must be valid JSON")
    var report: Dictionary = report_variant
    assert(report.get("validation", {}).get("bind_pose_matrices_match_transform_hierarchy", false),
        str(pilot["name"]) + " bind poses must match the Unity Transform hierarchy")
    assert(report.get("validation", {}).get("rest_pose_deformation_within_export_tolerance", false),
        str(pilot["name"]) + " rest-pose deformation must remain within the documented tolerance")
    assert(float(report.get("bind_pose_matrix_audit", {}).get("max_abs_error", 1.0)) <= 0.001,
        str(pilot["name"]) + " bind-pose matrix error exceeds 0.001")
    assert(float(report.get("rest_pose_deformation_audit", {}).get("max_displacement_units", 1.0)) <= 0.0015,
        str(pilot["name"]) + " rest-pose vertex displacement exceeds 1.5mm")

    var packed := load(scene_path) as PackedScene
    assert(packed != null, str(pilot["name"]) + " GLB must import as PackedScene")
    var instance := packed.instantiate()
    var skeletons: Array[Skeleton3D] = []
    var meshes: Array[MeshInstance3D] = []
    _collect_nodes(instance, skeletons, meshes)

    assert(skeletons.size() == 1, str(pilot["name"]) + " must import one Skeleton3D")
    assert(meshes.size() == 1, str(pilot["name"]) + " must import one MeshInstance3D")
    var skeleton := skeletons[0]
    var mesh_instance := meshes[0]
    assert(skeleton.get_bone_count() == int(pilot["expected_bones"]),
        str(pilot["name"]) + " skeleton bone count mismatch")
    assert(mesh_instance.mesh != null and mesh_instance.mesh.get_surface_count() > 0,
        str(pilot["name"]) + " must contain rendered mesh surfaces")
    assert(mesh_instance.skin != null, str(pilot["name"]) + " must retain its Skin resource")
    assert(mesh_instance.skin.get_bind_count() == int(pilot["expected_bones"]),
        str(pilot["name"]) + " Skin bind count mismatch")

    var imported_names := {}
    for bone_index in skeleton.get_bone_count():
        imported_names[skeleton.get_bone_name(bone_index)] = true
    for joint_name in report.get("joint_order", []):
        assert(imported_names.has(str(joint_name)),
            str(pilot["name"]) + " is missing renderer joint " + str(joint_name))
    assert(imported_names.has(str(report.get("renderer_root_bone", ""))),
        str(pilot["name"]) + " is missing its source root bone")

    print("PASS: ", pilot["name"], " — ", skeleton.get_bone_count(),
        " bones, ", mesh_instance.mesh.get_surface_count(), " surfaces.")
    instance.free()


func _collect_nodes(node: Node, skeletons: Array[Skeleton3D],
        meshes: Array[MeshInstance3D]) -> void:
    if node is Skeleton3D:
        skeletons.append(node as Skeleton3D)
    if node is MeshInstance3D:
        meshes.append(node as MeshInstance3D)
    for child in node.get_children():
        _collect_nodes(child, skeletons, meshes)
