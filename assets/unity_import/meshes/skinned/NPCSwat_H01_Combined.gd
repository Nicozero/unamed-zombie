extends Node3D
## Combines the original NPCSwat H01 meshes and drives them from the source
## 42-node Unity transform rig. The H02 accessory remains attached to Bip01 Head.

signal animation_finished(animation_name: StringName)

const RIG_SCENE: PackedScene = preload(
    "res://assets/unity_import/animations/NPCSwat/NPCSwat_Carry01.glb"
)
const BODY_SCENE: PackedScene = preload(
    "res://assets/unity_import/meshes/skinned/Swat_H01_Body.glb"
)
const H01_PART_SCENES: Array[PackedScene] = [
    preload("res://assets/unity_import/meshes/skinned/Swat_H01_Accessory.glb"),
    preload("res://assets/unity_import/meshes/skinned/Swat_H01_Head.glb"),
    preload("res://assets/unity_import/meshes/skinned/Swat_H01_Neck.glb"),
]
const H01_MATERIAL: StandardMaterial3D = preload(
    "res://assets/unity_import/materials/Swat_H01_NPC.tres"
)
const H02_SCENE: PackedScene = preload(
    "res://assets/unity_import/meshes/skinned/Swat_H02_NPC_Accessory.tscn"
)
const ARROWS_SCENE: PackedScene = preload(
    "res://assets/unity_import/meshes/skinned/Arrows_02_01_Animated.glb"
)
const ARROWS_MATERIAL: StandardMaterial3D = preload(
    "res://assets/unity_import/materials/Arrows_0.tres"
)
const RESOURCE_BOX_MATERIAL: StandardMaterial3D = preload(
    "res://assets/unity_import/materials/Box_02.tres"
)
const ANIMATION_MANIFEST := "res://assets/unity_import/animations/npc_swat_animation_batch_manifest.json"

var _rig_root: Node3D
var _animation_player: AnimationPlayer
var _main_skeleton: Skeleton3D
var _bone_nodes: Array[Node3D] = []
var _resource_box_attachment: BoneAttachment3D
var _resource_box: MeshInstance3D
var _source_animation_lengths: Dictionary = {}
var _ready_success := false


func _ready() -> void:
    _ready_success = _build_visual()
    if not _ready_success:
        set_process(false)


func _process(delta: float) -> void:
    if _ready_success and _animation_player != null and _animation_player.is_playing():
        advance_animation(delta)


func _build_visual() -> bool:
    _rig_root = RIG_SCENE.instantiate() as Node3D
    if _rig_root == null:
        push_error("NPCSwat Carry01 animation scene must import as Node3D.")
        return false
    _rig_root.name = "NPCSwatAnimationRig"
    add_child(_rig_root)

    var animation_root := _rig_root.find_child("Bip01_AnimationRoot", true, false) as Node3D
    if animation_root == null:
        push_error("NPCSwat animation rig is missing Bip01_AnimationRoot.")
        return false

    var body_root := BODY_SCENE.instantiate() as Node3D
    if body_root == null:
        push_error("NPCSwat H01 body GLB must import as Node3D.")
        return false
    body_root.name = "NPCSwat_H01_Body"
    animation_root.add_child(body_root)

    _main_skeleton = _find_skeleton(body_root)
    if _main_skeleton == null:
        push_error("NPCSwat H01 body GLB did not import a Skeleton3D.")
        return false
    if _main_skeleton.find_bone("Bip01 Head") < 0:
        push_error("NPCSwat H01 skeleton is missing Bip01 Head.")
        return false

    _apply_material(body_root, H01_MATERIAL)
    for part_scene in H01_PART_SCENES:
        if not _attach_skinned_part(part_scene, body_root, _main_skeleton):
            return false

    var head_attachment := BoneAttachment3D.new()
    head_attachment.name = "H02_Head_Attachment"
    head_attachment.bone_name = "Bip01 Head"
    _main_skeleton.add_child(head_attachment)
    head_attachment.add_child(H02_SCENE.instantiate())

    # NPCSwat.prefab has a separate animated Arrows02 child at local Y=2.
    # Its GLB preserves that source hierarchy and the original four-joint skin.
    var arrows_root := ARROWS_SCENE.instantiate() as Node3D
    if arrows_root == null:
        push_error("NPCSwat Arrows02 animated GLB must import as Node3D.")
        return false
    arrows_root.name = "NPCSwat_Arrows02"
    add_child(arrows_root)
    _apply_material(arrows_root, ARROWS_MATERIAL)
    var arrows_player := arrows_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
    if arrows_player == null or not arrows_player.has_animation("01"):
        push_error("NPCSwat Arrows02 must include its original animation clip 01.")
        return false
    var arrows_animation := arrows_player.get_animation("01")
    arrows_animation.loop_mode = Animation.LOOP_LINEAR
    arrows_player.play("01")

    _bone_nodes = _build_bone_map(_main_skeleton, _rig_root)
    var mapped_bones := 0
    for bone_node in _bone_nodes:
        if bone_node != null:
            mapped_bones += 1
    if mapped_bones < 38:
        push_error("NPCSwat animation rig mapped only " + str(mapped_bones) +
            " of the expected source skeleton transforms.")
        return false

    _animation_player = _rig_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
    if _animation_player == null:
        push_error("NPCSwat Carry01 scene has no AnimationPlayer.")
        return false
    if not _build_animation_library():
        return false

    _animation_player.root_node = NodePath("..")
    _animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    _animation_player.callback_mode_method = AnimationMixer.ANIMATION_CALLBACK_MODE_METHOD_IMMEDIATE
    _animation_player.animation_finished.connect(_on_animation_player_finished)
    _animation_player.clear_caches()
    _sync_skeleton()
    return true


