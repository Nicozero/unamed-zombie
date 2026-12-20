extends SceneTree

const ZombieScript = preload("res://scripts/zombie.gd")
const EnemyCatalog = preload("res://scripts/enemy_catalog.gd")

class DummyTarget:
	extends Node3D
	var health := 100.0
	func take_damage(amount: float) -> void:
		health = maxf(0.0, health - amount)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	EnemyCatalog.load_all()
	var target := DummyTarget.new()
	target.add_to_group("player")
	root.add_child(target)
	target.global_position = Vector3(8.0, 0.0, 0.0)

	var clown = ZombieScript.new()
	clown.setup("Clown", EnemyCatalog.get_enemy_config("Clown"), 100.0, 10.0, 1.0, false)
	root.add_child(clown)
	clown.target = target
	if not is_equal_approx(clown.attack_range, 1.5) or not is_equal_approx(float(clown.get("_clown_special_range")), 10.0):
		push_error("Clown must keep its 1.5-unit melee range separate from its 10-unit special range.")
		quit(1)
		return
	clown._melee_attack()
	if not bool(clown.get("_clown_special_mode")):
		push_error("Clown must enable its special attack mode after its melee attack.")
		quit(1)
		return
	var clown_projectiles: Array = []
	clown.enemy_ballistic_projectile_requested.connect(func(origin: Vector3, velocity: Vector3, damage: float, radius: float, _source: Node3D):
		clown_projectiles.append([origin, velocity, damage, radius]))
	clown._ranged_attack()
	if clown_projectiles.size() != 1 or not is_equal_approx(float(clown_projectiles[0][2]), 15.0) or not is_equal_approx(float(clown_projectiles[0][3]), 2.0):
		push_error("Clown special attack must fire a ballistic projectile with its 1.5 damage ratio and two-unit blast.")
		quit(1)
		return
	var clown_velocity: Vector3 = clown_projectiles[0][1]
	if clown_velocity.length() <= 12.0 or clown_velocity.y <= 0.0:
		push_error("Clown projectile must use the source ballistic launch calculation.")
		quit(1)
		return

	var nurse = ZombieScript.new()
	nurse.setup("Nurse", EnemyCatalog.get_enemy_config("Nurse"), 100.0, 10.0, 1.0, false)
	root.add_child(nurse)
	nurse.target = target
	var nurse_projectiles: Array = []
	nurse.enemy_ballistic_projectile_requested.connect(func(origin: Vector3, velocity: Vector3, damage: float, radius: float, _source: Node3D):
		nurse_projectiles.append([origin, velocity, damage, radius]))
	nurse._ranged_attack()
	if nurse_projectiles.size() != 1 or not is_equal_approx(float(nurse_projectiles[0][2]), 10.0) or not is_zero_approx(float(nurse_projectiles[0][3])):
		push_error("Nurse spit attack must fire a direct ballistic projectile using its configured damage.")
		quit(1)
		return
	print("Clown/Nurse checks passed: separate Clown melee/special ranges and ballistic projectile damage.")
	quit(0)
