extends Node3D
class_name EnemyBallisticProjectile

var velocity := Vector3.ZERO
var damage := 10.0
var blast_radius := 0.0
var source_enemy: Node3D
var life_remaining := 6.0

func setup(origin: Vector3, initial_velocity: Vector3, hit_damage: float, radius: float, source: Node3D) -> void:
	global_position = origin
	velocity = initial_velocity
	damage = maxf(0.0, hit_damage)
	blast_radius = maxf(0.0, radius)
	source_enemy = source

func _ready() -> void:
	add_to_group("projectiles")
	var visual := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.2
	mesh.height = 0.4
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.55, 0.7, 0.2) if blast_radius <= 0.0 else Color(0.75, 0.28, 0.12)
	material.emission_enabled = true
	material.emission = material.albedo_color * 0.35
	visual.material_override = material
	add_child(visual)

func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	life_remaining -= delta
	if life_remaining <= 0.0:
		_impact(global_position, null)
		return
	velocity.y -= 9.81 * delta
	var next_position := global_position + velocity * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, next_position, 1)
	if is_instance_valid(source_enemy) and source_enemy.is_inside_tree():
		query.exclude = [source_enemy.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		_impact(hit.get("position", next_position), hit.get("collider"))
		return
	global_position = next_position
	if velocity.length_squared() > 0.001:
		look_at(global_position + velocity, Vector3.UP)

func _impact(position: Vector3, direct_collider: Object) -> void:
	global_position = position
	if blast_radius > 0.0:
		for group_name in ["player", "npcs", "zombies"]:
			for candidate in get_tree().get_nodes_in_group(group_name):
				if not (candidate is Node3D) or not candidate.has_method("take_damage"):
					continue
				if candidate.global_position.distance_to(position) > blast_radius:
					continue
				_apply_damage(candidate)
	elif is_instance_valid(direct_collider) and direct_collider.has_method("take_damage"):
		if direct_collider.is_in_group("player") or direct_collider.is_in_group("npcs") or direct_collider.is_in_group("zombies"):
			_apply_damage(direct_collider)
	queue_free()

func _apply_damage(candidate: Node) -> void:
	if candidate is ZombieEnemy:
		candidate.take_damage(damage, false, source_enemy)
	else:
		candidate.take_damage(damage)