func _build_animation_library() -> bool:
    var source_library := _animation_player.get_animation_library("")
    if source_library == null or not source_library.has_animation("Carry01"):
        push_error("NPCSwat Carry01 GLB must provide the default animation library.")
        return false
    var library := source_library.duplicate(true) as AnimationLibrary
    if library == null:
        push_error("Could not duplicate NPCSwat AnimationLibrary.")
        return false
    _animation_player.remove_animation_library("")
    _animation_player.add_animation_library("", library)
    _configure_animation_wrap("Carry01", library.get_animation("Carry01"))

    if not FileAccess.file_exists(ANIMATION_MANIFEST):
        push_error("Missing NPCSwat animation batch manifest.")
        return false
    var manifest_variant = JSON.parse_string(FileAccess.get_file_as_string(ANIMATION_MANIFEST))
    if not manifest_variant is Dictionary:
        push_error("NPCSwat animation batch manifest must be a JSON object.")
        return false
    var exports: Array = manifest_variant.get("exports", [])
    if exports.size() != 11:
        push_error("Expected 11 converted NPCSwat animation clips, found " + str(exports.size()))
        return false

    for entry in exports:
        var clip_name := str(entry.get("name", ""))
        var source_duration := float(entry.get("duration", 0.0))
        if source_duration > 0.0:
            _source_animation_lengths[clip_name] = source_duration
        if clip_name == "Carry01":
            var carry_animation := library.get_animation("Carry01")
            if carry_animation != null and source_duration > 0.0:
                carry_animation.length = source_duration
            continue
        var scene_path := "res://" + str(entry.get("output", ""))
        var packed := load(scene_path) as PackedScene
        if packed == null:
            push_error("Could not load converted NPCSwat clip: " + scene_path)
            return false
        var clip_instance := packed.instantiate()
        var clip_player := clip_instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
        if clip_player == null:
            clip_instance.free()
            push_error("Converted NPCSwat clip has no AnimationPlayer: " + clip_name)
            return false
        var source_animation := clip_player.get_animation(clip_name)
        if source_animation == null:
            clip_instance.free()
            push_error("Converted NPCSwat clip is missing animation: " + clip_name)
            return false
        var animation := source_animation.duplicate(true) as Animation
        clip_instance.free()
        if animation == null:
            push_error("Could not duplicate NPCSwat animation: " + clip_name)
            return false
        if source_duration > 0.0:
            animation.length = source_duration
        _configure_animation_wrap(clip_name, animation)
        var add_error := library.add_animation(clip_name, animation)
        if add_error != OK:
            push_error("Could not register NPCSwat animation " + clip_name + ": " + str(add_error))
            return false

    _animation_player.clear_caches()
    return true


func _configure_animation_wrap(animation_name: StringName, animation: Animation) -> void:
    if animation == null:
        return
    var looping: Array[StringName] = [
        &"Carry01", &"Carry02", &"Fear01", &"Forward01", &"Forward02", &"Idle01"
    ]
    animation.loop_mode = Animation.LOOP_LINEAR if looping.has(animation_name) else Animation.LOOP_NONE


func _build_bone_map(skeleton: Skeleton3D, rig: Node3D) -> Array[Node3D]:
    var name_counts: Dictionary = {}
    for bone_index in skeleton.get_bone_count():
        var bone_name := String(skeleton.get_bone_name(bone_index))
        name_counts[bone_name] = int(name_counts.get(bone_name, 0)) + 1

    var nodes: Array[Node3D] = []
    for bone_index in skeleton.get_bone_count():
        var bone_name := String(skeleton.get_bone_name(bone_index))
        if int(name_counts.get(bone_name, 0)) != 1:
            nodes.append(null)
            continue
        nodes.append(rig.find_child(bone_name, true, false) as Node3D)
    return nodes


func play_animation(animation_name: StringName, custom_blend: float = 0.12,
        custom_speed: float = 1.0, from_end: bool = false) -> bool:
    if _animation_player == null or not _animation_player.has_animation(animation_name):
        return false
    _animation_player.play(animation_name, custom_blend, custom_speed, from_end)
    _animation_player.advance(0.0)
    _sync_skeleton()
    return true


func get_source_animation_length(animation_name: StringName) -> float:
    return float(_source_animation_lengths.get(String(animation_name), 0.0))


