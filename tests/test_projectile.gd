extends SceneTree

const ProjectileScript = preload("res://scripts/explosive_projectile.gd")

class DamageDummy:
	extends Node3D
	var health := 100.0
	func take_damage(amount: float) -> void:
		health -= amount

func _initialize() -> void:
	call_deferred("_run_check")

func _run_check() -> void:
	var target := DamageDummy.new()
	target.add_to_group("zombies")
	root.add_child(target)
	var projectile = ProjectileScript.new()
	projectile.configure(Vector3.FORWARD, 100.0, 5.0, 20.0, RID(), Color(1.0, 0.4, 0.1))
	root.add_child(projectile)
	projectile.explode_at(Vector3.ZERO)
	if target.health >= 100.0:
		push_error("Explosive projectile did not damage a nearby target.")
		quit(1)
		return
	print("Explosive projectile radial damage check passed.")
	target.queue_free()
	quit(0)
