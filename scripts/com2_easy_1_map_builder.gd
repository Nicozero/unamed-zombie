extends RefCounted
class_name Com2Easy1MapBuilder

const WALL_COLOR := Color(0.19, 0.21, 0.20)
const CONCRETE_COLOR := Color(0.29, 0.30, 0.28)
const GRAVE_COLOR := Color(0.31, 0.30, 0.28)
const NEST_COLOR := Color(0.10, 0.24, 0.18)
const GLOW_COLOR := Color(0.16, 0.72, 0.38)
const SEWER_COLOR := Color(0.12, 0.15, 0.15)
const PIPE_COLOR := Color(0.25, 0.29, 0.29)
const METAL_COLOR := Color(0.22, 0.25, 0.27)

static func build(parent: Node3D, map_data: Dictionary) -> void:
	_build_perimeter(parent)
	_build_grave(parent, _point(map_data.get("grave_spawns", []), 0, Vector3(39.7, 0.0, -13.9)))
	_build_nests(parent, map_data.get("nest_spawns", []))
	_build_source_landmarks(parent)

static func _build_perimeter(parent: Node3D) -> void:
	_add_box(parent, "NorthBoundary", Vector3(5.0, 1.3, -48.0), Vector3(76.0, 2.6, 1.0), WALL_COLOR)
	_add_box(parent, "SouthBoundary", Vector3(5.0, 1.3, 12.0), Vector3(76.0, 2.6, 1.0), WALL_COLOR)
	_add_box(parent, "WestBoundary", Vector3(-33.0, 1.3, -18.0), Vector3(1.0, 2.6, 61.0), WALL_COLOR)
	_add_box(parent, "EastBoundary", Vector3(43.0, 1.3, -18.0), Vector3(1.0, 2.6, 61.0), WALL_COLOR)

static func _build_grave(parent: Node3D, point: Vector3) -> void:
	_add_box(parent, "GraveBase", point + Vector3(0.0, 0.12, 0.0), Vector3(2.8, 0.24, 1.7), GRAVE_COLOR)
	_add_box(parent, "GraveMarker", point + Vector3(0.0, 0.95, -0.48), Vector3(1.0, 1.65, 0.22), GRAVE_COLOR)
	_add_box(parent, "GraveCrossbar", point + Vector3(0.0, 1.25, -0.48), Vector3(1.25, 0.18, 0.24), CONCRETE_COLOR)

static func _build_nests(parent: Node3D, points: Array) -> void:
	for index in range(points.size()):
		var point := _point(points, index, Vector3.ZERO)
		var root := Node3D.new()
		root.name = "ZombieNest_%02d" % (index + 1)
		root.position = point
		parent.add_child(root)

		var ring := MeshInstance3D.new()
		var ring_mesh := CylinderMesh.new()
		ring_mesh.top_radius = 1.25
		ring_mesh.bottom_radius = 1.55
		ring_mesh.height = 0.24
		ring.mesh = ring_mesh
		ring.position.y = 0.12
		var ring_material := StandardMaterial3D.new()
		ring_material.albedo_color = NEST_COLOR
		ring_material.roughness = 0.9
		ring.material_override = ring_material
		root.add_child(ring)

		var core := MeshInstance3D.new()
		var core_mesh := SphereMesh.new()
		core_mesh.radius = 0.42
		core_mesh.height = 0.84
		core.mesh = core_mesh
		core.position.y = 0.72
		var core_material := StandardMaterial3D.new()
		core_material.albedo_color = GLOW_COLOR
		core_material.emission_enabled = true
		core_material.emission = GLOW_COLOR
		core_material.emission_energy_multiplier = 1.4
		core.material_override = core_material
		root.add_child(core)

