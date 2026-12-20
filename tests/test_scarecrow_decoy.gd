extends SceneTree

const DecoyScript = preload("res://scripts/skill_decoy.gd")

class DummyEnemy:
	extends CharacterBody3D
	var health := 100.0
	var is_dead := false
	var is_charmed := false
	var permanent_taunt_active := false
	var permanent_taunt_target: Node3D
	var target: Node3D
	var enemy_type := "Zombie"
	func apply_permanent_taunt(decoy: Node3D) -> void:
		permanent_taunt_active = true
		permanent_taunt_target = decoy
		target = decoy
	func take_damage(amount: float, caused_by_player: bool = true) -> void:
		health = maxf(0.0, health - amount)
		is_dead = health <= 0.0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var enemy = DummyEnemy.new()
	var enemy_shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.6
	enemy_shape.shape = capsule
	enemy_shape.position.y = 0.8
	enemy.add_child(enemy_shape)
	enemy.add_to_group("zombies")
	root.add_child(enemy)
	enemy.global_position = Vector3(2.0, 0.0, 0.0)

	var decoy = DecoyScript.new()
	root.add_child(decoy)
	decoy.global_position = Vector3.ZERO
	decoy.setup(100.0, 10.0, 5.0, 30.0, 5.0)
	await physics_frame
	decoy.activate()
	await physics_frame
	if not enemy.permanent_taunt_active or enemy.target != decoy:
		push_error("Scarecrow birth must establish a persistent taunt target.")
		quit(1)
		return
	decoy.take_damage(100.0)
	if not is_equal_approx(enemy.health, 70.0):
		push_error("Scarecrow destruction must apply its configured 5-unit death burst.")
		quit(1)
		return
	if not decoy.is_queued_for_deletion():
		push_error("Destroyed Scarecrow guardian did not begin removal.")
		quit(1)
		return
	print("Scarecrow checks passed: persistent taunt and configured death-burst damage.")
	quit(0)
