extends SceneTree

const PlayerScript = preload("res://scripts/player.gd")
const MiantuanProjectileScript = preload("res://scripts/miantuan_projectile.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(12.0, 0.2, 12.0)
	floor_shape.shape = floor_box
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	floor_body.position.y = -0.1

	var player := PlayerScript.new()
	root.add_child(player)
	player.global_position = Vector3.ZERO

	var projectile := MiantuanProjectileScript.new()
	root.add_child(projectile)
	projectile.setup(Vector3(-3.0, 1.0, 0.0), Vector3.RIGHT, 10.0, 4.0, 180.0, null)
	for frame in range(60):
		await physics_frame
		if player.movement_lock_remaining > 0.0:
			break
	if player.movement_lock_remaining < 179.0:
		push_error("Miantuan projectile did not hit the player and apply its source movement lock.")
		quit(1)
		return
	if is_instance_valid(projectile) and not projectile.is_queued_for_deletion():
		push_error("Miantuan projectile did not despawn after hitting the player.")
		quit(1)
		return
	print("Miantuan projectile checks passed: ray collision hits the player and applies the 180-second movement lock.")
	quit(0)
