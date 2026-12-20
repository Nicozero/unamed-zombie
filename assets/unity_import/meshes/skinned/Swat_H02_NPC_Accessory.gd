extends Node3D
## Instantiates the original skinned Swat H02 mesh under its Unity-authored transform parent.

const SWAT_H02_SCENE: PackedScene = preload(
    "res://assets/unity_import/meshes/skinned/Swat_H02_NPC.glb"
)
const SWAT_H02_MATERIAL: StandardMaterial3D = preload(
    "res://assets/unity_import/materials/Swat_H02_NPC.tres"
)


func _ready() -> void:
    var root_node := get_node("Dummy_Swat02_All/Dummy_Swat02_Root")
    var swat_instance := SWAT_H02_SCENE.instantiate()
    swat_instance.name = "Swat_H02_NPC"
    root_node.add_child(swat_instance)
    _apply_swat_material(swat_instance)


func _apply_swat_material(node: Node) -> void:
    if node is MeshInstance3D:
        (node as MeshInstance3D).material_override = SWAT_H02_MATERIAL
    for child in node.get_children():
        _apply_swat_material(child)
