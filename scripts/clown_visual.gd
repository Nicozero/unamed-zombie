extends Node3D
class_name ClownVisual

signal animation_event(function_name: String, data: String)
signal animation_finished(animation_name: StringName)

const RIG_SCENE := "res://assets/unity_import/animations/Zombie_Clown_Walk01.glb"
const BODY_SCENE := "res://assets/unity_import/meshes/skinned/Zombie_Clown_H_Body.glb"
const HEAD_SCENE := "res://assets/unity_import/meshes/skinned/Zombie_Clown_H_Head.glb"
const ANIMATION_MANIFEST := "res://assets/unity_import/animations/zombie_clown_animation_batch_manifest.json"
const BODY_TEXTURE := "res://assets/unity_import/Assets/Texture2D/Zombie_Clown_Green.png"

var _rig_root: Node3D
var _animation_player: AnimationPlayer
var _body_skeleton: Skeleton3D
var _head_skeleton: Skeleton3D
var _body_bone_nodes: Array[Node3D] = []
var _head_bone_nodes: Array[Node3D] = []
var _body_mesh: MeshInstance3D
var _head_mesh: MeshInstance3D
var _body_material: StandardMaterial3D
var _ready_success := false


func _ready() -> void:
    _ready_success = _build_visual()
    if not _ready_success:
        set_process(false)
        return
    play_animation("Walk01", 0.0)


func _process(delta: float) -> void:
    if _ready_success:
        advance_animation(delta)


func _build_visual() -> bool:
    var rig_packed := load(RIG_SCENE) as PackedScene
    var body_packed := load(BODY_SCENE) as PackedScene
    var head_packed := load(HEAD_SCENE) as PackedScene
    if rig_packed == null or body_packed == null or head_packed == null:
        push_error("ClownVisual requires imported rig, body, and head GLB scenes.")
        return false

    _rig_root = rig_packed.instantiate() as Node3D
    if _rig_root == null:
        push_error("Clown animation rig root must be Node3D.")
        return false
    _rig_root.name = "ClownAnimationRig"
    add_child(_rig_root)

    var animation_root := _rig_root.find_child("Bip01_AnimationRoot", true, false) as Node3D
    var bip01 := _rig_root.find_child("Bip01", true, false) as Node3D
    if animation_root == null or bip01 == null:
        push_error("Clown rig is missing Bip01_AnimationRoot or Bip01.")
        return false

    var body_instance := body_packed.instantiate()
    body_instance.name = "ClownBody"
    animation_root.add_child(body_instance)
    var head_instance := head_packed.instantiate()
    head_instance.name = "ClownHead"
    bip01.add_child(head_instance)

    var body_skeletons: Array[Skeleton3D] = []
    var body_meshes: Array[MeshInstance3D] = []
    var head_skeletons: Array[Skeleton3D] = []
    var head_meshes: Array[MeshInstance3D] = []
    _collect_nodes(body_instance, body_skeletons, body_meshes)
    _collect_nodes(head_instance, head_skeletons, head_meshes)
    if body_skeletons.size() != 1 or body_meshes.size() != 1:
        push_error("Clown body GLB must contain exactly one Skeleton3D and one MeshInstance3D.")
        return false
    if head_skeletons.size() != 1 or head_meshes.size() != 1:
        push_error("Clown head GLB must contain exactly one Skeleton3D and one MeshInstance3D.")
        return false

    _body_skeleton = body_skeletons[0]
    _head_skeleton = head_skeletons[0]
    _body_mesh = body_meshes[0]
    _head_mesh = head_meshes[0]
    _body_bone_nodes = _build_bone_map(_body_skeleton, _rig_root)
    _head_bone_nodes = _build_bone_map(_head_skeleton, _rig_root)
    if _body_bone_nodes.size() != _body_skeleton.get_bone_count():
        return false
    if _head_bone_nodes.size() != _head_skeleton.get_bone_count():
        return false

    var texture := load(BODY_TEXTURE) as Texture2D
    if texture == null:
        push_error("Missing original Clown texture: " + BODY_TEXTURE)
        return false
    _body_material = StandardMaterial3D.new()
    _body_material.albedo_texture = texture
    _body_material.roughness = 0.88
    _body_mesh.material_override = _body_material
    _head_mesh.material_override = _body_material

    _animation_player = _rig_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
    if _animation_player == null:
        push_error("Clown animation rig has no AnimationPlayer.")
        return false
    if not _build_animation_library():
        return false

    _animation_player.root_node = NodePath("..")
    _animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    _animation_player.callback_mode_method = AnimationMixer.ANIMATION_CALLBACK_MODE_METHOD_IMMEDIATE
    _animation_player.animation_finished.connect(_on_animation_player_finished)
    _sync_skeletons()
    return true


