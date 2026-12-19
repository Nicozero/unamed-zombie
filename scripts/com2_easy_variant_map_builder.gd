extends RefCounted
class_name Com2EasyVariantMapBuilder

const WALL := Color(0.20, 0.23, 0.22)
const CONCRETE := Color(0.31, 0.32, 0.30)
const METAL := Color(0.24, 0.28, 0.29)
const WATER := Color(0.08, 0.20, 0.23)
const CRATE := Color(0.36, 0.28, 0.19)
const NEST := Color(0.10, 0.24, 0.18)
const GLOW := Color(0.16, 0.72, 0.38)

static func build(parent: Node3D, data: Dictionary) -> void:
	var center := _point(data.get("arena_center", [0, 0, 0]))
	var size := _point(data.get("arena_size", [50, 0, 55]))
	var half_x := size.x * 0.5
	var half_z := size.z * 0.5
	_box(parent, "VariantNorthBoundary", center + Vector3(0, 1.3, -half_z), Vector3(size.x, 2.6, 0.8), WALL)
	_box(parent, "VariantSouthBoundary", center + Vector3(0, 1.3, half_z), Vector3(size.x, 2.6, 0.8), WALL)
	_box(parent, "VariantWestBoundary", center + Vector3(-half_x, 1.3, 0), Vector3(0.8, 2.6, size.z), WALL)
	_box(parent, "VariantEastBoundary", center + Vector3(half_x, 1.3, 0), Vector3(0.8, 2.6, size.z), WALL)
	_add_grave(parent, data.get("grave_spawns", []))
	_add_nests(parent, data.get("nest_spawns", []))
	_add_props(parent, data.get("props", []))

static func _add_grave(parent: Node3D, graves: Array) -> void:
	if graves.is_empty():
		return
	var p := _point(graves[0])
	_box(parent, "GraveBase", p + Vector3(0, 0.12, 0), Vector3(2.8, 0.24, 1.7), CONCRETE)
	_box(parent, "GraveMarker", p + Vector3(0, 0.95, -0.48), Vector3(1, 1.65, 0.22), CONCRETE)
	_box(parent, "GraveCrossbar", p + Vector3(0, 1.25, -0.48), Vector3(1.25, 0.18, 0.24), WALL)

static func _add_nests(parent: Node3D, points: Array) -> void:
	for i in range(points.size()):
		var root := Node3D.new()
		root.name = "EasyVariantNest_%02d" % (i + 1)
		root.position = _point(points[i])
		parent.add_child(root)
		var ring := MeshInstance3D.new()
		var ring_mesh := CylinderMesh.new()
		ring_mesh.top_radius = 1.15
		ring_mesh.bottom_radius = 1.4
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
		core.position.y = 0.62
		var glow := StandardMaterial3D.new()
		glow.albedo_color = GLOW
		glow.emission_enabled = true
		glow.emission = GLOW
		core.material_override = glow
		root.add_child(core)

static func _add_props(parent: Node3D, props: Array) -> void:
	for item in props:
		var prop: Dictionary = item
		var name := str(prop.get("name", "SourceProp"))
		var p := _point(prop.get("position", [0, 0, 0]))
		var lower := name.to_lower()
		if lower.begins_with("wall"):
			_box(parent, name, p + Vector3(0, 1.2, 0), Vector3(8, 2.4, 0.7), WALL)
		elif lower.begins_with("channelcorner") or lower.begins_with("channelstraight"):
			_box(parent, name, p + Vector3(0, 0.12, 0), Vector3(5.0, 0.24, 1.6), METAL)
		elif lower.begins_with("channeltube"):
			_box(parent, name, p + Vector3(0, 0.15, 0), Vector3(2.2, 0.3, 4.5), METAL)
		elif lower.begins_with("partitiondoor"):
			_box(parent, name, p + Vector3(0, 1.1, 0), Vector3(3.8, 2.2, 0.45), METAL)
		elif lower.begins_with("water"):
			_box(parent, name, p + Vector3(0, 0.08, 0), Vector3(2.0, 0.16, 3.5), WATER)
		elif lower.begins_with("woodbox"):
			_box(parent, name, p + Vector3(0, 0.65, 0), Vector3(1.3, 1.3, 1.3), CRATE)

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
	material.roughness = 0.9
	visual.material_override = material
	body.add_child(visual)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)

static func _point(value) -> Vector3:
	if value is Array and value.size() >= 3:
		return Vector3(float(value[0]), float(value[1]), float(value[2]))
	return Vector3.ZERO
