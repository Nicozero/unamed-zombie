extends SceneTree

const ASSET_CASES := [
    {
        "path": "res://assets/unity_import/meshes/skinned/Arrows.glb",
        "bones": ["Dummy_Root", "Dummy_Rotate", "Dummy_Move02", "Bone_Move01"],
        "label": "Arrows",
    },
    {
        "path": "res://assets/unity_import/meshes/skinned/Arrows_02_AnimationReady.glb",
        "bones": ["Bone_Move01", "Dummy_Move02", "Dummy_Root", "Dummy_Rotate"],
        "label": "Arrows_02_AnimationReady",
    },
    {
        "path": "res://assets/unity_import/meshes/skinned/Arrows_02_01_Animated.glb",
        "bones": ["Bone_Move01", "Dummy_Move02", "Dummy_Root", "Dummy_Rotate"],
        "label": "Arrows_02_01_Animated",
    },
    {
        "path": "res://assets/unity_import/meshes/skinned/Swat_H02_NPC.glb",
        "bones": ["Bone_Swat02_C"],
        "label": "Swat_H02_NPC",
    },
    {
        "path": "res://assets/unity_import/meshes/skinned/Swat_H01_Accessory.glb",
        "bones": ["Bip01 Head", "Bip01 Prop1", "Bip01 Prop2", "Bip01 Spine", "Bip01 Spine1", "Bip01 L UpperArm", "Bip01 L Forearm", "Bip01 R Forearm", "Bip01 R UpperArm", "Bip01 Pelvis", "Bip01 R Calf", "Bip01 R Thigh", "Bip01 R Foot", "Bip01 L Calf", "Bip01 L Thigh"],
        "label": "Swat_H01_Accessory",
        "allow_extra_bones": true,
        "required_helper_bones": ["Bip01", "Spine_00", "Spine_0", "Head_0", "Bip01 Neck"],
    },
    {
        "path": "res://assets/unity_import/meshes/skinned/Swat_H01_Body.glb",
        "bones": ["Bip01 Prop1", "Bip01 Prop2", "Bip01 R Forearm", "Bip01 R UpperArm", "Bip01 Spine", "Bip01 Pelvis", "Bip01 Head", "Bip01 R Clavicle", "Bip01 Spine1", "Bip01 L Thigh", "Bip01 R Thigh", "Bip01 R Calf", "Bip01 L UpperArm", "Bip01 L Calf", "Bip01 L Foot", "Bip01 R Foot", "Bip01 L Clavicle", "Bip01", "Bip01 L Forearm"],
        "label": "Swat_H01_Body",
        "allow_extra_bones": true,
        "required_helper_bones": ["Bip01", "Spine_00", "Spine_0", "Head_0", "Bip01 Neck"],
    },
    {
        "path": "res://assets/unity_import/meshes/skinned/Swat_H01_Head.glb",
        "bones": ["Bip01 Head", "Bip01 Prop1", "Bip01 Prop2", "Bip01 Spine", "Bip01 Spine1", "Bip01 L Clavicle", "Bip01 L UpperArm", "Bip01 R Clavicle", "Bip01 R UpperArm", "Bip01 L Forearm", "Bip01 R Forearm"],
        "label": "Swat_H01_Head",
        "allow_extra_bones": true,
        "required_helper_bones": ["Bip01", "Spine_00", "Spine_0", "Head_0", "Bip01 Neck"],
    },
    {
        "path": "res://assets/unity_import/meshes/skinned/Swat_H01_Neck.glb",
        "bones": ["Bip01 Head", "Bip01 L Clavicle", "Bip01 L UpperArm", "Bip01 Prop1", "Bip01 Prop2", "Bip01 R Clavicle", "Bip01 R UpperArm", "Bip01 Spine", "Bip01 Spine1"],
        "label": "Swat_H01_Neck",
        "allow_extra_bones": true,
        "required_helper_bones": ["Bip01", "Spine_00", "Spine_0", "Head_0", "Bip01 Neck"],
    },
    {
        "path": "res://assets/unity_import/meshes/skinned/Cowboy_H01.glb",
        "bones": ["Cowboy_01_C01", "Cowboy_01_C00"],
        "label": "Cowboy_H01",
    },
    {
        "path": "res://assets/unity_import/meshes/skinned/Cowboy_Trap_Broken_01.glb",
        "bones": ["Dummy_Broken_01"],
        "label": "Cowboy_Trap_Broken_01",
    },
    {
        "path": "res://assets/unity_import/meshes/skinned/Cowboy_Trap_Broken_02.glb",
        "bones": ["Dummy_Broken_02"],
        "label": "Cowboy_Trap_Broken_02",
    },
    {
        "path": "res://assets/unity_import/meshes/skinned/Cowboy_Trap_Broken_03.glb",
        "bones": ["Dummy_Broken_03"],
        "label": "Cowboy_Trap_Broken_03",
    },
    {
        "path": "res://assets/unity_import/meshes/skinned/Cowboy_Trap_Broken_04.glb",
        "bones": ["Dummy_Broken_04"],
        "label": "Cowboy_Trap_Broken_04",
    },
    {
        "path": "res://assets/unity_import/meshes/skinned/Cowboy_Trap_Broken_05.glb",
        "bones": ["Dummy_Broken_05"],
        "label": "Cowboy_Trap_Broken_05",
    },
    {
        "path": "res://assets/unity_import/meshes/skinned/Cowboy_Trap_Broken_06.glb",
        "bones": ["Dummy_Broken_06"],
        "label": "Cowboy_Trap_Broken_06",
    },
    {
        "path": "res://assets/unity_import/meshes/skinned/Cowboy_Trap_Broken_07.glb",
        "bones": ["Dummy_Broken_07"],
        "label": "Cowboy_Trap_Broken_07",
    },
]


