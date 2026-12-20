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
	for frame in range(30):
		await physics_frame
		if player_target.health < 100.0:
			break
	if not is_equal_approx(player_target.health, 75.0):
		push_error("Shark homing missile did not hit and damage its player target.")
		quit(1)
		return
	print("Shark projectile checks passed: homing collision and direct damage.")
	quit(0)
