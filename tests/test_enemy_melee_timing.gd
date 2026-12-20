extends SceneTree

const ZombieScript = preload("res://scripts/zombie.gd")
const EnemyCatalog = preload("res://scripts/enemy_catalog.gd")

class DamageDummy:
	extends Node3D
	var health := 100.0
	var is_dead := false
	func take_damage(amount: float) -> void:
		health = maxf(0.0, health - amount)
		is_dead = health <= 0.0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	EnemyCatalog.load_all()
	var zombie = ZombieScript.new()
	zombie.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
	root.add_child(zombie)
	var target := DamageDummy.new()
	target.add_to_group("player")
	root.add_child(target)
	target.global_position = Vector3(0.5, 0.0, 0.0)
	zombie.target = target
	zombie._start_zombie_melee_attack(1)
	if not is_equal_approx(zombie._melee_attack_state_timer, 1.0) or not is_equal_approx(zombie._melee_hit_timer, 0.43333334) or not is_equal_approx(zombie.attack_timer, 1.6):
		push_error("Zombie Attack02 must schedule its 0.4333-second hit within the one-second attack state and start the 1.6-second cooldown at entry.")
		quit(1)
		return
	zombie._update_zombie_melee_attack_state(0.2)
	if not is_equal_approx(target.health, 100.0):
		push_error("Zombie Attack02 must not apply damage before its Unity OnAttack animation event.")
		quit(1)
		return
	zombie._update_zombie_melee_attack_state(0.24)
	if not is_equal_approx(target.health, 100.0 - zombie.attack_damage):
		push_error("Zombie Attack02 must apply its hit at the imported Unity 0.4333-second OnAttack event.")
		quit(1)
		return
	if zombie._melee_attack_state_timer <= 0.0 or zombie._melee_hit_pending:
		push_error("The zombie attack state must continue through the one-second source clip after its hit event.")
		quit(1)
		return
	zombie._start_zombie_melee_attack(2)
	if not is_equal_approx(zombie._melee_hit_timer, 0.36666667):
		push_error("Zombie Attack03 must use its 0.3667-second OnAttack event.")
		quit(1)
		return
	zombie._start_zombie_melee_attack(0)
	if not is_equal_approx(zombie._melee_hit_timer, 1.0):
		push_error("Zombie Attack01 must use its one-second OnAttack event.")
		quit(1)
		return
	zombie.take_damage(1.0, true, target)
	if zombie._melee_attack_state_timer > 0.0 or zombie._melee_hit_pending or zombie._melee_voice_pending or not is_equal_approx(zombie._injured_timer, 0.9):
		push_error("A player hit must interrupt a pending Zombie attack and enter the source injured state.")
		quit(1)
		return
	print("Enemy melee timing checks passed: all three Unity attack event offsets and one-second attack-state lock.")
	quit(0)
