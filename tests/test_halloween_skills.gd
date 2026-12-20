extends SceneTree

const ZombieScript = preload("res://scripts/zombie.gd")
const GameScript = preload("res://scripts/game.gd")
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
	boss.setup("Halloween", {
		"damage_ratio": 2.6,
		"extra": {
			"WindSwordRange": 20.0, "WindSwordCDTime": 8.0,
			"WindSwordDmgRatio": 1.0, "WindSwordSpeed": 8.0,
			"replicationCDTime": 25.0
		}
	}, 100.0, 10.0, 1.0, true)
	root.add_child(boss)
	var target := DummyTarget.new()
	target.add_to_group("player")
	root.add_child(target)
	target.global_position = Vector3(10.0, 0.0, 0.0)
	boss.target = target

	var projectile_events: Array = []
	boss.halloween_projectiles_requested.connect(func(origin: Vector3, directions: Array, speed: float, lifetime: float, damage: float, _source: Node3D):
		projectile_events.append([origin, directions, speed, lifetime, damage]))
	var summon_events: Array = []
	boss.summon_minions_requested.connect(func(minion_type: String, count: int, _origin: Vector3):
		summon_events.append([minion_type, count]))

	if not boss.call("_update_halloween_special", 0.01, 10.0) or not bool(boss.get("_halloween_windsword_active")):
		push_error("Halloween must prioritize WindSword before its ready replication skill.")
		quit(1)
		return
	if not is_equal_approx(float(boss.get("_halloween_windsword_cooldown")), 8.0):
		push_error("Halloween WindSword must use its source eight-second cooldown.")
		quit(1)
		return
	boss.call("_update_halloween_special", 3.09, 10.0)
	if not projectile_events.is_empty():
		push_error("Halloween WindSword must wait for its Unity OnAttack animation event.")
		quit(1)
		return
	boss.call("_update_halloween_special", 0.02, 10.0)
	if projectile_events.size() != 1:
		push_error("Halloween WindSword did not emit its three projectiles at the source animation event.")
		quit(1)
		return
	var event_data: Array = projectile_events[0]
	var directions: Array = event_data[1]
	if directions.size() != 3 or not is_equal_approx(float(event_data[2]), 8.0) or not is_equal_approx(float(event_data[3]), 4.0) or not is_equal_approx(float(event_data[4]), 26.0):
		push_error("Halloween WindSword projectile count, speed, lifetime, or damage does not match source config.")
		quit(1)
		return
	var center_direction: Vector3 = directions[1]
	if center_direction.distance_to(Vector3.RIGHT) > 0.01 or not is_equal_approx(center_direction.length(), 1.0):
		push_error("Halloween WindSword center projectile direction is invalid.")
		quit(1)
		return
	boss.call("_update_halloween_special", 1.2, 10.0)
	if bool(boss.get("_halloween_windsword_active")):
		push_error("Halloween WindSword must finish its source animation after the projectile event.")
		quit(1)
		return
	if not boss.call("_update_halloween_special", 0.01, 10.0) or not bool(boss.get("_boss_summon_animation_active")):
		push_error("Halloween replication must follow WindSword when its own cooldown is ready.")
		quit(1)
		return
	if not is_equal_approx(float(boss.get("_boss_summon_cooldown")), 25.0):
		push_error("Halloween replication must start its configured cooldown on state entry.")
		quit(1)
		return
	boss.call("_update_halloween_special", 0.49, 10.0)
	if not summon_events.is_empty():
		push_error("Halloween replication must wait for the half-animation summon event.")
		quit(1)
		return
	boss.call("_update_halloween_special", 0.01, 10.0)
	if summon_events.size() != 1 or summon_events[0] != ["HalloweenSub", 2]:
		push_error("Halloween replication did not request the source two HalloweenSub minions.")
		quit(1)
		return
	boss.call("_update_halloween_special", 0.5, 10.0)
	if bool(boss.get("_boss_summon_animation_active")):
		push_error("Halloween replication animation did not return to idle after one second.")
		quit(1)
		return

	var minion = ZombieScript.new()
	minion.setup("HalloweenSub", {
		"damage_ratio": 1.1,
		"extra": {
			"LifeTime": 20.0, "WindSwordRange": 12.0,
			"WindSwordCDTime": 17.0, "WindSwordDmgRatio": 0.5,
			"WindSwordSpeed": 8.0
		}
	}, 100.0, 10.0, 1.0, false)
	root.add_child(minion)
	minion.target = target
	minion.global_position = Vector3.ZERO
	minion.set("_halloween_windsword_cooldown", 0.0)
	var minion_projectiles: Array = []
	minion.halloween_projectiles_requested.connect(func(origin: Vector3, dirs: Array, speed: float, lifetime: float, damage: float, _source: Node3D):
		minion_projectiles.append([dirs, speed, lifetime, damage]))
	if not minion.call("_update_halloween_sub_windsword", 0.01, 10.0):
		push_error("HalloweenSub must enter its own WindSword state when its cooldown is ready.")
		quit(1)
		return
	minion.call("_update_halloween_sub_windsword", 3.11, 10.0)
	if minion_projectiles.size() != 1 or not is_equal_approx(float(minion_projectiles[0][1]), 8.0) or not is_equal_approx(float(minion_projectiles[0][3]), 5.5):
		push_error("HalloweenSub WindSword did not use its own source speed and damage ratio.")
		quit(1)
		return
	var lifetime_event: Array = []
	minion.died.connect(func(reward: int, player_kill: bool): lifetime_event.append([reward, player_kill]))
	minion.call("_physics_process", 20.0)
	if lifetime_event.size() != 1 or lifetime_event[0] != [0, false]:
		push_error("HalloweenSub must expire at its source 20-second lifetime without awarding a player kill.")
		quit(1)
		return
	var game = GameScript.new()
	var source_boss = ZombieScript.new()
	source_boss.setup("Halloween", {"hp_ratio": 1.0}, 1000.0, 10.0, 1.0, true)
	var normal_sub = ZombieScript.new()
	var normal_sub_config := EnemyCatalog.get_enemy_config("HalloweenSub")
	normal_sub.setup("HalloweenSub", normal_sub_config, 55.0, 10.0, 1.0, false)
	game.call("_apply_halloween_minion_scaling", normal_sub, normal_sub_config, source_boss)
	if not is_equal_approx(normal_sub.max_health, 100.0) or not is_equal_approx(normal_sub.health, 100.0):
		push_error("Normal HalloweenSub HP must scale from boss maximum HP by replicationHpRatio 0.1.")
		quit(1)
		return
	var elite_sub = ZombieScript.new()
	var elite_sub_config := EnemyCatalog.get_enemy_config("HalloweenSub_E")
	elite_sub.setup("HalloweenSub_E", elite_sub_config, 55.0, 10.0, 1.0, false)
	game.call("_apply_halloween_minion_scaling", elite_sub, elite_sub_config, source_boss)
	if not is_equal_approx(elite_sub.max_health, 200.0) or not is_equal_approx(elite_sub.health, 200.0):
		push_error("Elite HalloweenSub HP must scale from boss maximum HP by replicationHpRatio 0.2.")
		quit(1)
		return
	print("Halloween checks passed: boss WindSword, replication, summoned minion WindSword, lifetime, and HP scaling.")
	quit(0)
