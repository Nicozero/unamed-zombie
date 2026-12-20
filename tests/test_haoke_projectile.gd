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
	print("Haoke projectile checks passed: ballistic collision and player/NPC blast damage.")
	quit(0)
