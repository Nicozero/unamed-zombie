extends SceneTree

const PlayerScript = preload("res://scripts/player.gd")
const AvatarCatalogScript = preload("res://scripts/avatar_catalog.gd")
const BaseballProjectileScript = preload("res://scripts/baseball_projectile.gd")

class DummyEnemy:
	extends CharacterBody3D
	var health := 10.0
	var is_dead := false
	var is_charmed := false
	var enemy_type := "Zombie"
	func take_damage(amount: float, caused_by_player: bool = true) -> void:
		health = maxf(0.0, health - amount)
		is_dead = health <= 0.0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	AvatarCatalogScript.load_all()
	var player = PlayerScript.new()
	player.configure_skill(AvatarCatalogScript.get_skill("BaseballRobot"), 1)
	var expected_damage := 60.0 / 12.0 * 0.2
	var actual_damage: float = player.call("_get_pitcher_projectile_damage", AvatarCatalogScript.get_skill("BaseballRobot").get("stats", {}))
	if not is_equal_approx(actual_damage, expected_damage):
		push_error("Baseball projectile damage must be source skill damage / lifetime * frequency.")
		player.free()
		quit(1)
		return
	player.free()

	var enemy = DummyEnemy.new()
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 1.6
	collision.shape = capsule
	collision.position.y = 0.8
	enemy.add_child(collision)
	enemy.add_to_group("zombies")
	root.add_child(enemy)
	enemy.global_position = Vector3.ZERO

	var projectile = BaseballProjectileScript.new()
	root.add_child(projectile)
	projectile.setup(Vector3(-3.0, 0.8, 0.0), Vector3.RIGHT, 35.0, 5.0, expected_damage, null)
	for frame in range(30):
		await physics_frame
		if enemy.health < 10.0:
			break
	if not is_equal_approx(enemy.health, 10.0 - expected_damage):
		push_error("Baseball projectile did not apply its source per-shot damage on enemy collision.")
		quit(1)
		return
	if is_instance_valid(projectile) and not projectile.is_queued_for_deletion():
		push_error("Baseball projectile did not despawn after collision.")
		quit(1)
		return
	print("Baseball projectile checks passed: source per-shot damage and enemy ray collision.")
	quit(0)
