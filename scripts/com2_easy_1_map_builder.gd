extends RefCounted
class_name Com2Easy1MapBuilder

const WALL_COLOR := Color(0.19, 0.21, 0.20)
const CONCRETE_COLOR := Color(0.29, 0.30, 0.28)
const GRAVE_COLOR := Color(0.31, 0.30, 0.28)
const NEST_COLOR := Color(0.10, 0.24, 0.18)
const GLOW_COLOR := Color(0.16, 0.72, 0.38)

static func build(parent: Node3D, map_data: Dictionary) -> void:
	_build_perimeter(parent)
	_build_grave(parent, _point(map_data.get("grave_spawns", []), 0, Vector3(39.7, 0.0, -13.9)))
	_build_nests(parent, map_data.get("nest_spawns", []))
	_build_cover(parent)

static func _build_perimeter(parent: Node3D) -> void:
	_add_box(parent, "NorthBoundary", Vector3(-10.0, 1.2, -58.0), Vector3(120.0, 2.4, 1.0), WALL_COLOR)
	_add_box(parent, "SouthBoundary", Vector3(-10.0, 1.2, 42.0), Vector3(120.0, 2.4, 1.0), WALL_COLOR)
	_add_box(parent, "WestBoundary", Vector3(-70.0, 1.2, -8.0), Vector3(1.0, 2.4, 100.0), WALL_COLOR)
	_add_box(parent, "EastBoundary", Vector3(50.0, 1.2, -8.0), Vector3(1.0, 2.4, 100.0), WALL_COLOR)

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

static func _build_cover(parent: Node3D) -> void:
	var placements := [
		[Vector3(-15.0, 0.8, -12.0), Vector3(4.0, 1.6, 1.5)],
		[Vector3(12.0, 0.8, -12.0), Vector3(4.0, 1.6, 1.5)],
		[Vector3(-12.0, 0.8, -32.0), Vector3(1.6, 1.6, 5.0)],
		[Vector3(9.0, 0.8, -32.0), Vector3(1.6, 1.6, 5.0)],
		[Vector3(-29.0, 0.8, -22.0), Vector3(5.0, 1.6, 1.5)],
		[Vector3(28.0, 0.8, -29.0), Vector3(5.0, 1.6, 1.5)],
		[Vector3(-29.0, 0.8, -43.0), Vector3(1.5, 1.6, 5.0)],
		[Vector3(29.0, 0.8, -43.0), Vector3(1.5, 1.6, 5.0)]
	]
	for index in range(placements.size()):
		var item: Array = placements[index]
		_add_box(parent, "ConcreteCover_%02d" % (index + 1), item[0], item[1], CONCRETE_COLOR)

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
