extends RefCounted
class_name ChurchMapBuilder

const FENCE := Color(0.22, 0.24, 0.21)
const STONE := Color(0.34, 0.33, 0.29)
const TREE := Color(0.17, 0.23, 0.15)
const NEST := Color(0.10, 0.23, 0.17)
const GLOW := Color(0.18, 0.72, 0.35)

static func build(parent: Node3D, data: Dictionary) -> void:
	var center := _point(data.get("arena_center", [-5.0, 0.0, 5.0]))
	var size := _point(data.get("arena_size", [80.0, 0.0, 100.0]))
	_build_bounds(parent, center, size)
	var graves: Array = data.get("grave_spawns", [])
	var grave := _point(graves[0]) if not graves.is_empty() else Vector3.ZERO
	_box(parent, "ChurchBossGrave", grave + Vector3(0, 0.75, 0), Vector3(1.4, 1.5, 0.4), STONE)
	_build_nests(parent, data.get("nest_spawns", []))
	_build_props(parent, data.get("props", []))

static func _build_bounds(parent: Node3D, center: Vector3, size: Vector3) -> void:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	_box(parent, "ChurchNorthFence", center + Vector3(0, 1.4, -hz), Vector3(size.x, 2.8, 0.8), FENCE)
	_box(parent, "ChurchSouthFence", center + Vector3(0, 1.4, hz), Vector3(size.x, 2.8, 0.8), FENCE)
	_box(parent, "ChurchWestFence", center + Vector3(-hx, 1.4, 0), Vector3(0.8, 2.8, size.z), FENCE)
	_box(parent, "ChurchEastFence", center + Vector3(hx, 1.4, 0), Vector3(0.8, 2.8, size.z), FENCE)

static func _build_nests(parent: Node3D, points: Array) -> void:
	for i in range(points.size()):
		var root := Node3D.new()
		root.name = "ChurchNest_%02d" % (i + 1)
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
		var core_mesh := SphereMesh.new()
		core_mesh.radius = 0.35
		core_mesh.height = 0.7
		core.mesh = core_mesh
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
		var name := str(prop.get("name", "ChurchProp"))
		var p := _point(prop.get("position", [0, 0, 0]))
		var lower := name.to_lower()
		if lower.begins_with("tree"):
			_cylinder(parent, name, p, 0.42, 3.2, TREE, true)
			_cylinder(parent, name + "_Canopy", p + Vector3(0, 2.5, 0), 1.5, 2.4, TREE, false)
		elif lower.begins_with("tombstone") or lower.begins_with("grave"):
			_box(parent, name, p, Vector3(0.9, 1.3, 0.28), STONE)
		elif lower.begins_with("pillar"):
			_box(parent, name, p, Vector3(0.8, 4.5, 0.8), STONE)
		elif lower.begins_with("wall"):
			_box(parent, name, p, Vector3(8.0, 3.0, 0.7), FENCE)
		elif lower.begins_with("box"):
			_box(parent, name, p, Vector3(1.5, 1.2, 1.5), STONE)

static func _box(parent: Node3D, name: String, p: Vector3, dimensions: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = name
	body.position = Vector3(p.x, maxf(0.0, p.y), p.z)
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

static func _cylinder(parent: Node3D, name: String, p: Vector3, radius: float, height: float, color: Color, solid: bool) -> void:
	var body := StaticBody3D.new()
	body.name = name
	body.position = Vector3(p.x, maxf(0.0, p.y), p.z)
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
	if solid:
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