func _initialize() -> void:
    var tested := 0
    for asset_case in ASSET_CASES:
        if not FileAccess.file_exists(asset_case["path"]):
            print("SKIP: " + asset_case["label"] + " GLB has not been generated yet.")
            continue
        _test_skinned_scene(asset_case)
        tested += 1
    var manifest_path := "res://assets/unity_import/meshes/skinned_batch_export_manifest.json"
    if FileAccess.file_exists(manifest_path):
        var parsed_manifest = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
        assert(parsed_manifest is Dictionary, "Skinned batch export manifest must be valid JSON")
        var exports: Array = parsed_manifest.get("exports", [])
        for item in exports:
            var batch_path := "res://" + str(item["output"])
            assert(FileAccess.file_exists(batch_path),
                "Batch manifest output is missing: " + batch_path)
            _test_skinned_scene({
                "path": batch_path,
                "bones": item["joint_order"],
                "label": str(item["source_mesh"]),
            })
            tested += 1
        print("PASS: Imported " + str(exports.size()) + " bind-pose-validated batch skinned mesh(es).")
    var animated_path := "res://assets/unity_import/meshes/skinned/Arrows_02_01_Animated.glb"
    if FileAccess.file_exists(animated_path):
        if not _test_animation_scene(animated_path):
            quit(1)
            return
    else:
        print("SKIP: Arrows02 animated GLB has not been generated yet.")
    var h02_attachment_ok: bool = await _test_swat_h02_attachment()
    if not h02_attachment_ok:
        quit(1)
        return
    assert(tested > 0, "No skinned GLB pilot assets were available to import.")
    print("PASS: Imported and checked " + str(tested) + " skinned GLB asset(s).")
    quit(0)


