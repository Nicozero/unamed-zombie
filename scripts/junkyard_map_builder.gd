extends RefCounted
class_name JunkyardMapBuilder

const WALL := Color(0.20, 0.19, 0.17)
const METAL := Color(0.26, 0.28, 0.27)
const RUBBLE := Color(0.30, 0.27, 0.22)
const NEST := Color(0.10, 0.23, 0.17)
const GLOW := Color(0.18, 0.72, 0.35)

static func build(parent: Node3D, data: Dictionary) -> void:
	var center := _point(data.get("arena_center", [-2.0, 0.0, 5.0]))
	var size := _point(data.get("arena_size", [82.0, 0.0, 82.0]))
	_build_bounds(parent, center, size)
	var graves: Array = data.get("grave_spawns", [])
	var grave_position := _point(graves[0], Vector3(-13.64, 0.0, -2.21)) if not graves.is_empty() else Vector3(-13.64, 0.0, -2.21)
	_build_grave(parent, grave_position)
	_build_nests(parent, data.get("nest_spawns", []))
	_build_props(parent, data.get("props", []))

static func _build_bounds(parent: Node3D, center: Vector3, size: Vector3) -> void:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	_box(parent, "JunkyardNorthFence", center + Vector3(0, 1.3, -hz), Vector3(size.x, 2.6, 0.8), WALL)
	_box(parent, "JunkyardSouthFence", center + Vector3(0, 1.3, hz), Vector3(size.x, 2.6, 0.8), WALL)
	_box(parent, "JunkyardWestFence", center + Vector3(-hx, 1.3, 0), Vector3(0.8, 2.6, size.z), WALL)
	_box(parent, "JunkyardEastFence", center + Vector3(hx, 1.3, 0), Vector3(0.8, 2.6, size.z), WALL)

static func _build_grave(parent: Node3D, p: Vector3) -> void:
	_box(parent, "JunkyardGraveBase", p + Vector3(0, 0.12, 0), Vector3(2.6, 0.24, 1.7), RUBBLE)
	_box(parent, "JunkyardGraveMarker", p + Vector3(0, 0.9, -0.4), Vector3(0.9, 1.5, 0.2), RUBBLE)

static func _build_nests(parent: Node3D, points: Array) -> void:
	for i in range(points.size()):
		var root := Node3D.new()
		root.name = "JunkyardNest_%02d" % (i + 1)
		root.position = _point(points[i])
		parent.add_child(root)
		var ring := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 1.15
		mesh.bottom_radius = 1.45
		mesh.height = 0.2
		ring.mesh = mesh
		ring.position.y = 0.1
		var mat := StandardMaterial3D.new()
		mat.albedo_color = NEST
		ring.material_override = mat
		root.add_child(ring)
		var core := MeshInstance3D.new()
		var orb := SphereMesh.new()
		orb.radius = 0.35
		orb.height = 0.7
		core.mesh = orb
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
		var name := str(prop.get("name", "JunkyardProp"))
		var p := _point(prop.get("position", [0, 0, 0]))
		var lower := name.to_lower()
		if lower.begins_with("tree"):
			_cylinder(parent, name, p, 0.42, 3.0, Color(0.22, 0.25, 0.17), false)
			_cylinder(parent, name + "_Canopy", p + Vector3(0, 2.3, 0), 1.35, 2.2, Color(0.16, 0.22, 0.14), false)
		elif lower.begins_with("drums"):
			_cylinder(parent, name, p, 0.48, 1.0, Color(0.38, 0.25, 0.15), true)
		elif lower.begins_with("tire"):
			_cylinder(parent, name, p, 0.7, 0.55, Color(0.08, 0.09, 0.09), true)
		elif lower.begins_with("bus"):
			_box(parent, name, p, Vector3(6.2, 2.5, 2.6), METAL)
		elif lower.begins_with("car"):
			_box(parent, name, p, Vector3(4.2, 1.45, 2.0), METAL)
		elif lower.begins_with("house"):
			_box(parent, name, p, Vector3(5.0, 3.0, 4.0), RUBBLE)
		elif lower.begins_with("pipeline") or lower.begins_with("reinforced pipe"):
			_cylinder(parent, name, p, 0.32, 3.0, METAL, true)
		elif lower.begins_with("obstacle"):
			_box(parent, name, p, Vector3(2.0, 1.2, 1.8), RUBBLE)

static func _box(parent: Node3D, node_name: String, p: Vector3, dimensions: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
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

static func _cylinder(parent: Node3D, node_name: String, p: Vector3, radius: float, height: float, color: Color, solid: bool) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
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
