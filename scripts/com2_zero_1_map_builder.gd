extends RefCounted
class_name Com2Zero1MapBuilder

const WALL := Color(0.20, 0.23, 0.22)
const CONCRETE := Color(0.31, 0.33, 0.31)
const METAL := Color(0.22, 0.27, 0.28)
const WOOD := Color(0.34, 0.24, 0.15)
const NEST := Color(0.10, 0.23, 0.17)
const GLOW := Color(0.18, 0.72, 0.35)
const WATER := Color(0.08, 0.22, 0.25)
const LOWER_Y := -12.8

static func build(parent: Node3D, data: Dictionary) -> void:
	var center := _point(data.get("arena_center", [-40.0, LOWER_Y, 0.0]))
	var size := _point(data.get("arena_size", [105.0, 0.0, 50.0]))
	_build_bounds(parent, center, size)
	_build_upper_route(parent)
	_build_grave(parent, data.get("grave_spawns", []))
	_build_nests(parent, data.get("nest_spawns", []))
	_build_props(parent, data.get("props", []))

static func _build_bounds(parent: Node3D, center: Vector3, size: Vector3) -> void:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	_box(parent, "ZeroNorthBoundary", center + Vector3(0, 1.3, -hz), Vector3(size.x, 2.6, 0.8), WALL)
	_box(parent, "ZeroSouthBoundary", center + Vector3(0, 1.3, hz), Vector3(size.x, 2.6, 0.8), WALL)
	_box(parent, "ZeroWestBoundary", center + Vector3(-hx, 1.3, 0), Vector3(0.8, 2.6, size.z), WALL)
	_box(parent, "ZeroEastBoundary", center + Vector3(hx, 1.3, 0), Vector3(0.8, 2.6, size.z), WALL)

static func _build_upper_route(parent: Node3D) -> void:
	# The Unity scene has a lower sewage yard and an elevated survivor/grave platform.
	_box(parent, "ZeroUpperPlatform", Vector3(-4.0, -0.3, -8.0), Vector3(28.0, 0.6, 40.0), CONCRETE)
	var ramp := StaticBody3D.new()
	ramp.name = "ZeroAccessRamp"
	ramp.position = Vector3(-7.0, -6.35, -3.0)
	ramp.rotation.z = atan(12.8 / 24.0)
	_add_box_geometry(ramp, Vector3(24.0, 0.8, 6.0), CONCRETE)
	parent.add_child(ramp)
	_box(parent, "ZeroLowerCover_A", Vector3(-40.0, LOWER_Y + 0.7, -2.0), Vector3(8.0, 1.4, 1.0), METAL)
	_box(parent, "ZeroLowerCover_B", Vector3(-70.0, LOWER_Y + 0.7, 4.0), Vector3(7.0, 1.4, 1.0), METAL)

static func _build_grave(parent: Node3D, values: Array) -> void:
	var point := _point(values[0]) if not values.is_empty() else Vector3(-5.44, 0.0, 0.0)
	_box(parent, "ZeroGraveBase", point + Vector3(0, 0.12, 0), Vector3(2.8, 0.24, 1.7), CONCRETE)
	_box(parent, "ZeroGraveMarker", point + Vector3(0, 0.95, -0.48), Vector3(1.0, 1.65, 0.22), CONCRETE)

static func _build_nests(parent: Node3D, points: Array) -> void:
	for i in range(points.size()):
		var root := Node3D.new()
		root.name = "Com2Zero1Nest_%02d" % (i + 1)
		root.position = _point(points[i])
		parent.add_child(root)
		var ring := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 1.15
		mesh.bottom_radius = 1.45
		mesh.height = 0.2
		ring.mesh = mesh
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
		var name := str(prop.get("name", "ZeroProp"))
		var p := _point(prop.get("position", [0, LOWER_Y, 0]))
		var lower := name.to_lower()
		if lower.begins_with("wood_box"):
			_box(parent, name, p + Vector3(0, 0.65, 0), Vector3(1.3, 1.3, 1.3), WOOD)
		elif lower.begins_with("partition_wall"):
			_box(parent, name, p + Vector3(0, 1.4, 0), Vector3(8.0, 2.8, 0.7), WALL)
		elif lower.begins_with("clough"):
			_box(parent, name, p + Vector3(0, 1.3, 0), Vector3(7.0, 2.6, 0.8), CONCRETE)
		elif lower.begins_with("water"):
			_box(parent, name, p + Vector3(0, -0.1, 0), Vector3(2.0, 0.2, 12.0), WATER)
		elif lower.begins_with("sewage"):
			_box(parent, name, p + Vector3(0, 0.8, 0), Vector3(0.8, 1.6, 0.8), METAL)

static func _box(parent: Node3D, name: String, position: Vector3, dimensions: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = name
	body.position = position
	_add_box_geometry(body, dimensions, color)
	parent.add_child(body)

static func _add_box_geometry(body: StaticBody3D, dimensions: Vector3, color: Color) -> void:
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

static func _point(value, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if value is Array and value.size() >= 3:
		return Vector3(float(value[0]), float(value[1]), float(value[2]))
	return fallback