func _test_animation_scene(path: String) -> bool:
    var packed := load(path) as PackedScene
    if packed == null:
        push_error("Arrows02 animated GLB must import as a PackedScene")
        return false
    var instance := packed.instantiate()
    var players: Array[AnimationPlayer] = []
    _collect_animation_players(instance, players)
    if players.size() != 1:
        push_error("Arrows02 animated GLB expected one AnimationPlayer, got "
            + str(players.size()))
        instance.free()
        return false
    var player := players[0]
    var animation_names := player.get_animation_list()
    if not animation_names.has("01"):
        push_error("Arrows02 AnimationPlayer is missing Unity clip 01: "
            + str(animation_names))
        instance.free()
        return false
    var animation := player.get_animation("01")
    if animation == null:
        push_error("Unity clip 01 did not import as an Animation resource")
        instance.free()
        return false

    var track_count := animation.get_track_count()
    print("Arrows02 Unity clip 01 diagnostics: tracks=", track_count,
        " length=", animation.length)
    var has_bone_move_translation := false
    var has_dummy_rotate_rotation := false
    var animated_track_count := 0
    for track_index in range(track_count):
        var track_path := str(animation.track_get_path(track_index))
        var track_type := animation.track_get_type(track_index)
        var key_count := animation.track_get_key_count(track_index)
        print("  track ", track_index, " type=", track_type,
            " path=", track_path, " keys=", key_count)
        if key_count > 1:
            animated_track_count += 1
        if track_path.contains("Bone_Move01") and track_type == Animation.TYPE_POSITION_3D:
            has_bone_move_translation = key_count > 1
        if track_path.contains("Dummy_Rotate") and track_type == Animation.TYPE_ROTATION_3D:
            has_dummy_rotate_rotation = key_count > 1

    if not has_bone_move_translation or not has_dummy_rotate_rotation:
        push_error("Unity clip 01 must retain its two non-constant source curves: "
            + "Bone_Move01 translation and Dummy_Rotate rotation")
        instance.free()
        return false
    if animated_track_count < 2:
        push_error("Unity clip 01 imported fewer than two animated tracks")
        instance.free()
        return false
    if animation.length < 0.9:
        push_error("Unity clip 01 lost its one-second source timeline; length="
            + str(animation.length))
        instance.free()
        return false
    print("PASS: Arrows02 Unity clip 01 imported with "
        + str(track_count) + " Godot tracks for both non-constant source curves.")
    instance.free()
    return true


func _collect_animation_players(node: Node, players: Array[AnimationPlayer]) -> void:
    if node is AnimationPlayer:
        players.append(node as AnimationPlayer)
    for child in node.get_children():
        _collect_animation_players(child, players)


func _test_skinned_scene(asset_case: Dictionary) -> void:
    var packed := load(asset_case["path"]) as PackedScene
    assert(packed != null, asset_case["label"] + " GLB must import as a PackedScene")
    var instance := packed.instantiate()
    var skeletons: Array[Skeleton3D] = []
    var meshes: Array[MeshInstance3D] = []
    _collect_nodes(instance, skeletons, meshes)

    assert(skeletons.size() == 1,
        asset_case["label"] + " GLB must import exactly one Skeleton3D")
    assert(meshes.size() == 1,
        asset_case["label"] + " GLB must import exactly one MeshInstance3D")

    var skeleton := skeletons[0]
    var expected_bones: Array = asset_case["bones"]
    if asset_case.get("allow_extra_bones", false):
        assert(skeleton.get_bone_count() >= expected_bones.size(),
            asset_case["label"] + " imported skeleton is missing skin joints")
    else:
        assert(skeleton.get_bone_count() == expected_bones.size(),
            asset_case["label"] + " imported skeleton has an unexpected joint count")
    var actual_names: Array[String] = []
    for bone_index in skeleton.get_bone_count():
        actual_names.append(skeleton.get_bone_name(bone_index))
    for expected_name in expected_bones:
        assert(actual_names.has(expected_name),
            asset_case["label"] + " imported skeleton is missing joint: " + expected_name)
    for helper_name in asset_case.get("required_helper_bones", []):
        assert(_find_named_node(instance, helper_name) != null,
            asset_case["label"] + " imported hierarchy is missing helper Transform: " + helper_name)

    var mesh_instance := meshes[0]
    assert(mesh_instance.mesh != null,
        asset_case["label"] + " MeshInstance3D must contain a mesh")
    assert(mesh_instance.mesh.get_surface_count() > 0,
        asset_case["label"] + " mesh must contain at least one surface")
    assert(mesh_instance.skin != null,
        asset_case["label"] + " MeshInstance3D must have a Skin resource")

    print("PASS: " + asset_case["label"] + " imported with "
        + str(expected_bones.size()) + " joints, a mesh surface, and a Skin resource.")
    instance.free()


