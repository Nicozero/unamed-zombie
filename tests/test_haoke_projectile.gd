extends SceneTree

const ProjectileScript = preload("res://scripts/haoke_projectile.gd")

class DummyTarget:
	extends CharacterBody3D
	var health := 100.0
	func take_damage(amount: float) -> void:
		health = maxf(0.0, health - amount)

func _initialize() -> void:
	call_deferred("_run")

func _make_target(group_name: String, position: Vector3) -> DummyTarget:
	var target := DummyTarget.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.6
	shape.shape = capsule
	shape.position.y = 0.8
	target.add_child(shape)
	target.add_to_group(group_name)
	root.add_child(target)
	target.global_position = position
	return target

func _run() -> void:
	var player_target := _make_target("player", Vector3(4.0, 0.2, 0.0))
	var npc_target := _make_target("npcs", Vector3(3.5, 0.2, 1.5))
	await physics_frame
	var projectile = ProjectileScript.new()
	root.add_child(projectile)
	projectile.setup(Vector3(0.0, 1.0, 0.0), player_target.global_position + Vector3.UP * 0.8, 12.0, 25.0, 2.0, null)
	for frame in range(60):
		await physics_frame
		if player_target.health < 100.0:
			break
	if not is_equal_approx(player_target.health, 75.0):
		push_error("Haoke rock projectile did not damage its direct player collision.")
		quit(1)
		return
	if not is_equal_approx(npc_target.health, 75.0):
		push_error("Haoke rock projectile blast did not damage a nearby NPC.")
		quit(1)
		return
	const ZombieScript = preload("res://scripts/zombie.gd")
	const EnemyCatalog = preload("res://scripts/enemy_catalog.gd")
	EnemyCatalog.load_all()
	var haoke_boss := ZombieScript.new()
	haoke_boss.setup("Haoke_A", EnemyCatalog.get_enemy_config("Haoke_A"), 100.0, 10.0, 1.0, true)
	haoke_boss.set("_haoke_tank_active", true)
	var haoke_health := haoke_boss.health
	haoke_boss.take_damage(25.0)
	if not is_equal_approx(haoke_boss.health, haoke_health):
		push_error("Haoke must ignore incoming damage during its source tank skill state.")
		quit(1)
		return
	var tank_target := DummyTarget.new()
	root.add_child(tank_target)
	tank_target.global_position = Vector3(0.0, 0.0, 8.0)
	var tank_probe := ZombieScript.new()
	tank_probe.setup("Haoke_A", EnemyCatalog.get_enemy_config("Haoke_A"), 100.0, 10.0, 1.0, true)
	tank_probe.attack_range = 1.0
	root.add_child(tank_probe)
	tank_probe.target = tank_target
	tank_probe.set("_haoke_tank_cooldown", 0.0)
	tank_probe.call("_update_haoke_tank", 0.1)
	var tank_agent := tank_probe.get_node("NavigationAgent") as NavigationAgent3D
	if tank_agent.target_position.distance_to(tank_target.global_position) > 0.01:
		push_error("Haoke tank charge must set the NavigationAgent destination to its captured source tank_target.")
		quit(1)
		return
	tank_probe.set("_haoke_tank_elapsed", 1.9)
	tank_probe.call("_update_haoke_tank", 0.2)
	var expected_tank_recoil := -tank_probe.global_transform.basis.z * 5.0 + Vector3.UP * 7.0
	if tank_probe.velocity.distance_to(expected_tank_recoil) > 0.01:
		push_error("Haoke tank completion must apply the source backwards/upward velocity-change impulse.")
		quit(1)
		return
	tank_probe.queue_free()
	tank_target.queue_free()
	var shark_boss := ZombieScript.new()
	shark_boss.setup("Shark", EnemyCatalog.get_enemy_config("Shark"), 100.0, 10.0, 1.0, true)
	shark_boss.set("_shark_dive_active", true)
	var shark_health := shark_boss.health
	shark_boss.take_damage(25.0)
	if not is_equal_approx(shark_boss.health, shark_health):
		push_error("Shark must be unhittable while its dive state hides the body and disables its collider.")
		quit(1)
		return
	haoke_boss.free()
	shark_boss.free()

	for boss_type in ["Haoke_A", "Shark"]:
		var phase_boss := ZombieScript.new()
		phase_boss.setup(boss_type, EnemyCatalog.get_enemy_config(boss_type), 100.0, 10.0, 1.0, true)
		if boss_type == "Haoke_A":
			phase_boss.set("_haoke_summon_cooldown", 3.0)
			phase_boss.set("_haoke_tank_cooldown", 4.0)
		else:
			phase_boss.set("_shark_dive_cooldown", 5.0)
			phase_boss.set("_shark_missile_cooldown", 6.0)
		var initial_first := 3.0 if boss_type == "Haoke_A" else 5.0
		root.add_child(phase_boss)
		phase_boss.set("_freeze_timer", 5.0)
		phase_boss.call("_physics_process", 0.5)
		var live_cooldown := float(phase_boss.get("_haoke_summon_cooldown")) if boss_type == "Haoke_A" else float(phase_boss.get("_shark_dive_cooldown"))
		if not is_equal_approx(live_cooldown, initial_first - 0.5):
			push_error("%s cooldown must tick during the integrated frozen/no-target physics path." % boss_type)
			quit(1)
			return
		phase_boss.set("_freeze_timer", 0.0)
		phase_boss.take_damage(phase_boss.max_health * 0.51)
		phase_boss.call("_tick_boss_cooldowns", 0.5)
		var first_cooldown := float(phase_boss.get("_haoke_summon_cooldown")) if boss_type == "Haoke_A" else float(phase_boss.get("_shark_dive_cooldown"))
		var second_cooldown := float(phase_boss.get("_haoke_tank_cooldown")) if boss_type == "Haoke_A" else float(phase_boss.get("_shark_missile_cooldown"))
		var expected_first := 2.0 if boss_type == "Haoke_A" else 4.0
		var expected_second := 3.0 if boss_type == "Haoke_A" else 5.0
		if not is_equal_approx(first_cooldown, expected_first) or not is_equal_approx(second_cooldown, expected_second):
			push_error("%s skill cooldowns must tick during its source half-health animation." % boss_type)
			quit(1)
			return
		if not bool(phase_boss.get("_boss_phase_triggered")):
			push_error("%s must enter its source half-health phase after crossing 50 percent HP." % boss_type)
			quit(1)
			return
		if not bool(phase_boss.call("_update_simple_boss_half_hp", 0.5)) or bool(phase_boss.get("_simple_half_hp_completed")):
			push_error("%s half-health animation must remain active for its first 0.5 seconds." % boss_type)
			quit(1)
			return
		if not bool(phase_boss.call("_update_simple_boss_half_hp", 0.5)) or not bool(phase_boss.get("_simple_half_hp_completed")):
			push_error("%s half-health animation must complete at the source one-second clip duration." % boss_type)
			quit(1)
			return
		if bool(phase_boss.call("_update_simple_boss_half_hp", 0.01)):
			push_error("%s must resume normal skill selection after its half-health animation." % boss_type)
			quit(1)
			return
		phase_boss.free()
	print("Haoke projectile checks passed: ballistic collision and player/NPC blast damage.")
	quit(0)
