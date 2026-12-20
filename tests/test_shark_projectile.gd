extends SceneTree

const ProjectileScript = preload("res://scripts/shark_projectile.gd")

class DummyTarget:
	extends CharacterBody3D
	var health := 100.0
	func take_damage(amount: float) -> void:
		health = maxf(0.0, health - amount)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	const ZombieScript = preload("res://scripts/zombie.gd")
	const EnemyCatalog = preload("res://scripts/enemy_catalog.gd")
	EnemyCatalog.load_all()
	var shark := ZombieScript.new()
	shark.setup("Shark", {
		"move_speed": 4.5,
		"extra": {"rushSpeedRatio": 2.5, "diveSpeedRatio": 3.0, "diveTime": 3.0}
	}, 100.0, 10.0, 1.0, true)
	var dive_target := Node3D.new()
	root.add_child(dive_target)
	root.add_child(shark)
	dive_target.global_position = Vector3(10.0, 0.0, 0.0)
	shark.target = dive_target
	shark.set("_shark_dive_active", true)
	shark.call("_update_shark_special", 0.1)
	if not is_equal_approx(shark.velocity.x, 11.25):
		push_error("Shark dive movement must use source rushSpeedRatio (2.5), not the unused diveSpeedRatio.")
		quit(1)
		return
	shark.queue_free()
	dive_target.queue_free()
	var player_target := DummyTarget.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.6
	shape.shape = capsule
	shape.position.y = 0.8
	player_target.add_child(shape)
	player_target.add_to_group("player")
	root.add_child(player_target)
	player_target.global_position = Vector3(0.0, 0.2, 5.0)
	await physics_frame
	var projectile = ProjectileScript.new()
	root.add_child(projectile)
	projectile.setup(Vector3.ZERO, player_target, 20.0, 10.0, 25.0, null)
	if not is_equal_approx(projectile.life_remaining, 5.0):
		push_error("Shark missile must retain the source five-second maxLifetime even though the controller assigns life=10.")
		quit(1)
		return
	for frame in range(30):
		await physics_frame
		if player_target.health < 100.0:
			break
	if not is_equal_approx(player_target.health, 75.0):
		push_error("Shark homing missile did not hit and damage its player target.")
		quit(1)
		return
	var shark_area := ZombieScript.new()
	shark_area.setup("Shark", {
		"move_speed": 4.5,
		"extra": {"rushSpeedRatio": 2.5, "diveSpeedRatio": 3.0, "diveTime": 3.0, "rushDmgRatio": 1.5, "diveDmgRatio": 1.5, "diveDmgRange": 3.0}
	}, 100.0, 10.0, 1.0, true)
	root.add_child(shark_area)
	shark_area.global_position = Vector3.ZERO
	var nearby_player := DummyTarget.new()
	nearby_player.add_to_group("player")
	root.add_child(nearby_player)
	nearby_player.global_position = Vector3(1.0, 0.0, 0.0)
	var nearby_npc := DummyTarget.new()
	nearby_npc.add_to_group("npcs")
	root.add_child(nearby_npc)
	nearby_npc.global_position = Vector3(0.0, 0.0, 2.0)
	var charmed_enemy := ZombieScript.new()
	charmed_enemy.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 1.0, false)
	charmed_enemy.is_charmed = true
	charmed_enemy.add_to_group("zombies")
	root.add_child(charmed_enemy)
	charmed_enemy.global_position = Vector3(0.0, 0.0, -1.5)
	var player_health := nearby_player.health
	var npc_health := nearby_npc.health
	var charmed_health := charmed_enemy.health
	const DecoyScript = preload("res://scripts/skill_decoy.gd")
	var guardian := DecoyScript.new()
	guardian.setup(100.0, 10.0, 5.0, 30.0, 5.0)
	root.add_child(guardian)
	guardian.global_position = Vector3(-2.0, 0.0, 0.0)
	var guardian_health := guardian.health
	shark_area.call("_damage_shark_targets", 3.0, 15.0)
	if nearby_player.health != player_health - 15.0 or nearby_npc.health != npc_health - 15.0 or charmed_enemy.health != charmed_health - 15.0 or guardian.health != guardian_health - 15.0:
		push_error("Shark rush/dive area impact must hit nearby players, hostages, and charmed enemies like the source controller.")
		quit(1)
		return
	shark_area.set("_shark_rush_rest_timer", 2.0)
	shark_area.velocity = Vector3(5.0, 0.0, 5.0)
	if not bool(shark_area.call("_update_shark_special", 0.1)) or not is_equal_approx(float(shark_area.get("_shark_rush_rest_timer")), 1.9) or shark_area.velocity.x != 0.0 or shark_area.velocity.z != 0.0:
		push_error("Shark rush must preserve its source two-second stationary recovery phase.")
		quit(1)
		return
	shark_area.set("_shark_rush_rest_timer", 0.0)
	shark_area.target = nearby_player
	shark_area.attack_range = 3.0
	shark_area.set("_shark_dive_active", false)
	shark_area.set("_shark_missile_active", false)
	shark_area.call("_start_boss_rush", nearby_player.global_position - shark_area.global_position, 2.5, 2.0, 8.0, 1.0, 3.0)
	if shark_area.get("_boss_rush_target_position") != nearby_player.global_position:
		push_error("Shark rush must lock its source rush_target position at skill entry.")
		quit(1)
		return
	shark_area.call("_physics_process", 0.01)
	if shark_area.velocity.x <= 0.0:
		push_error("Shark rush must advance toward its captured target instead of continuing along a stale direction.")
		quit(1)
		return
	shark_area.set("_boss_rushing", false)
	shark_area.velocity = Vector3.ZERO
	shark_area.set("_shark_dive_cooldown", 0.0)
	shark_area.set("_shark_missile_cooldown", 0.0)
	shark_area.call("_update_shark_special", 0.01)
	if not bool(shark_area.get("_shark_dive_active")):
		push_error("Shark must preserve source dive priority even when its target is already inside normal attack range.")
		quit(1)
		return
	guardian.queue_free()
	nearby_player.queue_free()
	nearby_npc.queue_free()
	charmed_enemy.queue_free()
	shark_area.queue_free()
	print("Shark projectile checks passed: homing collision and direct damage.")
	quit(0)
