extends SceneTree

const RescueFollowerScript = preload("res://scripts/rescue_follower.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var follower := RescueFollowerScript.new()
	follower.setup(200.0, 1.8)
	root.add_child(follower)
	follower.global_position = Vector3(-2.0, 0.0, 0.0)
	var target := Node3D.new()
	root.add_child(target)
	target.global_position = Vector3(2.0, 0.0, 0.0)
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 2.0, 3.0)
	wall_shape.shape = box
	wall.add_child(wall_shape)
	root.add_child(wall)
	wall.global_position = Vector3(0.0, 1.0, 0.0)
	follower.follow_target(target)
	for frame in range(180):
		await physics_frame
	if follower.global_position.x < -0.6 or follower.global_position.distance_to(target.global_position) >= 4.0:
		push_error("Rescue follower did not steer around a blocking wall toward its target. Position=%s distance=%s" % [follower.global_position, follower.global_position.distance_to(target.global_position)])
		quit(1)
		return
	if follower.global_position.distance_to(wall.global_position) < 0.84:
		push_error("Rescue follower penetrated the wall during obstacle avoidance.")
		quit(1)
		return
	print("NPC navigation checks passed: collision-aware follower steering reaches around a blocking obstacle.")
	quit(0)
