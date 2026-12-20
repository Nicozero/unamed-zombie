extends Node3D
## Applies the original Unity Avatar_Swat_A_02 material to the imported skinned mesh.

const SWAT_H02_MATERIAL: StandardMaterial3D = preload(
    "res://assets/unity_import/materials/Swat_H02_NPC.tres"
)


func _ready() -> void:
    _apply_swat_material(self)


func _apply_swat_material(node: Node) -> void:
    if node is MeshInstance3D:
        (node as MeshInstance3D).material_override = SWAT_H02_MATERIAL
    for child in node.get_children():
        _apply_swat_material(child)
