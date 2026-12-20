extends Node3D
class_name MiantuanProjectile

var launch_direction := Vector3.FORWARD
var fly_speed := 10.0
var life_remaining := 4.0
var freeze_duration := 180.0
var source_boss: Node3D

func _ready() -> void:
	add_to_group("projectiles")
	var visual := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.35
	sphere.height = 0.7
	visual.mesh = sphere
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.72, 0.84, 0.22)
	material.emission_enabled = true
	material.emission = Color(0.3, 0.45, 0.08)
	visual.material_override = material
	add_child(visual)

func setup(start_position: Vector3, direction: Vector3, speed: float, lifetime: float, freeze_seconds: float, boss: Node3D) -> void:
	global_position = start_position
	launch_direction = direction.normalized()
	fly_speed = maxf(0.0, speed)
	life_remaining = maxf(0.0, lifetime)
	freeze_duration = maxf(0.0, freeze_seconds)
	source_boss = boss

func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	var next_position := global_position + launch_direction * fly_speed * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, next_position, 1)
	var excluded: Array[RID] = []
	if is_instance_valid(source_boss) and source_boss is CollisionObject3D and source_boss.is_inside_tree():
		excluded.append((source_boss as CollisionObject3D).get_rid())
	for group_name in ["enemies", "zombies", "bosses", "npcs", "projectiles"]:
		for node in get_tree().get_nodes_in_group(group_name):
			if node is CollisionObject3D:
				excluded.append(node.get_rid())
	query.exclude = excluded
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var collider = hit.get("collider")
		if is_instance_valid(collider) and collider.has_method("apply_movement_lock"):
			collider.call("apply_movement_lock", freeze_duration)
		queue_free()
		return
	global_position = next_position
	life_remaining -= delta
	if life_remaining <= 0.0:
		queue_free()
