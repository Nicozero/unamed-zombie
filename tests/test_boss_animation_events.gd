extends SceneTree

const ZombieScript = preload("res://scripts/zombie.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var halloween := ZombieScript.new()
	halloween.setup("Halloween", {"extra": {"replicationCDTime": 25.0}}, 100.0, 1.0, 1.0, true)
	var halloween_events: Array = []
	halloween.summon_minions_requested.connect(func(kind: String, count: int, origin: Vector3) -> void:
		halloween_events.append({"kind": kind, "count": count})
	)
	if not halloween.call("_update_boss_animation_events", 0.49, 0.0) or not halloween_events.is_empty():
		push_error("Halloween replication fired before the source animation reached 50 percent.")
		quit(1)
		return
	halloween.call("_update_boss_animation_events", 0.01, 0.0)
	if halloween_events.size() != 1 or halloween_events[0].kind != "HalloweenSub" or halloween_events[0].count != 2:
		push_error("Halloween replication did not spawn two minions at the source 50-percent animation event.")
		quit(1)
		return
	halloween.call("_update_boss_animation_events", 0.5, 0.0)
	if halloween.get("_boss_summon_animation_active") or absf(float(halloween.get("_boss_summon_cooldown")) - 25.0) > 0.001:
		push_error("Halloween replication animation or source 25-second cooldown was not preserved.")
		quit(1)
		return
	var halloween_elite := ZombieScript.new()
	halloween_elite.setup("Halloween_E", {"extra": {"replicationCDTime": 30.0}}, 100.0, 1.0, 1.0, true)
	var halloween_elite_events: Array = []
	halloween_elite.summon_minions_requested.connect(func(kind: String, count: int, origin: Vector3) -> void:
		halloween_elite_events.append({"kind": kind, "count": count})
	)
	halloween_elite.call("_update_boss_animation_events", 0.5, 0.0)
	if halloween_elite_events.size() != 1 or halloween_elite_events[0].kind != "HalloweenSub_E" or halloween_elite_events[0].count != 3:
		push_error("Elite Halloween replication did not spawn three minions at 50 percent.")
		quit(1)
		return
	halloween_elite.call("_update_boss_animation_events", 0.5, 0.0)
	if absf(float(halloween_elite.get("_boss_summon_cooldown")) - 30.0) > 0.001:
		push_error("Elite Halloween replication did not use the source 30-second cooldown.")
		quit(1)
		return

	var fatcook := ZombieScript.new()
	fatcook.setup("FatCook", {}, 100.0, 1.0, 1.0, true)
	fatcook.set("_boss_phase_triggered", true)
	fatcook.set("_boss_summon_cooldown", 0.0)
	var fatcook_events: Array = []
	fatcook.summon_minions_requested.connect(func(kind: String, count: int, origin: Vector3) -> void:
		fatcook_events.append({"kind": kind, "count": count})
	)
	fatcook.call("_update_boss_animation_events", 0.7666, 6.0)
	if not fatcook_events.is_empty():
		push_error("FatCook summon fired before the source 0.7667-second animation event.")
		quit(1)
		return
	fatcook.call("_update_boss_animation_events", 0.0001, 6.0)
	if fatcook_events.size() != 1 or fatcook_events[0].kind != "BoomerTimer" or fatcook_events[0].count != 8:
		push_error("FatCook did not spawn eight BoomerTimer minions at the source Skill02 animation event.")
		quit(1)
		return
	fatcook.call("_update_boss_animation_events", 0.2333, 6.0)
	fatcook.set("_boss_summon_cooldown", 0.0)
	fatcook.call("_update_boss_animation_events", 0.1, 8.0)
	if fatcook_events.size() != 1:
		push_error("FatCook summoned minions outside the source 5-to-7-unit range.")
		quit(1)
		return
	var fatcook_elite := ZombieScript.new()
	fatcook_elite.setup("FatCook_E", {}, 100.0, 1.0, 1.0, true)
	fatcook_elite.set("_boss_phase_triggered", true)
	fatcook_elite.set("_boss_summon_cooldown", 0.0)
	var fatcook_elite_events: Array = []
	fatcook_elite.summon_minions_requested.connect(func(kind: String, count: int, origin: Vector3) -> void:
		fatcook_elite_events.append({"kind": kind, "count": count})
	)
	fatcook_elite.call("_update_boss_animation_events", 0.7667, 6.0)
	if fatcook_elite_events.size() != 1 or fatcook_elite_events[0].kind != "BoomerTimer_E" or fatcook_elite_events[0].count != 12:
		push_error("Elite FatCook did not spawn twelve elite Boomer minions at the summon event.")
		quit(1)
		return
	print("Boss animation event checks passed: normal/elite Halloween replication and FatCook summons.")
	quit(0)
