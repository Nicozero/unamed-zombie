extends RefCounted
class_name LabArenaMapBuilder

const WALL := Color(0.25, 0.29, 0.31)
const FLOOR_PROP := Color(0.30, 0.34, 0.35)
const METAL := Color(0.34, 0.39, 0.42)
const GLASS := Color(0.20, 0.47, 0.52)
const CABINET := Color(0.38, 0.43, 0.44)
const CRATE := Color(0.40, 0.31, 0.22)
const NEST := Color(0.10, 0.22, 0.18)
const GLOW := Color(0.16, 0.72, 0.38)

static func build(parent: Node3D, data: Dictionary) -> void:
	var center := _point(data.get("arena_center", [0, 0, 0]))
	var size := _point(data.get("arena_size", [70, 0, 70]))
	_box(parent, "LabNorthWall", center + Vector3(0, 1.5, -size.z * 0.5), Vector3(size.x, 3.0, 0.8), WALL)
	_box(parent, "LabSouthWall", center + Vector3(0, 1.5, size.z * 0.5), Vector3(size.x, 3.0, 0.8), WALL)
	_box(parent, "LabWestWall", center + Vector3(-size.x * 0.5, 1.5, 0), Vector3(0.8, 3.0, size.z), WALL)
	_box(parent, "LabEastWall", center + Vector3(size.x * 0.5, 1.5, 0), Vector3(0.8, 3.0, size.z), WALL)
	_add_grave(parent, data.get("grave_spawns", []))
	_add_nests(parent, data.get("nest_spawns", []))
	_add_props(parent, data.get("props", []))

static func _add_grave(parent: Node3D, graves: Array) -> void:
	if graves.is_empty():
		return
	var p := _point(graves[0])
	_box(parent, "LabGraveBase", p + Vector3(0, 0.12, 0), Vector3(2.4, 0.24, 1.5), FLOOR_PROP)
	_box(parent, "LabGraveMarker", p + Vector3(0, 0.8, -0.4), Vector3(0.8, 1.3, 0.2), METAL)

static func _add_nests(parent: Node3D, points: Array) -> void:
	for i in range(points.size()):
		var root := Node3D.new()
		root.name = "LabArenaNest_%02d" % (i + 1)
		root.position = _point(points[i])
		parent.add_child(root)
		var ring := MeshInstance3D.new()
		var ring_mesh := CylinderMesh.new()
		ring_mesh.top_radius = 1.1
		ring_mesh.bottom_radius = 1.35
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
		var name := str(prop.get("name", "LabProp"))
		var lower := name.to_lower()
		var p := _point(prop.get("position", [0, 0, 0]))
		if lower.begins_with("floor"):
			continue
		elif lower.begins_with("door") or lower.begins_with("gate") or lower.begins_with("partition"):
			_box(parent, name, p + Vector3(0, 1.2, 0), Vector3(3.4, 2.4, 0.45), METAL)
		elif lower.begins_with("chest") or lower.begins_with("equipment") or lower.begins_with("incubator") or lower.begins_with("computer") or lower.begins_with("tv_") or lower.begins_with("board"):
			_box(parent, name, p + Vector3(0, 0.65, 0), Vector3(1.6, 1.3, 1.1), CABINET)
		elif lower.begins_with("wood_box"):
			_box(parent, name, p + Vector3(0, 0.55, 0), Vector3(1.2, 1.1, 1.2), CRATE)
		elif lower.begins_with("test tank") or lower.begins_with("water"):
			_box(parent, name, p + Vector3(0, 0.8, 0), Vector3(1.1, 1.6, 1.1), GLASS)
		elif lower.begins_with("pipe") or lower.begins_with("channel") or lower.begins_with("laboratory_channel"):
			_box(parent, name, p + Vector3(0, 0.2, 0), Vector3(3.0, 0.4, 0.55), METAL)
		elif lower.begins_with("air vent"):
			_box(parent, name, p + Vector3(0, 0.45, 0), Vector3(1.8, 0.9, 0.35), METAL)
		elif lower.begins_with("abstacle") or lower.begins_with("support") or lower.begins_with("electric box") or lower.begins_with("laber"):
			_box(parent, name, p + Vector3(0, 0.65, 0), Vector3(1.0, 1.3, 1.0), FLOOR_PROP)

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
	material.roughness = 0.88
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