static func _build_source_landmarks(parent: Node3D) -> void:
	# Source anchors are extracted from COM2_EASY_1.unity. Dimensions are collision/visual approximations.
	var walls := [
		["WallCluster_NorthEast", Vector3(17.88, 1.25, -37.70), Vector3(8.0, 2.5, 0.65), PI],
		["WallCluster_NorthWest", Vector3(-17.64, 1.25, -38.05), Vector3(8.0, 2.5, 0.65), PI],
		["WallCluster_CentreEast", Vector3(17.43, 1.25, -22.20), Vector3(7.0, 2.5, 0.65), PI],
		["WallCluster_SouthWest", Vector3(-18.08, 1.25, -2.54), Vector3(8.0, 2.5, 0.65), PI]
	]
	for item in walls:
		_add_rotated_box(parent, str(item[0]), item[1], item[2], WALL_COLOR, float(item[3]))
	_add_rotated_box(parent, "SewageChannel_North", Vector3(0.27, 0.10, -40.45), Vector3(15.0, 0.20, 2.0), SEWER_COLOR, PI * 0.5)
	_add_rotated_box(parent, "SewageChannel_Centre", Vector3(-20.03, 0.10, -20.50), Vector3(13.0, 0.20, 2.0), SEWER_COLOR, PI * 0.5)
	_add_rotated_box(parent, "SewageChannel_East", Vector3(0.30, 0.10, -17.98), Vector3(2.0, 0.20, 13.0), SEWER_COLOR, 0.0)
	_add_rotated_box(parent, "PartitionDoor_North", Vector3(0.27, 1.1, -40.45), Vector3(3.8, 2.2, 0.45), METAL_COLOR, PI * 0.5)
	_add_rotated_box(parent, "PartitionDoor_West", Vector3(-17.64, 1.1, -38.05), Vector3(3.8, 2.2, 0.45), METAL_COLOR, PI * 0.5)
	_add_rotated_box(parent, "PartitionDoor_East", Vector3(17.43, 1.1, -22.20), Vector3(3.8, 2.2, 0.45), METAL_COLOR, PI * 0.5)
	_add_rotated_box(parent, "CloughBlock_South", Vector3(0.0, 0.7, -9.87), Vector3(5.0, 1.4, 1.2), CONCRETE_COLOR, 0.0)
	_add_rotated_box(parent, "CloughBlock_West", Vector3(-10.07, 0.7, 0.0), Vector3(4.0, 1.4, 1.2), CONCRETE_COLOR, 0.0)
	_add_rotated_box(parent, "CloughBlock_East", Vector3(10.05, 0.7, 0.0), Vector3(4.0, 1.4, 1.2), CONCRETE_COLOR, 0.0)
	_add_rotated_box(parent, "WoodBox_Source", Vector3(-20.82, 0.65, -42.41), Vector3(1.3, 1.3, 1.3), GRAVE_COLOR, -2.715)
	_add_rotated_box(parent, "ConcreteObstacle_A", Vector3(-20.36, 0.6, -15.95), Vector3(2.4, 1.2, 2.4), CONCRETE_COLOR, PI * 0.5)
	_add_rotated_box(parent, "ConcreteObstacle_B", Vector3(8.8, 0.6, -19.81), Vector3(2.4, 1.2, 2.4), CONCRETE_COLOR, 0.0)
	_add_pipe(parent, "WaterPipe_Source_A", Vector3(-7.27, 0.55, -5.98), 0.42, 4.0, PIPE_COLOR, 1.676)
	_add_pipe(parent, "WaterPipe_Source_B", Vector3(3.66, 0.55, 2.97), 0.35, 3.2, PIPE_COLOR, PI)

static func _add_rotated_box(parent: Node3D, node_name: String, position: Vector3, dimensions: Vector3, color: Color, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = position
	body.rotation.y = yaw
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	visual.material_override = material
	body.add_child(visual)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)

static func _add_pipe(parent: Node3D, node_name: String, position: Vector3, radius: float, length: float, color: Color, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = position
	body.rotation.y = yaw
	var visual := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	visual.mesh = mesh
	visual.rotation.z = PI * 0.5
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.45
	material.roughness = 0.65
	visual.material_override = material
	body.add_child(visual)
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = length
	collider.shape = shape
	collider.rotation.z = PI * 0.5
	body.add_child(collider)
	parent.add_child(body)
static func _add_box(parent: Node3D, node_name: String, position: Vector3, dimensions: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = position
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	visual.material_override = material
	body.add_child(visual)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)

static func _point(points: Array, index: int, fallback: Vector3) -> Vector3:
	if index < 0 or index >= points.size():
		return fallback
	var value = points[index]
	if value is Array and value.size() >= 3:
		return Vector3(float(value[0]), float(value[1]), float(value[2]))
	return fallback
