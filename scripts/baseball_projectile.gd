extends Node3D
class_name BaseballProjectile

var launch_direction := Vector3.FORWARD
var fly_speed := 35.0
var life_remaining := 5.0
var damage := 1.0
var source_turret: Node3D
var attacker: Node3D

func _ready() -> void:
	add_to_group("projectiles")
	var visual := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.12
	mesh.height = 0.24
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.92, 0.78, 0.42)
	visual.material_override = material
	add_child(visual)

func setup(start_position: Vector3, direction: Vector3, speed: float, lifetime: float, hit_damage: float, turret: Node3D, attacker_node: Node3D = null) -> void:
	global_position = start_position
	launch_direction = direction.normalized()
	fly_speed = maxf(0.0, speed)
	life_remaining = maxf(0.0, lifetime)
	damage = maxf(0.0, hit_damage)
	source_turret = turret
	attacker = attacker_node

func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	var next_position := global_position + launch_direction * fly_speed * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, next_position, 1)
	var excluded: Array[RID] = []
	if is_instance_valid(source_turret) and source_turret is CollisionObject3D and source_turret.is_inside_tree():
		excluded.append((source_turret as CollisionObject3D).get_rid())
	query.exclude = excluded
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var collider = hit.get("collider")
		if is_instance_valid(collider) and collider.is_in_group("zombies") and collider.has_method("take_damage"):
			if collider is ZombieEnemy:
				var hit_owner := attacker if is_instance_valid(attacker) else source_turret
				collider.take_damage(damage, is_instance_valid(attacker), hit_owner)
			else:
				collider.take_damage(damage, false)
		queue_free()
		return
	global_position = next_position
	life_remaining -= delta
	if life_remaining <= 0.0:
		queue_free()
