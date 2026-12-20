extends SceneTree

const GrenadeScript = preload("res://scripts/skill_grenade_projectile.gd")

class DummyEnemy:
	extends CharacterBody3D
	var health := 100.0
	var is_dead := false
	var is_charmed := false
	var enemy_type := "Zombie"
	func take_damage(amount: float, caused_by_player: bool = true) -> void:
		health = maxf(0.0, health - amount)
		is_dead = health <= 0.0

func _initialize() -> void:
	call_deferred("_run")

func _make_enemy(position: Vector3) -> DummyEnemy:
	var enemy := DummyEnemy.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.6
	shape.shape = capsule
	shape.position.y = 0.8
	enemy.add_child(shape)
	enemy.add_to_group("zombies")
	root.add_child(enemy)
	enemy.global_position = position
	return enemy

func _run() -> void:
	var direct_enemy := _make_enemy(Vector3(3.0, 0.9, 0.0))
	var splash_enemy := _make_enemy(Vector3(3.5, 0.9, 1.5))
	await physics_frame
	var grenade = GrenadeScript.new()
	root.add_child(grenade)
	grenade.setup(Vector3(0.0, 1.0, 0.0), Vector3(12.0, 4.0875, 0.0), 30.0, 3.0, null)
	for frame in range(30):
		await physics_frame
		if direct_enemy.health < 100.0:
			break
	if not is_equal_approx(direct_enemy.health, 70.0):
		push_error("Skill grenade did not detonate on enemy collision with source damage.")
		quit(1)
		return
	if not is_equal_approx(splash_enemy.health, 70.0):
		push_error("Skill grenade blast did not apply full damage to a visible enemy inside its radius.")
		quit(1)
		return
	if is_instance_valid(grenade) and not grenade.is_queued_for_deletion():
		push_error("Skill grenade did not despawn after detonation.")
		quit(1)
		return
	print("Skill grenade checks passed: ballistic enemy collision and full-damage splash.")
	quit(0)
