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
	var boss = ZombieScript.new()
	boss.setup("FatCook", EnemyCatalog.get_enemy_config("FatCook"), 100.0, 10.0, 1.0, true)
	root.add_child(boss)
	var target := DummyTarget.new()
	target.add_to_group("player")
	root.add_child(target)
	target.global_position = Vector3(8.0, 0.0, 0.0)
	boss.target = target
	boss.set("_fatcook_combo_cooldown", 0.0)

	if not boss.call("_update_fatcook_combo", 0.01, 8.0) or int(boss.get("_fatcook_combo_stage")) != 1:
		push_error("FatCook must enter combo focus inside comboViewRange and outside melee range.")
		quit(1)
		return
	if not is_equal_approx(float(boss.get("_fatcook_combo_cooldown")), 8.0):
		push_error("FatCook combo must use its configured eight-second cooldown.")
		quit(1)
		return
	boss.call("_update_fatcook_combo", 0.98, 8.0)
	if int(boss.get("_fatcook_combo_stage")) != 1:
		push_error("FatCook combo focus must wait for the 90-percent animation threshold.")
		quit(1)
		return
	boss.call("_update_fatcook_combo", 0.02, 8.0)
	if int(boss.get("_fatcook_combo_stage")) != 2:
		push_error("FatCook combo did not enter its repeating attack loop after focus.")
		quit(1)
		return
	target.global_position = Vector3(2.0, 0.0, 0.0)
	boss.call("_update_fatcook_combo", 0.2, 2.0)
	if not is_equal_approx(target.health, 88.0):
		push_error("FatCook combo first animation hit did not apply damageRatioCombo.")
		quit(1)
		return
	boss.call("_update_fatcook_combo", 0.6334, 2.0)
	if not is_equal_approx(target.health, 76.0):
		push_error("FatCook combo second animation hit did not apply damageRatioCombo.")
		quit(1)
		return
	target.global_position = Vector3(8.0, 0.0, 0.0)
	boss.call("_update_fatcook_combo", 3.2, 8.0)
	if int(boss.get("_fatcook_combo_stage")) != 3:
		push_error("FatCook combo loop did not transition to its end animation after comboAttackTime.")
		quit(1)
		return
	boss.call("_update_fatcook_combo", 2.13, 8.0)
	if int(boss.get("_fatcook_combo_stage")) != 4:
		push_error("FatCook combo end animation did not transition to its rest phase.")
		quit(1)
		return
	boss.call("_update_fatcook_combo", 3.0, 8.0)
	if int(boss.get("_fatcook_combo_stage")) != 0:
		push_error("FatCook combo rest phase did not return to idle.")
		quit(1)
		return

	var phase_boss = ZombieScript.new()
	phase_boss.setup("FatCook", EnemyCatalog.get_enemy_config("FatCook"), 100.0, 10.0, 1.0, true)
	root.add_child(phase_boss)
	phase_boss.target = target
	phase_boss.take_damage(1101.0)
	if phase_boss.call("_update_boss_animation_events", 0.1, 11.0):
		push_error("FatCook must not summon before completing its half-health phase.")
		quit(1)
		return
	phase_boss.call("_update_fatcook_combo", 1.0, 11.0)
	if not bool(phase_boss.get("_fatcook_half_hp_completed")):
		push_error("FatCook half-health phase did not complete after its one-second animation.")
		quit(1)
		return
	phase_boss.set("_boss_summon_cooldown", 0.0)
	if not phase_boss.call("_update_boss_animation_events", 0.01, 11.0) or not bool(phase_boss.get("_boss_summon_animation_active")):
		push_error("FatCook must begin its summon state in the source miantuan range after half-health.")
		quit(1)
		return

	print("FatCook checks passed: combo focus, two hit events, end/rest, cooldown, and half-health summon priority.")
	quit(0)