func _build_animation_library() -> bool:
    var source_library := _animation_player.get_animation_library("")
    if source_library == null or not source_library.has_animation("Walk01"):
        push_error("Clown Walk01 GLB must provide the default animation library.")
        return false
    var library := source_library.duplicate(true) as AnimationLibrary
    if library == null:
        push_error("Could not duplicate Clown AnimationLibrary.")
        return false
    _animation_player.remove_animation_library("")
    _animation_player.add_animation_library("", library)

    if not FileAccess.file_exists(ANIMATION_MANIFEST):
        push_error("Missing Clown animation batch manifest.")
        return false
    var manifest_variant = JSON.parse_string(FileAccess.get_file_as_string(ANIMATION_MANIFEST))
    if not manifest_variant is Dictionary:
        push_error("Clown animation batch manifest must be a JSON object.")
        return false
    var exports: Array = manifest_variant.get("exports", [])
    if exports.size() != 14:
        push_error("Expected 14 converted Clown animation clips, found " + str(exports.size()))
        return false

    for entry in exports:
        var clip_name := str(entry.get("name", ""))
        var animation: Animation
        if clip_name == "Walk01":
            animation = library.get_animation("Walk01")
        else:
            var scene_path := "res://" + str(entry.get("output", ""))
            var packed := load(scene_path) as PackedScene
            if packed == null:
                push_error("Could not load converted Clown animation scene: " + scene_path)
                return false
            var clip_instance := packed.instantiate()
            var clip_player := clip_instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
            if clip_player == null:
                clip_instance.free()
                push_error("Converted Clown clip has no AnimationPlayer: " + clip_name)
                return false
            var source_animation := clip_player.get_animation(clip_name)
            if source_animation == null:
                clip_instance.free()
                push_error("Converted Clown clip is missing animation: " + clip_name)
                return false
            animation = source_animation.duplicate(true) as Animation
            clip_instance.free()
            if animation == null:
                push_error("Could not duplicate converted Clown animation: " + clip_name)
                return false
            var add_error := library.add_animation(clip_name, animation)
            if add_error != OK:
                push_error("Could not register Clown animation " + clip_name + ": " + str(add_error))
                return false

        var report_path := "res://" + str(entry.get("report", ""))
        if not FileAccess.file_exists(report_path):
            push_error("Missing Clown animation event report: " + report_path)
            return false
        var report_variant = JSON.parse_string(FileAccess.get_file_as_string(report_path))
        if not report_variant is Dictionary:
            push_error("Invalid Clown animation event report: " + report_path)
            return false
        _append_event_tracks(animation, report_variant.get("events", []))
    _animation_player.clear_caches()
    return true


func _append_event_tracks(animation: Animation, events: Array) -> void:
    if events.is_empty():
        return
    var track_index := animation.add_track(Animation.TYPE_METHOD)
    animation.track_set_path(track_index, NodePath(".."))
    for event in events:
        var key := {
            "method": "_on_clown_animation_event",
            "args": [str(event.get("function_name", "")), str(event.get("data", ""))],
        }
        animation.track_insert_key(track_index, float(event.get("time", 0.0)), key)


func _build_bone_map(skeleton: Skeleton3D, rig: Node3D) -> Array[Node3D]:
    var nodes: Array[Node3D] = []
    for bone_index in skeleton.get_bone_count():
        var bone_name := skeleton.get_bone_name(bone_index)
        var rig_node := rig.find_child(bone_name, true, false) as Node3D
        if rig_node == null:
            push_error("Clown rig is missing skinned bone node: " + bone_name)
            return []
        nodes.append(rig_node)
    return nodes


func play_animation(animation_name: StringName, custom_blend: float = 0.12,
        custom_speed: float = 1.0, from_end: bool = false) -> bool:
    if _animation_player == null or not _animation_player.has_animation(animation_name):
        return false
    _animation_player.play(animation_name, custom_blend, custom_speed, from_end)
    _animation_player.advance(0.0)
    _sync_skeletons()
    return true


func advance_animation(delta: float) -> void:
    if _animation_player == null:
        return
    _animation_player.advance(delta)
    _sync_skeletons()


func _sync_skeletons() -> void:
    _sync_skeleton(_body_skeleton, _body_bone_nodes)
    _sync_skeleton(_head_skeleton, _head_bone_nodes)


func _sync_skeleton(skeleton: Skeleton3D, rig_nodes: Array[Node3D]) -> void:
    if skeleton == null or rig_nodes.size() != skeleton.get_bone_count():
        return
    for bone_index in skeleton.get_bone_count():
        var rest := skeleton.get_bone_rest(bone_index)
        var animated_local := rig_nodes[bone_index].transform
        skeleton.set_bone_pose(bone_index, rest.affine_inverse() * animated_local)


func _on_clown_animation_event(function_name: String, data: String) -> void:
    animation_event.emit(function_name, data)


func _on_animation_player_finished(animation_name: StringName) -> void:
    animation_finished.emit(animation_name)


func get_animation_player() -> AnimationPlayer:
    return _animation_player


func get_current_animation() -> StringName:
    return _animation_player.current_animation if _animation_player != null else &""


func get_rig_bone(bone_name: StringName) -> Node3D:
    return _rig_root.find_child(bone_name, true, false) as Node3D if _rig_root != null else null


func get_body_material() -> StandardMaterial3D:
    return _body_material


func get_body_skeleton() -> Skeleton3D:
    return _body_skeleton


func get_head_skeleton() -> Skeleton3D:
    return _head_skeleton


func get_body_mesh() -> MeshInstance3D:
    return _body_mesh


func get_head_mesh() -> MeshInstance3D:
    return _head_mesh


func _collect_nodes(node: Node, skeletons: Array[Skeleton3D],
        meshes: Array[MeshInstance3D]) -> void:
    if node is Skeleton3D:
        skeletons.append(node as Skeleton3D)
    if node is MeshInstance3D:
        meshes.append(node as MeshInstance3D)
    for child in node.get_children():
        _collect_nodes(child, skeletons, meshes)
