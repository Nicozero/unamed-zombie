extends Node3D
class_name SkillGrenadeProjectile

var velocity := Vector3.ZERO
var damage := 21.0
var blast_radius := 3.0
var owner_rid := RID()
var owner_player: Node3D
var life_remaining := 10.0

func setup(start_position: Vector3, initial_velocity: Vector3, hit_damage: float, radius: float, owner: Node) -> void:
	global_position = start_position
	velocity = initial_velocity
	damage = maxf(0.0, hit_damage)
	blast_radius = maxf(0.0, radius)
	if owner is CollisionObject3D:
		owner_rid = (owner as CollisionObject3D).get_rid()
	if owner is Node3D:
		owner_player = owner as Node3D

func _ready() -> void:
	add_to_group("projectiles")
	var visual := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.18
	mesh.height = 0.36
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.18, 0.32, 0.12)
	visual.material_override = material
	add_child(visual)

func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	velocity.y -= 9.81 * delta
	var next_position := global_position + velocity * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, next_position, 1)
	if owner_rid.is_valid():
		query.exclude = [owner_rid]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		explode_at(hit.get("position", next_position))
		return
	global_position = next_position
	life_remaining -= delta
	if life_remaining <= 0.0:
		explode_at(global_position)

func explode_at(position: Vector3) -> void:
	global_position = position
	for enemy in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(enemy) or enemy.is_dead or enemy.is_charmed:
			continue
		var target_point: Vector3 = enemy.global_position + Vector3.UP * 0.8
		if target_point.distance_to(position) > blast_radius:
			continue
		var ray_start: Vector3 = position + Vector3.UP * 0.05
		var query := PhysicsRayQueryParameters3D.create(ray_start, target_point, 1)
		var excluded: Array[RID] = []
		if owner_rid.is_valid():
			excluded.append(owner_rid)
		for other in get_tree().get_nodes_in_group("zombies"):
			if other != enemy and other is CollisionObject3D:
				excluded.append((other as CollisionObject3D).get_rid())
		query.exclude = excluded
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or hit.get("collider") == enemy:
			if enemy is ZombieEnemy:
				enemy.take_damage(damage, true, owner_player)
			else:
				enemy.take_damage(damage, true)
	queue_free()