func _find_named_node(node: Node, target_name: String) -> Node:
    if node.name == target_name:
        return node
    for child in node.get_children():
        var found := _find_named_node(child, target_name)
        if found != null:
            return found
    return null


func _collect_nodes(node: Node, skeletons: Array[Skeleton3D],
        meshes: Array[MeshInstance3D]) -> void:
    if node is Skeleton3D:
        skeletons.append(node as Skeleton3D)
    if node is MeshInstance3D:
        meshes.append(node as MeshInstance3D)
    for child in node.get_children():
        _collect_nodes(child, skeletons, meshes)


func _test_swat_h02_attachment() -> bool:
    const path := "res://assets/unity_import/meshes/skinned/Swat_H02_NPC_Accessory.tscn"
    var packed := load(path) as PackedScene
    if packed == null:
        push_error("Swat H02 accessory attachment scene must load")
        return false
    var instance := packed.instantiate()
    root.add_child(instance)
    await process_frame

    if instance.name != "Avatar_Swat_02_H_A_Skin" or not instance.position.is_equal_approx(
            Vector3(0.89126015, 0.0061035, -0.0002860589)):
        push_error("Swat H02 attachment root must match the source NPCSwat prefab")
        instance.free()
        return false

    var all_node := instance.get_node_or_null("Dummy_Swat02_All") as Node3D
    var root_node := instance.get_node_or_null("Dummy_Swat02_All/Dummy_Swat02_Root") as Node3D
    var glb_node := instance.get_node_or_null(
        "Dummy_Swat02_All/Dummy_Swat02_Root/Swat_H02_NPC")
    if all_node == null or root_node == null or glb_node == null:
        push_error("Swat H02 source transform chain must be preserved")
        instance.free()
        return false
    if not all_node.scale.is_equal_approx(Vector3(0.7159862, 0.7159862, 0.7159862)):
        push_error("Dummy_Swat02_All scale must match the Unity source")
        instance.free()
        return false
    if not root_node.scale.is_equal_approx(Vector3(1.396675, 1.396675, 1.396675)):
        push_error("Dummy_Swat02_Root scale must match the Unity source")
        instance.free()
        return false

    var skeletons: Array[Skeleton3D] = []
    var meshes: Array[MeshInstance3D] = []
    _collect_nodes(glb_node, skeletons, meshes)
    if skeletons.size() != 1 or skeletons[0].get_bone_count() != 1:
        push_error("Swat H02 attachment must contain its one-bone Skeleton3D")
        instance.free()
        return false
    if skeletons[0].get_bone_name(0) != "Bone_Swat02_C":
        push_error("Swat H02 skeleton joint name must match Unity")
        instance.free()
        return false
    if meshes.size() != 1 or meshes[0].mesh == null:
        push_error("Swat H02 attachment must contain one MeshInstance3D")
        instance.free()
        return false
    if meshes[0].mesh.get_surface_count() == 0 or meshes[0].skin == null:
        push_error("Swat H02 mesh must have a surface and Skin resource")
        instance.free()
        return false
    var swat_material := meshes[0].material_override as StandardMaterial3D
    if swat_material == null or swat_material.albedo_texture == null:
        push_error("Swat H02 original material and albedo texture must be assigned")
        instance.free()
        return false
    if not swat_material.albedo_color.is_equal_approx(Color(0.41176468, 0.41176468, 0.41176468, 1.0)):
        push_error("Swat H02 material tint must match Unity")
        instance.free()
        return false

    print("PASS: Swat H02 accessory preserves its head attachment transforms, one-bone skin, and original material texture.")
    instance.free()
    return true
