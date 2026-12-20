extends Node3D
class_name HalloweenWindProjectile

var travel_direction := Vector3.FORWARD
var travel_speed := 8.0
var damage := 10.0
var life_remaining := 4.0
var source_boss: Node3D

func setup(origin: Vector3, direction: Vector3, speed: float, lifetime: float, hit_damage: float, source: Node3D) -> void:
	global_position = origin
	travel_direction = direction.normalized()
	travel_speed = maxf(0.1, speed)
	life_remaining = maxf(0.1, lifetime)
	damage = maxf(0.0, hit_damage)
	source_boss = source

func _ready() -> void:
	add_to_group("projectiles")
	var visual := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.14
	mesh.height = 0.28
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.32, 0.9, 0.45)
	material.emission_enabled = true
	material.emission = Color(0.12, 0.8, 0.28)
	material.emission_energy_multiplier = 1.4
	visual.material_override = material
	add_child(visual)

func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	life_remaining -= delta
	if life_remaining <= 0.0:
		queue_free()
		return
	var next_position := global_position + travel_direction * travel_speed * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, next_position, 1)
	if is_instance_valid(source_boss) and source_boss.is_inside_tree():
		query.exclude = [source_boss.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var collider = hit.get("collider")
		if is_instance_valid(collider) and collider.has_method("take_damage") and (collider.is_in_group("player") or collider.is_in_group("npcs") or collider.is_in_group("zombies")):
			if collider is ZombieEnemy:
				collider.take_damage(damage, false, source_boss)
			else:
				collider.take_damage(damage)
		queue_free()
		return
	global_position = next_position
	if travel_direction.length_squared() > 0.001:
		look_at(global_position + travel_direction, Vector3.UP)
