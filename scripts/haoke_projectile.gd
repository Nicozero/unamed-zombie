extends Node3D
class_name HaokeRockProjectile

var velocity := Vector3.ZERO
var damage := 1.0
var blast_radius := 2.0
var source_boss: Node3D
var life_remaining := 2.0

func setup(start_position: Vector3, target_position: Vector3, speed: float, hit_damage: float, radius: float, source: Node3D) -> void:
	global_position = start_position
	var displacement: Vector3 = target_position - start_position
	var distance: float = displacement.length()
	var safe_speed := maxf(0.1, speed)
	var flight_time := distance / safe_speed
	var vertical_speed := 0.5 * 9.81 * flight_time
	velocity = displacement.normalized() * safe_speed + Vector3.UP * vertical_speed
	damage = maxf(0.0, hit_damage)
	blast_radius = maxf(0.0, radius)
	source_boss = source

func _ready() -> void:
	add_to_group("projectiles")
	var visual := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.32
	mesh.height = 0.64
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.32, 0.29, 0.24)
	visual.material_override = material
	add_child(visual)

func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	velocity.y -= 9.81 * delta
	var next_position := global_position + velocity * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, next_position, 1)
	if is_instance_valid(source_boss) and source_boss.is_inside_tree():
		query.exclude = [source_boss.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		explode_at(hit.get("position", next_position))
		return
	global_position = next_position
	life_remaining -= delta
	if life_remaining <= 0.0:
		queue_free()

func explode_at(position: Vector3) -> void:
	global_position = position
	for target_node in get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("npcs"):
		if not is_instance_valid(target_node) or not target_node.has_method("take_damage"):
			continue
		var target_point: Vector3 = target_node.global_position + Vector3.UP * 0.8
		if target_point.distance_to(position) >= blast_radius:
			continue
		var ray_from: Vector3 = position + Vector3.UP * 0.05
		var query := PhysicsRayQueryParameters3D.create(ray_from, target_point, 1)
		if is_instance_valid(source_boss) and source_boss.is_inside_tree():
			query.exclude = [source_boss.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or hit.get("collider") == target_node:
			target_node.call("take_damage", damage)
	queue_free()
