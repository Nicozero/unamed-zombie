extends SceneTree

const RescueFollowerScript = preload("res://scripts/rescue_follower.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var follower := RescueFollowerScript.new()
	follower.setup(200.0, 1.8)
	follower.global_position = Vector3(-2.0, 0.0, 0.0)
	root.add_child(follower)
	var target := Node3D.new()
	target.global_position = Vector3(2.0, 0.0, 0.0)
	root.add_child(target)
	var wall := StaticBody3D.new()
	wall.position = Vector3(0.0, 1.0, 0.0)
	var wall_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 2.0, 3.0)
	wall_shape.shape = box
	wall.add_child(wall_shape)
	root.add_child(wall)
	follower.follow_target(target)
	for frame in range(180):
		await physics_frame
	if follower.global_position.x < -0.6 or follower.global_position.distance_to(target.global_position) >= 4.0:
		push_error("Rescue follower did not steer around a blocking wall toward its target.")
		quit(1)
		return
	if follower.global_position.distance_to(wall.position) < 0.84:
		push_error("Rescue follower penetrated the wall during obstacle avoidance.")
		quit(1)
		return
	print("NPC navigation checks passed: collision-aware follower steering reaches around a blocking obstacle.")
	quit(0)
