extends RefCounted
class_name StreetMapBuilder

const ASPHALT := Color(0.16, 0.18, 0.19)
const CONCRETE := Color(0.39, 0.40, 0.37)
const BRICK := Color(0.34, 0.27, 0.23)
const ROOF := Color(0.22, 0.24, 0.25)
const LEAF := Color(0.12, 0.24, 0.14)
const TRUNK := Color(0.25, 0.18, 0.12)
const CAR := Color(0.29, 0.33, 0.34)
const NEST := Color(0.12, 0.22, 0.16)

static func build(parent: Node3D, data: Dictionary) -> void:
	var center := _point(data.get("arena_center", [0, 0, 0]))
	var size := _point(data.get("arena_size", [500, 0, 300]))
	_box(parent, "StreetNorthBoundary", center + Vector3(0, 1.0, -size.z * 0.5), Vector3(size.x, 2.0, 1.0), CONCRETE)
	_box(parent, "StreetSouthBoundary", center + Vector3(0, 1.0, size.z * 0.5), Vector3(size.x, 2.0, 1.0), CONCRETE)
	_box(parent, "StreetWestBoundary", center + Vector3(-size.x * 0.5, 1.0, 0), Vector3(1.0, 2.0, size.z), CONCRETE)
	_box(parent, "StreetEastBoundary", center + Vector3(size.x * 0.5, 1.0, 0), Vector3(1.0, 2.0, size.z), CONCRETE)
	_add_grave(parent, data.get("grave_spawns", []))
	_add_nests(parent, data.get("nest_spawns", []))
	_add_city_props(parent, data.get("props", []))

static func _add_nests(parent: Node3D, points: Array) -> void:
	for i in range(points.size()):
		var root := Node3D.new()
		root.name = "StreetNest_%02d" % (i + 1)
		root.position = _point(points[i])
		parent.add_child(root)
		_box(root, "NestRubble", Vector3(0, 0.16, 0), Vector3(2.6, 0.32, 2.2), NEST)
		_box(root, "NestSpire", Vector3(0, 0.7, 0), Vector3(0.75, 1.1, 0.75), BRICK)

static func _add_grave(parent: Node3D, points: Array) -> void:
	if points.is_empty():
		return
	var p := _point(points[0])
	_box(parent, "StreetGraveBase", p + Vector3(0, 0.12, 0), Vector3(2.0, 0.24, 1.4), CONCRETE)
	_box(parent, "StreetGraveMarker", p + Vector3(0, 0.85, 0), Vector3(0.7, 1.5, 0.22), ROOF)

static func _add_city_props(parent: Node3D, props: Array) -> void:
	for item in props:
		var prop: Dictionary = item
		var name := str(prop.get("name", "StreetProp"))
		var lower := name.to_lower()
		var p := _point(prop.get("position", [0, 0, 0]))
		var yaw := float(prop.get("rotation_y", 0.0))
		if lower.begins_with("tree") or lower.begins_with("old_tree"):
			_box(parent, name + "_Trunk", p + Vector3(0, 2.0, 0), Vector3(0.8, 4.0, 0.8), TRUNK, yaw)
			_box(parent, name + "_Canopy", p + Vector3(0, 5.0, 0), Vector3(3.6, 3.0, 3.6), LEAF, yaw)
		elif lower.begins_with("house"):
			_box(parent, name + "_Building", p + Vector3(0, 3.5, 0), Vector3(10.0, 7.0, 9.0), BRICK, yaw)
			_box(parent, name + "_Roof", p + Vector3(0, 7.2, 0), Vector3(10.8, 0.5, 9.8), ROOF, yaw)
			_box(parent, name + "_Door", p + Vector3(0, 1.0, 4.56), Vector3(1.4, 2.0, 0.18), ROOF, yaw)
		elif lower.begins_with("wall_"):
			_box(parent, name, p + Vector3(0, 1.5, 0), Vector3(2.5, 3.0, 0.5), CONCRETE, yaw)
		elif lower.begins_with("car"):
			_box(parent, name + "_Body", p + Vector3(0, 0.8, 0), Vector3(2.2, 1.3, 4.6), CAR, yaw)
			_box(parent, name + "_Cabin", p + Vector3(0, 1.65, -0.25), Vector3(1.8, 0.8, 2.3), ROOF, yaw)
		elif lower.begins_with("dds2street"):
			var dims := Vector3(28.0, 0.18, 8.0)
			if lower.contains("cross"):
				dims = Vector3(22.0, 0.18, 22.0)
			elif lower.contains("corner"):
				dims = Vector3(18.0, 0.18, 18.0)
			_box(parent, name, p + Vector3(0, 0.05, 0), dims, ASPHALT, yaw)

static func _box(parent: Node3D, name: String, position: Vector3, dimensions: Vector3, color: Color, rotation_y: float = 0.0) -> void:
	var body := StaticBody3D.new()
	body.name = name
	body.position = position
	body.rotation.y = rotation_y
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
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
