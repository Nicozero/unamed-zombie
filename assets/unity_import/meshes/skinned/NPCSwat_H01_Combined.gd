extends Node3D
## Assembles the original NPCSwat H01 skinned parts onto one shared Skeleton3D.
## The H02 one-bone accessory remains a child of the animated Bip01 Head bone.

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


func _ready() -> void:
    var body_root := BODY_SCENE.instantiate()
    body_root.name = "NPCSwat_H01_Body"
    add_child(body_root)

    var main_skeleton := _find_skeleton(body_root)
    if main_skeleton == null:
        push_error("NPCSwat H01 body GLB did not import a Skeleton3D")
        return

    _apply_material(body_root, H01_MATERIAL)
    for part_scene in H01_PART_SCENES:
        if not _attach_skinned_part(part_scene, body_root, main_skeleton):
            return

    var head_attachment := BoneAttachment3D.new()
    head_attachment.name = "H02_Head_Attachment"
    head_attachment.bone_name = "Bip01 Head"
    main_skeleton.add_child(head_attachment)
    head_attachment.add_child(H02_SCENE.instantiate())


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
        push_error("NPCSwat skinned part must contain one source Skeleton3D and one MeshInstance3D")
        part_root.free()
        return false

    var mesh := meshes[0]
    if mesh.skin == null:
        push_error("NPCSwat skinned part has no Skin resource")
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
