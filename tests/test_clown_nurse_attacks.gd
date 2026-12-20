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
	if clown_projectiles.size() != 1 or not is_equal_approx(float(clown_projectiles[0][2]), 18.0) or not is_equal_approx(float(clown_projectiles[0][3]), 2.0):
		push_error("Clown special attack must fire a ballistic projectile with its 1.5 damage ratio and two-unit blast.")
		quit(1)
		return
	var clown_velocity: Vector3 = clown_projectiles[0][1]
	if clown_velocity.length() <= 12.0 or clown_velocity.y <= 0.0:
		push_error("Clown projectile must use the source ballistic launch calculation.")
		quit(1)
		return
	# The Unity controller clears its alternating special-attack flag as soon
	# as the target leaves specailAttackRange, even beyond the normal view range.
	clown.set("_clown_special_mode", true)
	target.global_position = Vector3(clown.view_range + 5.0, 0.0, 0.0)
	clown.set("_target_refresh_timer", 0.5)
	clown.call("_physics_process", 0.01)
	if bool(clown.get("_clown_special_mode")):
		push_error("Clown must reset its special-attack mode after the target leaves its range, including beyond view range.")
		quit(1)
		return
	target.global_position = Vector3(8.0, 0.0, 0.0)

	# Verify that the imported Clown animation events drive real enemy combat,
	# not only an isolated AnimationPlayer signal.
	clown_projectiles.clear()
	clown.set("_clown_special_mode", true)
	clown.attack_timer = 0.0
	clown.call("_start_clown_attack", "Attack01")
	var clown_visual = clown.get("_clown_visual")
	clown_visual.advance_animation(1.6)
	if clown_projectiles.size() != 1:
		push_error("Clown Attack01 OnAttack event fired " + str(clown_projectiles.size()) + " projectiles; expected exactly one. Current animation: " + str(clown_visual.get_current_animation()))
		quit(1)
		return
	if bool(clown.get("_clown_is_firing")):
		push_error("Clown Attack01 OnAttackAfter event did not clear is_firing after 1.6 seconds.")
		quit(1)
		return
	clown_visual.advance_animation(1.0)
	target.health = 100.0
	clown.attack_timer = 0.0
	clown.call("_start_clown_attack", "Attack02")
	clown_visual.advance_animation(1.05)
	var expected_melee_health := 100.0 - float(clown.get("attack_damage"))
	if not is_equal_approx(target.health, expected_melee_health) or not bool(clown.get("_clown_special_mode")):
		push_error("Clown Attack02 OnAttack event must apply its configured melee damage and enable special mode.")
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
	nurse.call("_start_nurse_skill")
	if int(nurse.get("_nurse_skill_stage")) != 1:
		push_error("Nurse special attack must enter its startup animation state.")
		quit(1)
		return
	nurse.call("_update_nurse_skill", 1.51)
	if int(nurse.get("_nurse_skill_stage")) != 1:
		push_error("Nurse skill must wait for the 95-percent Attack02_01 threshold.")
		quit(1)
		return
	nurse.call("_update_nurse_skill", 0.02)
	if int(nurse.get("_nurse_skill_stage")) != 2:
		push_error("Nurse skill must enter its 1.5-second vomit loop after startup.")
		quit(1)
		return
	nurse.call("_update_nurse_skill", 1.5)
	if int(nurse.get("_nurse_skill_stage")) != 3:
		push_error("Nurse skill did not transition into its recovery animation.")
		quit(1)
		return
	nurse.call("_update_nurse_skill", 0.95)
	if int(nurse.get("_nurse_skill_stage")) != 0 or not is_equal_approx(nurse.attack_timer, nurse.attack_interval):
		push_error("Nurse skill did not finish its recovery and restore its attack interval.")
		quit(1)
		return
	print("Clown/Nurse checks passed: Clown melee/special ranges, ballistic spit, and Nurse vomit sequence.")
	quit(0)
