extends SceneTree

const ZombieScript = preload("res://scripts/zombie.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var halloween := ZombieScript.new()
	halloween.setup("Halloween", {}, 100.0, 1.0, 1.0, true)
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
	if halloween.get("_boss_summon_animation_active"):
		push_error("Halloween replication animation did not finish at the source one-second clip length.")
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
	print("Boss animation event checks passed: Halloween 50% replication and FatCook 0.7667-second summon.")
	quit(0)
