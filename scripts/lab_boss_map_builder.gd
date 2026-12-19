extends RefCounted
class_name LabBossMapBuilder

const WALL := Color(0.20, 0.23, 0.24)
const METAL := Color(0.27, 0.31, 0.33)
const CRATE := Color(0.34, 0.27, 0.19)
const PLANT := Color(0.20, 0.31, 0.25)
const NEST := Color(0.10, 0.23, 0.17)
const GLOW := Color(0.18, 0.72, 0.35)

static func build(parent: Node3D, data: Dictionary) -> void:
	var center := _point(data.get("arena_center", [20.0, -4.9, -20.0]))
	var size := _point(data.get("arena_size", [100.0, 0.0, 85.0]))
	_build_bounds(parent, center, size)
	_build_anchors(parent, data)
	_build_nests(parent, data.get("nest_spawns", []))
	_build_props(parent, data.get("props", []))

static func _build_bounds(parent: Node3D, center: Vector3, size: Vector3) -> void:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	_box(parent, "LabNorthBoundary", center + Vector3(0, 1.6, -hz), Vector3(size.x, 3.2, 0.8), WALL)
	_box(parent, "LabSouthBoundary", center + Vector3(0, 1.6, hz), Vector3(size.x, 3.2, 0.8), WALL)
	_box(parent, "LabWestBoundary", center + Vector3(-hx, 1.6, 0), Vector3(0.8, 3.2, size.z), WALL)
	_box(parent, "LabEastBoundary", center + Vector3(hx, 1.6, 0), Vector3(0.8, 3.2, size.z), WALL)

static func _build_anchors(parent: Node3D, data: Dictionary) -> void:
	var boss_anchor := Node3D.new()
	boss_anchor.name = "LabBossSpawnAnchor"
	boss_anchor.position = _point(data.get("boss_spawn", [0, -4.8, 0]))
	parent.add_child(boss_anchor)
	var player_anchor := Node3D.new()
	player_anchor.name = "LabPlayerSpawnAnchor"
	player_anchor.position = _point(data.get("player_spawn", [0, -4.8, 0]))
	parent.add_child(player_anchor)
	var graves: Array = data.get("grave_spawns", [])
	if not graves.is_empty():
		var grave := Node3D.new()
		grave.name = "LabGraveAnchor"
		grave.position = _point(graves[0])
		parent.add_child(grave)

static func _build_nests(parent: Node3D, points: Array) -> void:
	for i in range(points.size()):
		var root := Node3D.new()
		root.name = "LabBossNest_%02d" % (i + 1)
		root.position = _point(points[i])
		parent.add_child(root)
		var ring := MeshInstance3D.new()
		var ring_mesh := CylinderMesh.new()
		ring_mesh.top_radius = 1.15
		ring_mesh.bottom_radius = 1.45
		ring_mesh.height = 0.2
		ring.mesh = ring_mesh
		ring.position.y = 0.1
		var ring_mat := StandardMaterial3D.new()
		ring_mat.albedo_color = NEST
		ring.material_override = ring_mat
		root.add_child(ring)
		var core := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.36
		sphere.height = 0.72
		core.mesh = sphere
		core.position.y = 0.65
		var glow := StandardMaterial3D.new()
		glow.albedo_color = GLOW
		glow.emission_enabled = true
		glow.emission = GLOW
		core.material_override = glow
		root.add_child(core)

static func _build_props(parent: Node3D, props: Array) -> void:
	for item in props:
		var prop: Dictionary = item
		var name := str(prop.get("name", "LabProp"))
		var p := _point(prop.get("position", [0, -4.9, 0]))
		var lower := name.to_lower()
		if lower.begins_with("labdoor"):
			_build_door_frame(parent, name, p)
		elif lower.begins_with("labplant"):
			_cylinder(parent, name, p + Vector3(0, 0.8, 0), 0.55, 1.6, PLANT)
		elif lower.begins_with("labcrate"):
			_box(parent, name, p + Vector3(0, 0.65, 0), Vector3(1.4, 1.3, 1.4), CRATE)

static func _build_door_frame(parent: Node3D, name: String, p: Vector3) -> void:
	var root := Node3D.new()
	root.name = name
	root.position = p
	parent.add_child(root)
	_box(root, name + "_Left", Vector3(-2.0, 1.4, 0), Vector3(0.35, 2.8, 0.5), METAL)
	_box(root, name + "_Right", Vector3(2.0, 1.4, 0), Vector3(0.35, 2.8, 0.5), METAL)
	_box(root, name + "_Lintel", Vector3(0, 2.8, 0), Vector3(4.35, 0.35, 0.5), METAL)

static func _box(parent: Node3D, name: String, position: Vector3, dimensions: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = name
	body.position = position
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	visual.material_override = material
	body.add_child(visual)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)

static func _cylinder(parent: Node3D, name: String, position: Vector3, radius: float, height: float, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = name
	body.position = position
	var visual := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	visual.material_override = material
	body.add_child(visual)
	var collider := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)

static func _point(value, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if value is Array and value.size() >= 3:
		return Vector3(float(value[0]), float(value[1]), float(value[2]))
	return fallback
