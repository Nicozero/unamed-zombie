extends SceneTree

const ZombieScript = preload("res://scripts/zombie.gd")
const PlayerScript = preload("res://scripts/player.gd")
const EnemyCatalog = preload("res://scripts/enemy_catalog.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	EnemyCatalog.load_all()
	var halloween := ZombieScript.new()
	halloween.setup("Halloween", {"extra": {"replicationCDTime": 25.0}}, 100.0, 1.0, 1.0, true)
	var halloween_events: Array = []
	halloween.summon_minions_requested.connect(func(kind: String, count: int, origin: Vector3) -> void:
		halloween_events.append({"kind": kind, "count": count})
	)
	halloween.call("_update_halloween_special", 0.49, 100.0)
	if not halloween_events.is_empty() or not bool(halloween.get("_boss_summon_animation_active")):
		push_error("Halloween replication did not enter its source animation state.")
		quit(1)
		return
	halloween.call("_update_halloween_special", 0.49, 100.0)
	if not halloween_events.is_empty():
		push_error("Halloween replication fired before the source animation reached 50 percent.")
		quit(1)
		return
	halloween.call("_update_halloween_special", 0.01, 100.0)
	if halloween_events.size() != 1 or halloween_events[0].kind != "HalloweenSub" or halloween_events[0].count != 2:
		push_error("Halloween replication did not spawn two minions at the source 50-percent animation event.")
		quit(1)
		return
	halloween.call("_update_halloween_special", 0.5, 100.0)
	if halloween.get("_boss_summon_animation_active") or absf(float(halloween.get("_boss_summon_cooldown")) - 24.0) > 0.001:
		push_error("Halloween replication animation or source 25-second cooldown was not preserved.")
		quit(1)
		return
	var halloween_elite := ZombieScript.new()
	halloween_elite.setup("Halloween_E", {"extra": {"replicationCDTime": 30.0}}, 100.0, 1.0, 1.0, true)
	var halloween_elite_events: Array = []
	halloween_elite.summon_minions_requested.connect(func(kind: String, count: int, origin: Vector3) -> void:
		halloween_elite_events.append({"kind": kind, "count": count})
	)
	halloween_elite.call("_update_halloween_special", 0.5, 100.0)
	if not halloween_elite_events.is_empty():
		push_error("Elite Halloween replication fired before its 50-percent animation event.")
		quit(1)
		return
	halloween_elite.call("_update_halloween_special", 0.5, 100.0)
	if halloween_elite_events.size() != 1 or halloween_elite_events[0].kind != "HalloweenSub_E" or halloween_elite_events[0].count != 3:
		push_error("Elite Halloween replication did not spawn three minions at 50 percent.")
		quit(1)
		return
	halloween_elite.call("_update_halloween_special", 0.5, 100.0)
	if absf(float(halloween_elite.get("_boss_summon_cooldown")) - 29.0) > 0.001:
		push_error("Elite Halloween replication did not use the source 30-second cooldown.")
		quit(1)
		return

	var fatcook := ZombieScript.new()
	fatcook.setup("FatCook", EnemyCatalog.get_enemy_config("FatCook"), 100.0, 1.0, 1.0, true)
	fatcook.set("_boss_phase_triggered", true)
	fatcook.set("_fatcook_half_hp_completed", true)
	fatcook.set("_fatcook_miantuan_cooldown", 0.0)
	var fatcook_target := Node3D.new()
	fatcook_target.position = Vector3(11.5, 0.0, 0.0)
	fatcook.target = fatcook_target
	var fatcook_events: Array = []
	var projectile_events: Array = []
	fatcook.summon_minions_requested.connect(func(kind: String, count: int, origin: Vector3) -> void:
		fatcook_events.append({"kind": kind, "count": count})
	)
	fatcook.miantuan_projectiles_requested.connect(func(source_boss: Node3D, origin: Vector3, directions: Array, speed: float, lifetime: float, freeze_duration: float) -> void:
		projectile_events.append({"directions": directions, "speed": speed, "lifetime": lifetime, "freeze": freeze_duration})
	)
	fatcook.call("_update_fatcook_combo", 0.7666, 11.5)
	fatcook.call("_update_boss_animation_events", 0.7666, 11.5)
	if not fatcook_events.is_empty():
		push_error("FatCook summon fired before the source 0.7667-second animation event.")
		quit(1)
		return
	fatcook.call("_update_fatcook_combo", 0.0001, 11.5)
	fatcook.call("_update_boss_animation_events", 0.0001, 11.5)
	if fatcook_events.size() != 1 or fatcook_events[0].kind != "BoomerTimer" or fatcook_events[0].count != 8:
		push_error("FatCook did not spawn eight BoomerTimer minions at the source Skill02 animation event.")
		quit(1)
		return
	fatcook.call("_update_fatcook_combo", 0.2333, 11.5)
	fatcook.call("_update_boss_animation_events", 0.2333, 11.5)
	fatcook.call("_update_fatcook_combo", 1.3999, 11.5)
	fatcook.call("_update_boss_animation_events", 1.3999, 11.5)
	if not projectile_events.is_empty():
		push_error("FatCook Miantuan projectiles fired before the source Skill03 1.4-second event.")
		quit(1)
		return
	fatcook.call("_update_fatcook_combo", 0.0001, 11.5)
	fatcook.call("_update_boss_animation_events", 0.0001, 11.5)
	if projectile_events.size() != 1 or projectile_events[0].directions.size() != 3 or projectile_events[0].speed != 35.0 or projectile_events[0].lifetime != 4.0 or projectile_events[0].freeze != 3.0:
		push_error("FatCook Skill03 event did not emit three source-speed freeze projectiles.")
		quit(1)
		return
	if float(fatcook.get("_fatcook_miantuan_cooldown")) < 9.5:
		push_error("FatCook must start its configured 12-second Miantuan cooldown on summon-state entry.")
		quit(1)
		return
	fatcook.call("_update_fatcook_combo", 1.0, 11.5)
	fatcook.call("_update_boss_animation_events", 1.0, 11.5)
	if fatcook_events.size() != 1:
		push_error("FatCook must not repeat its summon before the configured Miantuan cooldown expires.")
		quit(1)
		return
	fatcook.set("_fatcook_miantuan_cooldown", 0.0)
	fatcook.call("_update_fatcook_combo", 0.1, 8.0)
	fatcook.call("_update_boss_animation_events", 0.1, 8.0)
	if fatcook_events.size() != 1:
		push_error("FatCook must respect the source 10-to-12-unit Miantuan range.")
		quit(1)
		return
	var frozen_player = PlayerScript.new()
	frozen_player.apply_movement_lock(180.0)
	if frozen_player.movement_lock_remaining != 180.0:
		push_error("Miantuan projectile did not apply the source 180-second player movement lock.")
		quit(1)
		return
	var fatcook_elite := ZombieScript.new()
	fatcook_elite.setup("FatCook_E", EnemyCatalog.get_enemy_config("FatCook_E"), 100.0, 1.0, 1.0, true)
	fatcook_elite.set("_boss_phase_triggered", true)
	fatcook_elite.set("_fatcook_half_hp_completed", true)
	fatcook_elite.set("_boss_config_extra", EnemyCatalog.get_enemy_config("FatCook_E").get("extra", {}))
	fatcook_elite.set("_fatcook_miantuan_cooldown", 0.0)
	var fatcook_elite_events: Array = []
	fatcook_elite.summon_minions_requested.connect(func(kind: String, count: int, origin: Vector3) -> void:
		fatcook_elite_events.append({"kind": kind, "count": count})
	)
	fatcook_elite.call("_update_fatcook_combo", 0.7667, 16.0)
	fatcook_elite.call("_update_boss_animation_events", 0.7667, 16.0)
	if fatcook_elite_events.size() != 1 or fatcook_elite_events[0].kind != "BoomerTimer_E" or fatcook_elite_events[0].count != 12:
		push_error("Elite FatCook did not spawn twelve elite Boomer minions at the summon event.")
		quit(1)
		return
	if not is_equal_approx(float(fatcook_elite.get("_fatcook_miantuan_cooldown")), 10.0):
		push_error("Elite FatCook must reset its shared summon/Miantuan cooldown to the configured 10 seconds.")
		quit(1)
		return
	var death_probe := ZombieScript.new()
	death_probe.setup("FatCook", EnemyCatalog.get_enemy_config("FatCook"), 100.0, 1.0, 1.0, true)
	var death_stages: Array[String] = []
	death_probe.boss_death_half.connect(func() -> void: death_stages.append("half"))
	death_probe.boss_death_finished.connect(func(_enemy_type: String) -> void: death_stages.append("finished"))
	death_probe.take_damage(death_probe.health + 1.0)
	if not death_probe.is_dead or not death_stages.is_empty():
		push_error("Boss death sequence must begin on lethal damage and defer its 30%/100% callbacks.")
		quit(1)
		return
	death_probe._physics_process(0.29)
	if not death_stages.is_empty():
		push_error("Boss death half callback fired before the source 30% Death01 point.")
		quit(1)
		return
	death_probe._physics_process(0.02)
	if death_stages != ["half"]:
		push_error("Boss death half callback did not fire at the source 30% Death01 point.")
		quit(1)
		return
	death_probe._physics_process(0.68)
	if death_stages != ["half"]:
		push_error("Boss death completion fired before the source Death01 clip ended.")
		quit(1)
		return
	death_probe._physics_process(0.02)
	if death_stages != ["half", "finished"]:
		push_error("Boss death completion did not fire at the source 100% Death01 point.")
		quit(1)
		return
	print("Boss animation event checks passed: Halloween replication, FatCook summons, and Miantuan freeze projectiles.")
	quit(0)
