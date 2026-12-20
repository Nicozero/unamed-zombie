extends Node3D
class_name ExplosiveProjectile

var travel_direction := Vector3.FORWARD
var travel_speed := 22.0
var damage := 120.0
var blast_radius := 4.0
var lifetime := 5.0
var owner_rid := RID()
var homing_target: Node3D
var blast_color := Color(1.0, 0.42, 0.12)
var combo_gain := 0.0
var source_player: Node

func configure(direction: Vector3, base_damage: float, radius: float, speed: float, source_rid: RID, color: Color, combo_value: float = 0.0, player: Node = null) -> void:
	travel_direction = direction.normalized()
	damage = base_damage
	blast_radius = radius
	travel_speed = speed
	owner_rid = source_rid
	blast_color = color
	combo_gain = combo_value
	source_player = player
	var visual := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.16
	mesh.height = 0.32
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = blast_color
	material.emission_enabled = true
	material.emission = blast_color
	material.emission_energy_multiplier = 1.2
	visual.material_override = material
	add_child(visual)

func _process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		explode_at(global_position)
		return
	if is_instance_valid(homing_target):
		var target_point: Vector3 = homing_target.global_position + Vector3.UP * 0.8
		var desired_direction := (target_point - global_position).normalized()
		travel_direction = travel_direction.slerp(desired_direction, clampf(delta * 2.5, 0.0, 1.0)).normalized()
	var next_position := global_position + travel_direction * travel_speed * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, next_position)
	query.exclude = [owner_rid]
	query.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		explode_at(hit.get("position", next_position))
	else:
		global_position = next_position

func explode_at(position: Vector3) -> void:
	global_position = position
	var hit_any := false
	for enemy in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(enemy) or not enemy.has_method("take_damage"):
			continue
		var distance: float = enemy.global_position.distance_to(position)
		if distance > blast_radius:
			continue
		var falloff: float = 1.0 - (distance / blast_radius) * 0.65
		var hit_damage := damage * maxf(0.35, falloff)
		if is_instance_valid(source_player) and enemy.has_method("take_weapon_damage"):
			enemy.take_weapon_damage(hit_damage, str(source_player.weapon_type), 0.0, true, source_player as Node3D)
		else:
			enemy.take_damage(hit_damage)
		hit_any = true
	if hit_any and is_instance_valid(source_player) and source_player.has_method("add_combo_value"):
		source_player.add_combo_value(combo_gain)
	queue_free()
