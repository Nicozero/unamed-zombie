extends StaticBody3D
class_name SkillDecoy

var health := 300.0
var taunt_radius := 10.0
var taunt_interval := 5.0
var explosion_damage := 30.0
var explosion_radius := 5.0
var _taunt_timer := 0.0

func setup(starting_health: float, radius: float, interval: float, damage: float, damage_radius: float) -> void:
	health = maxf(1.0, starting_health)
	taunt_radius = maxf(0.0, radius)
	taunt_interval = maxf(0.1, interval)
	explosion_damage = maxf(0.0, damage)
	explosion_radius = maxf(0.0, damage_radius)

func _ready() -> void:
	add_to_group("guardian_forces")
	collision_layer = 1
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.5
	shape.shape = capsule
	shape.position.y = 0.75
	add_child(shape)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.65, 1.4, 0.35)
	visual.mesh = mesh
	visual.position.y = 0.7
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.68, 0.48, 0.16)
	visual.material_override = material
	add_child(visual)

func activate() -> void:
	_taunt_nearby()
	_taunt_timer = taunt_interval

func _physics_process(delta: float) -> void:
	_taunt_timer -= delta
	if _taunt_timer <= 0.0:
		_taunt_nearby()
		_taunt_timer = taunt_interval

func _taunt_nearby() -> void:
	for enemy in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(enemy) or enemy.is_dead or enemy.is_charmed:
			continue
		if enemy.global_position.distance_to(global_position) <= taunt_radius:
			if enemy.has_method("apply_permanent_taunt"):
				enemy.call("apply_permanent_taunt", self)

func take_damage(amount: float) -> void:
	if amount <= 0.0 or health <= 0.0:
		return
	health = maxf(0.0, health - amount)
	if health <= 0.0:
		_trigger_explosion()
		queue_free()

func _trigger_explosion() -> void:
	for enemy in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(enemy) or enemy.is_dead or enemy.is_charmed:
			continue
		if enemy.global_position.distance_to(global_position) > explosion_radius:
			continue
		var from: Vector3 = global_position + Vector3.UP * 0.8
		var to: Vector3 = enemy.global_position + Vector3.UP * 0.8
		var query := PhysicsRayQueryParameters3D.create(from, to, 1)
		query.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or hit.get("collider") == enemy:
			if enemy is ZombieEnemy:
				enemy.take_damage(explosion_damage, false, self)
			else:
				enemy.take_damage(explosion_damage, false)
