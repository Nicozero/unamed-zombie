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
	boss.setup("Wrestler", {"extra": {
		"windSpeedRatio": 1.3, "windRange": 12.0, "windCDTime": 14.0,
		"windDmgRatio": 0.4, "windDmgRange": 5.0, "windTime": 3.0,
		"bellowCDTime": 16.0, "bellowDmgRatio": 0.3, "bellowDmgRange": 9.0,
		"bellowTime": 2.5, "rushRange": 25.0, "rushRangeMin": 12.0,
		"rushSpeedRatio": 2.0, "rushTime": 6.0, "rushJumpRange": 8.0,
		"rushJumpRangeMin": 6.0, "rushDmgRatio": 2.5
	}}, 100.0, 10.0, 1.0, true)
	root.add_child(boss)
	var target := DummyTarget.new()
	target.add_to_group("player")
	root.add_child(target)
	target.global_position = Vector3(4.0, 0.0, 0.0)
	boss.target = target
	var rush_npc := DummyTarget.new()
	rush_npc.add_to_group("npcs")
	root.add_child(rush_npc)
	rush_npc.global_position = Vector3(1.0, 0.0, 0.0)

	var guardian := DummyTarget.new()
	guardian.add_to_group("guardian_forces")
	root.add_child(guardian)
	guardian.global_position = Vector3(0.0, 0.0, 3.0)
	var enchanted_enemy := ZombieScript.new()
	enchanted_enemy.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 100.0, 10.0, 1.0, false)
	enchanted_enemy.is_charmed = true
	enchanted_enemy.add_to_group("zombies")
	root.add_child(enchanted_enemy)
	enchanted_enemy.global_position = Vector3(0.0, 0.0, 2.0)

	if not boss.call("_update_wrestler_special", 0.01) or boss.get("_wrestler_skill") != "bellow":
		push_error("Wrestler must enter Bellow first, matching Unity's skill priority.")
		quit(1)
		return
	if not is_equal_approx(float(boss.get("_wrestler_bellow_cooldown")), 16.0):
		push_error("Wrestler Bellow must use its configured 16-second cooldown.")
		quit(1)
		return
	var bellow_health_before := target.health
	boss.call("_update_wrestler_special", 0.88)
	if not is_equal_approx(target.health, bellow_health_before):
		push_error("Wrestler Bellow must wait for the 90-percent startup animation threshold.")
		quit(1)
		return
	boss.call("_update_wrestler_special", 0.02)
	if not is_equal_approx(target.health, bellow_health_before - 3.0):
		push_error("Wrestler Bellow must begin its configured damage ticks after startup.")
		quit(1)
		return
	boss.set("_wrestler_skill", "")
	boss.set("_wrestler_bellow_cooldown", 5.0)
	boss.set("_wrestler_rush_cooldown", 20.0)
	if not boss.call("_update_wrestler_special", 0.01) or boss.get("_wrestler_skill") != "wind":
		push_error("Wrestler should enter Wind when in range and Rush is not ready.")
		quit(1)
		return
	var expected_speed := float(boss.move_speed) * 1.3
	boss.call("_update_wrestler_special", 0.1)
	if not is_zero_approx(Vector2(boss.velocity.x, boss.velocity.z).length()):
		push_error("Wrestler Wind must remain stopped during its startup animation.")
		quit(1)
		return
	boss.call("_update_wrestler_special", 0.8)
	if not is_equal_approx(Vector2(boss.velocity.x, boss.velocity.z).length(), expected_speed):
		push_error("Wrestler Wind must apply its movement-speed multiplier after startup.")
		quit(1)
		return
	boss.set("_wrestler_skill", "wind")
	boss.set("_wrestler_skill_elapsed", 0.0)
	boss.set("_wrestler_skill_tick", 0.3)
	boss.call("_update_wrestler_special", 4.89)
	if boss.get("_wrestler_skill") != "wind":
		push_error("Wrestler Wind must remain active through its configured three-second window and one-second exit animation.")
		quit(1)
		return
	boss.call("_update_wrestler_special", 0.02)
	if boss.get("_wrestler_skill") != "":
		push_error("Wrestler Wind must exit after its configured windTime plus the one-second exit animation.")
		quit(1)
		return
	boss.set("_wrestler_skill", "bellow")
	boss.set("_wrestler_skill_elapsed", 0.7)
	boss.set("_wrestler_skill_tick", 0.3)
	var health_before := target.health
	var guardian_bellow_before := guardian.health
	var enchanted_bellow_before := enchanted_enemy.health
	boss.call("_damage_wrestler_skill_targets", 9.0, 3.0)
	if not is_equal_approx(target.health, health_before - 3.0) or not is_equal_approx(guardian.health, guardian_bellow_before - 3.0) or not is_equal_approx(enchanted_enemy.health, enchanted_bellow_before - 3.0):
		push_error("Wrestler Bellow must apply its configured ratio to players, GuardianForce, and enchanted enemies.")
		quit(1)
		return
	boss.set("_wrestler_skill", "wind")
	var guardian_wind_before := guardian.health
	var enchanted_wind_before := enchanted_enemy.health
	var player_wind_before := target.health
	boss.call("_damage_wrestler_skill_targets", 5.0, 4.0)
	if not is_equal_approx(target.health, player_wind_before - 4.0) or not is_equal_approx(guardian.health, guardian_wind_before - 10.0) or not is_equal_approx(enchanted_enemy.health, enchanted_wind_before - 10.0):
		push_error("Wrestler Wind must ratio-scale players but apply unscaled base damage to GuardianForce and enchanted enemies.")
		quit(1)
		return
	# Reset the NPC after the earlier Bellow/Wind area-damage checks; it must only take the Rush hit below.
	rush_npc.health = 100.0
	rush_npc.global_position = Vector3(1.0, 0.0, 0.0)
	boss.set("_wrestler_skill", "")
	boss.set("_wrestler_bellow_cooldown", 5.0)
	boss.set("_wrestler_wind_cooldown", 20.0)
	boss.set("_wrestler_rush_cooldown", 0.0)
	target.global_position = Vector3(16.0, 0.0, 0.0)
	boss.call("_update_wrestler_special", 0.01)
	if int(boss.get("_wrestler_rush_stage")) != 1:
		push_error("Wrestler must enter Rush when its configured range and cooldown conditions are met.")
		quit(1)
		return
	if not is_equal_approx(float(boss.get("_wrestler_rush_cooldown")), 8.0):
		push_error("Wrestler Rush cooldown must begin on state entry, not after the wind-up animation.")
		quit(1)
		return
	boss.call("_update_wrestler_special", 0.89)
	if int(boss.get("_wrestler_rush_stage")) != 1:
		push_error("Wrestler Rush wind-up must remain in its startup stage until 90 percent of the source animation.")
		quit(1)
		return
	boss.call("_update_wrestler_special", 0.02)
	if int(boss.get("_wrestler_rush_stage")) != 2:
		push_error("Wrestler Rush wind-up must transition into its charge phase after 90 percent of the source animation.")
		quit(1)
		return
	if not is_equal_approx(float(boss.get("_wrestler_rush_cooldown")), 7.09):
		push_error("Wrestler Rush cooldown must elapse during its wind-up, matching Unity Dologic.")
		quit(1)
		return
	target.global_position = Vector3(16.0, 0.0, 0.0)
	boss.call("_update_wrestler_special", 0.1)
	if not is_equal_approx(Vector2(boss.velocity.x, boss.velocity.z).length(), boss.move_speed * 2.0):
		push_error("Wrestler Rush charge must use the configured rush speed ratio.")
		quit(1)
		return
	var wrestler_rush_agent := boss.get_node("NavigationAgent") as NavigationAgent3D
	if wrestler_rush_agent.target_position.distance_to(target.global_position) > 0.01:
		push_error("Wrestler Rush charge must route toward its target through the NavigationAgent.")
		quit(1)
		return
	var blocker := StaticBody3D.new()
	var blocker_shape := CollisionShape3D.new()
	var blocker_box := BoxShape3D.new()
	blocker_box.size = Vector3(1.0, 2.0, 2.0)
	blocker_shape.shape = blocker_box
	blocker.add_child(blocker_shape)
	root.add_child(blocker)
	blocker.global_position = Vector3(2.5, 1.0, 0.0)
	target.global_position = Vector3(5.0, 0.0, 0.0)
	await physics_frame
	boss.call("_update_wrestler_special", 0.1)
	if int(boss.get("_wrestler_rush_stage")) != 2:
		push_error("Wrestler must not abort a too-close Rush when a wall blocks the target.")
		quit(1)
		return
	blocker.free()
	target.global_position = Vector3(7.0, 0.0, 0.0)
	var health_before_jump := target.health
	var expected_jump_duration := maxf(0.1, boss.global_position.distance_to(target.global_position) - 1.0) / 10.0
	boss.call("_update_wrestler_special", 0.1)
	if int(boss.get("_wrestler_rush_stage")) != 3:
		push_error("Wrestler must enter its jump preparation phase inside the 6-8 unit jump window.")
		quit(1)
		return
	target.global_position = Vector3(1.5, 0.0, 0.0)
	boss.call("_update_wrestler_special", 0.1)
	if not is_equal_approx(target.health, health_before_jump - 25.0):
		push_error("Wrestler Rush trigger must hit a player entering its source two-unit sphere.")
		quit(1)
		return
	if not is_equal_approx(rush_npc.health, 75.0):
		push_error("Wrestler Rush trigger must also hit NPCs, matching Unity PhysicsLayer.NPC.")
		quit(1)
		return
	boss.call("_damage_wrestler_rush_targets")
	if not is_equal_approx(rush_npc.health, 75.0):
		push_error("Wrestler Rush trigger must not repeat damage while a target remains inside it.")
		quit(1)
		return
	rush_npc.global_position = Vector3(4.0, 0.0, 0.0)
	boss.call("_damage_wrestler_rush_targets")
	rush_npc.global_position = Vector3(1.0, 0.0, 0.0)
	boss.call("_damage_wrestler_rush_targets")
	if not is_equal_approx(rush_npc.health, 50.0):
		push_error("Wrestler Rush trigger must damage an NPC again after it exits and re-enters.")
		quit(1)
		return
	target.global_position = Vector3(7.0, 0.0, 0.0)
	boss.call("_update_wrestler_special", 1.0)
	if int(boss.get("_wrestler_rush_stage")) != 4:
		push_error("Wrestler must finish the one-second Rush_03 clip before launching.")
		quit(1)
		return
	if not is_equal_approx(float(boss.get("_wrestler_rush_jump_duration")), expected_jump_duration):
		push_error("Wrestler jump duration must use the source 10-unit-per-second travel calculation.")
		quit(1)
		return
	var launch_velocity: Vector3 = boss.get("_wrestler_rush_jump_velocity")
	if not is_equal_approx(Vector2(launch_velocity.x, launch_velocity.z).length(), 10.0) or launch_velocity.y <= 0.0:
		push_error("Wrestler jump must launch toward the captured target with an upward ballistic component.")
		quit(1)
		return
	# Keep the player outside Dummy01 while moving the boss to the jump landing check.
	# The captured jump target remains the original position at x=7.
	target.global_position = Vector3(12.0, 0.0, 0.0)
	boss.global_position = Vector3(6.5, 0.0, 0.0)
	boss.call("_update_wrestler_special", 0.1)
	if int(boss.get("_wrestler_rush_stage")) != 6:
		push_error("Wrestler must stop translating inside the one-unit landing threshold while retaining the source jump timer.")
		quit(1)
		return
	if not is_equal_approx(target.health, health_before_jump - 25.0):
		push_error("Wrestler must not hit the player while it remains outside Dummy01 during landing hold.")
		quit(1)
		return
	target.global_position = Vector3(6.5, 0.0, 0.0)
	boss.call("_update_wrestler_special", 0.01)
	if not is_equal_approx(target.health, health_before_jump - 50.0):
		push_error("Wrestler Rush trigger must remain active during the jump landing hold.")
		quit(1)
		return
	target.global_position = Vector3(12.0, 0.0, 0.0)
	boss.call("_update_wrestler_special", expected_jump_duration - 0.11)
	if int(boss.get("_wrestler_rush_stage")) != 6:
		push_error("Rush_05 must overlap the remaining jump timer instead of starting after it.")
		quit(1)
		return
	boss.call("_update_wrestler_special", 0.5)
	if int(boss.get("_wrestler_rush_stage")) != 0:
		push_error("Wrestler must exit when the one-second Rush_05 animation finishes.")
		quit(1)
		return
	# Exercise the direct jump-complete path: Unity also keeps Dummy01 active
	# throughout Rush_05 when the jump timer ends before the almost-finished check.
	boss.set("_wrestler_rush_stage", 5)
	boss.set("_wrestler_rush_elapsed", 0.0)
	target.global_position = Vector3(12.0, 0.0, 0.0)
	boss.call("_damage_wrestler_rush_targets")
	target.global_position = Vector3(6.5, 0.0, 0.0)
	boss.call("_update_wrestler_special", 0.01)
	if not is_equal_approx(target.health, health_before_jump - 75.0):
		push_error("Wrestler Rush trigger must remain active during direct Rush_05 recovery.")
		quit(1)
		return
	boss.call("_update_wrestler_special", 0.99)
	if int(boss.get("_wrestler_rush_stage")) != 0:
		push_error("Wrestler Rush must exit after its one-second landing recovery.")
		quit(1)
		return
	# Unity loads WrestlerController.rush_time from enemy config (rushTime = 6 seconds).
	boss.set("_wrestler_rush_stage", 2)
	boss.set("_wrestler_rush_elapsed", 0.0)
	target.global_position = Vector3(16.0, 0.0, 0.0)
	boss.call("_update_wrestler_special", 5.99)
	if int(boss.get("_wrestler_rush_stage")) != 2:
		push_error("Wrestler Rush charge must remain active until its configured six-second timeout.")
		quit(1)
		return
	boss.call("_update_wrestler_special", 0.02)
	if int(boss.get("_wrestler_rush_stage")) != 0:
		push_error("Wrestler Rush charge must exit after its configured six-second timeout.")
		quit(1)
		return
	var elite_boss = ZombieScript.new()
	elite_boss.setup("Wrestler_E", EnemyCatalog.get_enemy_config("Wrestler_E"), 100.0, 10.0, 1.0, true)
	root.add_child(elite_boss)
	var elite_target := DummyTarget.new()
	root.add_child(elite_target)
	elite_target.global_position = Vector3(4.0, 0.0, 0.0)
	elite_boss.target = elite_target
	if not elite_boss.call("_update_wrestler_special", 0.01) or elite_boss.get("_wrestler_skill") != "bellow":
		push_error("Elite Wrestler must preserve its source Bellow-first skill priority.")
		quit(1)
		return
	if not is_equal_approx(float(elite_boss.get("_wrestler_bellow_cooldown")), 12.0):
		push_error("Elite Wrestler must use its configured 12-second Bellow cooldown.")
		quit(1)
		return
	elite_boss.set("_wrestler_skill", "")
	elite_boss.set("_wrestler_bellow_cooldown", 5.0)
	elite_boss.set("_wrestler_wind_cooldown", 0.0)
	if not elite_boss.call("_update_wrestler_special", 0.01) or elite_boss.get("_wrestler_skill") != "wind":
		push_error("Elite Wrestler must select Wind when Bellow and Rush are unavailable.")
		quit(1)
		return
	elite_boss.call("_update_wrestler_special", 0.9)
	var elite_expected_speed := float(elite_boss.move_speed) * 1.5
	if not is_equal_approx(Vector2(elite_boss.velocity.x, elite_boss.velocity.z).length(), elite_expected_speed):
		push_error("Elite Wrestler Wind must use its configured 1.5 movement-speed multiplier.")
		quit(1)
		return
	elite_boss.queue_free()
	elite_target.queue_free()
	var phase_boss = ZombieScript.new()
	phase_boss.setup("Wrestler", {"extra": {"bellowCDTime": 16.0, "rushCDTime": 8.0}}, 100.0, 10.0, 1.0, true)
	root.add_child(phase_boss)
	phase_boss.target = target
	phase_boss.take_damage(51.0)
	phase_boss.call("_update_wrestler_special", 0.5)
	if bool(phase_boss.get("_wrestler_half_hp_completed")) or not is_equal_approx(float(phase_boss.get("_wrestler_half_hp_elapsed")), 0.5):
		push_error("Wrestler half-health phase must hold its one-second source animation before selecting another skill.")
		quit(1)
		return
	phase_boss.call("_update_wrestler_special", 0.5)
	if not bool(phase_boss.get("_wrestler_half_hp_completed")):
		push_error("Wrestler half-health phase did not complete after its source animation duration.")
		quit(1)
		return
	phase_boss.call("_update_wrestler_special", 0.01)
	if phase_boss.get("_wrestler_skill") != "bellow":
		push_error("Wrestler must resume its normal Bellow-first skill priority after the half-health phase.")
		quit(1)
		return
	phase_boss.queue_free()
	guardian.queue_free()
	enchanted_enemy.queue_free()
	rush_npc.queue_free()
	print("Wrestler skill checks passed: half-health phase, Bellow, Wind, Rush charge, ballistic jump, and recovery.")
	quit(0)
