extends Node3D
class_name SharkHomingProjectile

var target: Node3D
var speed := 20.0
var damage := 10.0
var life_remaining := 10.0
var source_boss: Node3D
var direction := Vector3.FORWARD
const TURN_RATE := 12.5663706144
const SOURCE_MAX_LIFETIME := 5.0

func setup(start_position: Vector3, target_node: Node3D, fly_speed: float, lifetime: float, hit_damage: float, source: Node3D) -> void:
	global_position = start_position
	target = target_node
	speed = maxf(0.1, fly_speed)
	life_remaining = minf(maxf(0.1, lifetime), SOURCE_MAX_LIFETIME)
	damage = maxf(0.0, hit_damage)
	source_boss = source
	if is_instance_valid(target):
		direction = (target.global_position + Vector3.UP * 0.8 - global_position).normalized()

func _ready() -> void:
	add_to_group("projectiles")
	var visual := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.18
	mesh.height = 0.36
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.15, 0.62, 0.78)
	visual.material_override = material
	add_child(visual)

func _sphere_hits(space: PhysicsDirectSpaceState3D, at_position: Vector3, radius: float, excluded: Array[RID]) -> Array[Dictionary]:
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, at_position)
	query.collision_mask = 1
	query.exclude = excluded
	return space.intersect_shape(query, 16)

func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	if not is_instance_valid(target) or not target.is_inside_tree():
		queue_free()
		return
	life_remaining -= delta
	if life_remaining <= 0.0:
		queue_free()
		return
	var target_point: Vector3 = target.global_position + Vector3.UP * 0.8
	var desired_direction := (target_point - global_position).normalized()
	var angle := direction.angle_to(desired_direction)
	if angle > 0.0001:
		direction = direction.slerp(desired_direction, minf(1.0, TURN_RATE * delta / angle)).normalized()
	var next_position := global_position + direction * speed * delta
	var excluded: Array[RID] = []
	if is_instance_valid(source_boss) and source_boss.is_inside_tree():
		excluded.append(source_boss.get_rid())
	for enemy in get_tree().get_nodes_in_group("zombies"):
		if enemy is CollisionObject3D:
			excluded.append((enemy as CollisionObject3D).get_rid())
	var space := get_world_3d().direct_space_state
	# Source first checks a 0.4-unit overlap against the locked target, then
	# sweeps a 0.3-unit sphere through the remaining path.
	var target_hits := _sphere_hits(space, global_position, 0.4, excluded)
	for target_hit in target_hits:
		if target_hit.get("collider") == target:
			if target.has_method("take_damage"):
				target.call("take_damage", damage)
			queue_free()
			return
	var sweep_hits := _sphere_hits(space, next_position, 0.3, excluded)
	if not sweep_hits.is_empty():
		var collider = sweep_hits[0].get("collider")
		if is_instance_valid(collider) and (collider.is_in_group("player") or collider.is_in_group("npcs")) and collider.has_method("take_damage"):
			collider.call("take_damage", damage)
		elif is_instance_valid(collider) and (collider.is_in_group("ignore_projectile") or collider.is_in_group("zombie_graves")):
			global_position = next_position
			return
		queue_free()
		return
	global_position = next_position
	look_at(global_position + direction, Vector3.UP)
