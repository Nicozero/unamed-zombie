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
	follower.fear_on_hit = false
	follower.take_damage(10.0)
	if not is_equal_approx(follower._injured_timer, 0.95):
		push_error("NPC hit reaction must use 95% of Unity's one-second Damage01 clip.")
		quit(1)
		return
	var injured_position := follower.global_position
	follower._physics_process(0.5)
	if follower.global_position.distance_to(injured_position) > 0.001:
		push_error("NPC movement must pause during the source injured-state interval.")
		quit(1)
		return
	follower._physics_process(0.46)
	if follower._injured_timer > 0.001:
		push_error("NPC injured-state timer must expire at 95% of the source clip.")
		quit(1)
		return
	follower._physics_process(0.1)
	if follower.global_position.distance_to(injured_position) <= 0.001:
		push_error("NPC navigation must resume after the injured state exits.")
		quit(1)
		return
	follower._start_hit_reaction(true)
	if not is_equal_approx(follower._fear_timer, 5.0) or follower._injured_timer > 0.0:
		push_error("Follower fear reaction must use the source five-second Fear state.")
		quit(1)
		return
	var fear_position := follower.global_position
	follower._physics_process(4.99)
	if follower.global_position.distance_to(fear_position) > 0.001:
		push_error("Follower must remain stopped throughout the source Fear state.")
		quit(1)
		return
	follower._physics_process(0.02)
	if follower._fear_timer > 0.001:
		push_error("Follower Fear state must expire after five seconds.")
		quit(1)
		return
	for frame in range(300):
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
