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
	var crow = ZombieScript.new()
	crow.setup("Crow", EnemyCatalog.get_enemy_config("Crow"), 100.0, 10.0, 1.0, false)
	root.add_child(crow)
	var target := DummyTarget.new()
	target.add_to_group("player")
	root.add_child(target)
	target.global_position = Vector3(10.0, 0.0, 0.0)
	crow.target = target

	crow.call("_start_crow_rush")
	var expected_duration := sqrt(101.0) / 20.0
	if not bool(crow.get("_crow_rush_active")) or not is_equal_approx(float(crow.get("_crow_rush_duration")), expected_duration):
		push_error("Crow rush must use its source 20-unit-per-second speed and target distance.")
		quit(1)
		return
	target.global_position = Vector3(1.0, 0.0, 0.0)
	crow.call("_update_crow_rush", 0.01)
	if not is_equal_approx(target.health, 78.0):
		push_error("Crow mouth collision must damage a player entering its rush hit radius.")
		quit(1)
		return
	crow.call("_update_crow_rush", 1.0)
	if bool(crow.get("_crow_rush_active")) or not is_equal_approx(float(crow.get("_crow_rush_cooldown")), 2.0):
		push_error("Crow rush must end at its calculated duration and apply the two-second re-enable delay.")
		quit(1)
		return
	if not is_equal_approx(target.health, 78.0):
		push_error("Crow rush must not repeatedly hit the same target during one rush.")
		quit(1)
		return
	print("Crow checks passed: rush speed, duration, mouth hit, and cooldown.")
	quit(0)
