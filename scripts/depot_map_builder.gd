extends RefCounted
class_name DepotMapBuilder

const FENCE := Color(0.24, 0.25, 0.24)
const CONTAINER := Color(0.31, 0.34, 0.35)
const BUILDING := Color(0.34, 0.32, 0.27)
const NEST := Color(0.10, 0.23, 0.17)
const GLOW := Color(0.18, 0.72, 0.35)

static func build(parent: Node3D, data: Dictionary) -> void:
	var center := _point(data.get("arena_center", [10.0, 0.0, 3.0]))
	var size := _point(data.get("arena_size", [100.0, 0.0, 70.0]))
	_build_bounds(parent, center, size)
	var graves: Array = data.get("grave_spawns", [])
	var grave := _point(graves[0]) if not graves.is_empty() else Vector3.ZERO
	_box(parent, "DepotGrave", grave + Vector3(0, 0.8, 0), Vector3(1.2, 1.6, 0.3), BUILDING)
	_build_nests(parent, data.get("nest_spawns", []))
	_build_props(parent, data.get("props", []))
	_build_terraces(parent)

static func _build_bounds(parent: Node3D, center: Vector3, size: Vector3) -> void:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	_box(parent, "DepotNorthFence", center + Vector3(0, 1.5, -hz), Vector3(size.x, 3.0, 0.8), FENCE)
	_box(parent, "DepotSouthFence", center + Vector3(0, 1.5, hz), Vector3(size.x, 3.0, 0.8), FENCE)
	_box(parent, "DepotWestFence", center + Vector3(-hx, 1.5, 0), Vector3(0.8, 3.0, size.z), FENCE)
	_box(parent, "DepotEastFence", center + Vector3(hx, 1.5, 0), Vector3(0.8, 3.0, size.z), FENCE)

static func _build_nests(parent: Node3D, points: Array) -> void:
	for i in range(points.size()):
		var root := Node3D.new()
		root.name = "DepotNest_%02d" % (i + 1)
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


static func _build_terraces(parent: Node3D) -> void:
	var file := FileAccess.open("res://data/maps/depot_terraces.json", FileAccess.READ)
	if file == null:
		push_warning("Depot terrace mesh data is missing; elevated resource routes may be unavailable.")
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return
	for terrace in parsed.get("terraces", []):
		var vertices := PackedVector3Array()
		for point in terrace.get("vertices", []):
			vertices.append(_point(point))
		var indices := PackedInt32Array()
		for index in terrace.get("indices", []):
			indices.append(int(index))
		if vertices.is_empty() or indices.size() < 3:
			continue
		var body := StaticBody3D.new()
		body.name = "Depot_" + str(terrace.get("name", "Terrace"))
		body.collision_layer = 1
		body.collision_mask = 1
		var position := _point(terrace.get("position", [0, 0, 0]))
		var rotation: Array = terrace.get("rotation", [0, 0, 0, 1])
		var scale := _point(terrace.get("scale", [1, 1, 1]), Vector3.ONE)
		body.position = position
		body.quaternion = Quaternion(float(rotation[0]), float(rotation[1]), float(rotation[2]), float(rotation[3]))
		body.scale = scale
		var faces := PackedVector3Array()
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(0, indices.size() - 2, 3):
			var a := vertices[indices[i]]
			var b := vertices[indices[i + 1]]
			var c := vertices[indices[i + 2]]
			faces.append(a)
			faces.append(b)
			faces.append(c)
			surface.add_vertex(a)
			surface.add_vertex(b)
			surface.add_vertex(c)
		if faces.is_empty():
			continue
		var collision := CollisionShape3D.new()
		var concave := ConcavePolygonShape3D.new()
		concave.set_faces(faces)
		concave.backface_collision = true
		collision.shape = concave
		body.add_child(collision)
		surface.generate_normals()
		var visual := MeshInstance3D.new()
		visual.mesh = surface.commit()
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.42, 0.39, 0.33)
		material.roughness = 0.95
		visual.material_override = material
		body.add_child(visual)
		parent.add_child(body)

static func _build_props(parent: Node3D, props: Array) -> void:
	for item in props:
		var prop: Dictionary = item
		var name := str(prop.get("name", "DepotProp"))
		var p := _point(prop.get("position", [0, 0, 0]))
		var lower := name.to_lower()
		if lower.begins_with("container"):
			_box(parent, name, p, Vector3(7.0, 2.9, 2.8), CONTAINER)
		elif lower.begins_with("house"):
			_box(parent, name, p, Vector3(7.0, 5.0, 7.0), BUILDING)
		elif lower.begins_with("wall"):
			_box(parent, name, p, Vector3(10.0, 5.0, 0.8), FENCE)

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

static func _point(value, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if value is Array and value.size() >= 3:
		return Vector3(float(value[0]), float(value[1]), float(value[2]))
	return fallback