func advance_animation(delta: float) -> void:
    if _animation_player == null or not _animation_player.is_playing():
        return
    _animation_player.advance(delta)
    _sync_skeleton()


func _sync_skeleton() -> void:
    if _main_skeleton == null or _bone_nodes.size() != _main_skeleton.get_bone_count():
        return

    # The Unity rig contains helper Transforms between several skinned joints
    # (for example Spine_00/Spine_0 and Head_0). A Skeleton3D bone's local
    # transform is relative to its parent bone, not its immediate source
    # Transform parent. Resolve the full animated hierarchy before deriving
    # the local pose or those helper transforms are silently discarded.
    var skeleton_inverse := _main_skeleton.global_transform.affine_inverse()
    for bone_index in _main_skeleton.get_bone_count():
        var rig_node := _bone_nodes[bone_index]
        if rig_node == null:
            continue

        var parent_bone := _main_skeleton.get_bone_parent(bone_index)
        var rig_local: Transform3D
        if parent_bone >= 0 and parent_bone < _bone_nodes.size() and _bone_nodes[parent_bone] != null:
            rig_local = _bone_nodes[parent_bone].global_transform.affine_inverse() * rig_node.global_transform
        else:
            rig_local = skeleton_inverse * rig_node.global_transform

        var rest := _main_skeleton.get_bone_rest(bone_index)
        _main_skeleton.set_bone_pose(bone_index, rest.affine_inverse() * rig_local)


func attach_resource_box() -> bool:
    if _main_skeleton == null or _main_skeleton.find_bone("Bip01 Prop1") < 0:
        push_error("NPCSwat shared skeleton is missing the Unity Bip01 Prop1 hand attachment.")
        return false
    if is_instance_valid(_resource_box):
        return true

    _resource_box_attachment = BoneAttachment3D.new()
    _resource_box_attachment.name = "Resource_Box_Attachment"
    _resource_box_attachment.bone_name = "Bip01 Prop1"
    _main_skeleton.add_child(_resource_box_attachment)

    _resource_box = MeshInstance3D.new()
    _resource_box.name = "Cube"
    var cube_mesh := BoxMesh.new()
    cube_mesh.size = Vector3.ONE
    _resource_box.mesh = cube_mesh
    _resource_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _resource_box.material_override = RESOURCE_BOX_MATERIAL
    _resource_box_attachment.add_child(_resource_box)
    return true


func remove_resource_box() -> void:
    if is_instance_valid(_resource_box_attachment):
        _main_skeleton.remove_child(_resource_box_attachment)
        _resource_box_attachment.free()
    _resource_box_attachment = null
    _resource_box = null


func has_resource_box() -> bool:
    return is_instance_valid(_resource_box)


func _on_animation_player_finished(animation_name: StringName) -> void:
    animation_finished.emit(animation_name)


func _attach_skinned_part(
    part_scene: PackedScene,
    target_root: Node3D,
    target_skeleton: Skeleton3D,
) -> bool:
    var part_root := part_scene.instantiate()
    var source_skeleton := _find_skeleton(part_root)
    var meshes: Array[MeshInstance3D] = []
    _collect_meshes(part_root, meshes)

    if source_skeleton == null or meshes.size() != 1:
        push_error("NPCSwat skinned part must contain one source Skeleton3D and one MeshInstance3D.")
        part_root.free()
        return false

    var mesh := meshes[0]
    if mesh.skin == null:
        push_error("NPCSwat skinned part has no Skin resource.")
        part_root.free()
        return false

    var remapped_skin := mesh.skin.duplicate() as Skin
    for bind_index in range(remapped_skin.get_bind_count()):
        var bone_name := String(remapped_skin.get_bind_name(bind_index))
        if bone_name.is_empty():
            var source_bone := remapped_skin.get_bind_bone(bind_index)
            if source_bone >= 0 and source_bone < source_skeleton.get_bone_count():
                bone_name = String(source_skeleton.get_bone_name(source_bone))

        var target_bone := target_skeleton.find_bone(bone_name)
        if target_bone < 0:
            push_error("NPCSwat shared skeleton is missing skin joint: " + bone_name)
            part_root.free()
            return false
        remapped_skin.set_bind_bone(bind_index, target_bone)

    mesh.skin = remapped_skin
    mesh.reparent(target_root, false)
    mesh.skeleton = mesh.get_path_to(target_skeleton)
    mesh.material_override = H01_MATERIAL
    part_root.free()
    return true


func _find_skeleton(node: Node) -> Skeleton3D:
    if node is Skeleton3D:
        return node as Skeleton3D
    for child in node.get_children():
        var found := _find_skeleton(child)
        if found != null:
            return found
    return null


func _collect_meshes(node: Node, output: Array[MeshInstance3D]) -> void:
    if node is MeshInstance3D:
        output.append(node as MeshInstance3D)
    for child in node.get_children():
        _collect_meshes(child, output)


func _apply_material(node: Node, material: StandardMaterial3D) -> void:
    if node is MeshInstance3D:
        (node as MeshInstance3D).material_override = material
    for child in node.get_children():
        _apply_material(child, material)
