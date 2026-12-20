extends Area3D
class_name WorldPickup

signal collected(item_type: String, item_value: int)

var item_type := ""
var item_value := 0
var _collected := false

func setup(type_name: String, value: int) -> void:
	item_type = type_name
	item_value = value

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	monitorable = false
	var collision := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.45
	collision.shape = sphere
	add_child(collision)
	var visual := MeshInstance3D.new()
	var source_mesh_path := ""
	var target_mesh_size := 0.45
	match item_type:
		"hp":
			source_mesh_path = "res://assets/unity_import/Assets/Mesh/weapon_medicine.obj"
			target_mesh_size = 0.5
		"bullet":
			source_mesh_path = "res://assets/unity_import/Assets/Mesh/Ammo_Large.obj"
		"gold":
			source_mesh_path = "res://assets/unity_import/Assets/Mesh/money.obj"
		"crystal":
			source_mesh_path = "res://assets/unity_import/Assets/Mesh/crystal.obj"
	var source_mesh: Mesh = null
	if not source_mesh_path.is_empty():
		source_mesh = load(source_mesh_path) as Mesh
	if source_mesh != null:
		visual.mesh = source_mesh
		var bounds := source_mesh.get_aabb().size
		var largest_extent := maxf(bounds.x, maxf(bounds.y, bounds.z))
		if largest_extent > 0.0001:
			visual.scale = Vector3.ONE * (target_mesh_size / largest_extent)
	else:
		var fallback_mesh := SphereMesh.new()
		fallback_mesh.radius = 0.22
		fallback_mesh.height = 0.44
		visual.mesh = fallback_mesh
	var material := StandardMaterial3D.new()
	match item_type:
		"hp":
			material.albedo_color = Color(0.2, 0.95, 0.35)
		"bullet":
			material.albedo_color = Color(0.95, 0.8, 0.18)
		"gold":
			material.albedo_color = Color(1.0, 0.68, 0.12)
		"crystal":
			material.albedo_color = Color(0.35, 0.75, 1.0)
	visual.material_override = material
	add_child(visual)
	body_entered.connect(_on_body_entered)
	add_to_group("world_pickups")

func _on_body_entered(body: Node3D) -> void:
	if _collected or not is_instance_valid(body) or not body.is_in_group("player"):
		return
	_collected = true
	collected.emit(item_type, item_value)
	queue_free()
