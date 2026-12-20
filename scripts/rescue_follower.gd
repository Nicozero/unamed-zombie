extends CharacterBody3D
class_name RescueFollower

signal died

var health := 200.0
var max_health := 200.0
var move_speed := 1.8
var is_dead := false
var _last_steering_direction := Vector3.ZERO
var _follow_target: Node3D
const STOP_DISTANCE_SQUARED := 2.0
const OBSTACLE_PROBE_DISTANCE := 0.9
const STEERING_ANGLES := [0.0, 0.523599, -0.523599, 1.047198, -1.047198, 1.570796, -1.570796, 2.094395, -2.094395, 3.141593]

func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	floor_stop_on_slope = true
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.65
	collision.shape = capsule
	collision.position.y = 0.85
	add_child(collision)

func setup(starting_health: float, speed: float) -> void:
	max_health = maxf(1.0, starting_health)
	health = max_health
	move_speed = maxf(0.0, speed)

func follow_target(target_node: Node3D, _delta: float = 0.0) -> void:
	_follow_target = target_node

func _physics_process(delta: float) -> void:
	if is_dead or not is_instance_valid(_follow_target) or delta <= 0.0:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return
	var offset := _follow_target.global_position - global_position
	var horizontal_offset := Vector3(offset.x, 0.0, offset.z)
	if horizontal_offset.length_squared() < STOP_DISTANCE_SQUARED:
		velocity.x = 0.0
		velocity.z = 0.0
		_last_steering_direction = Vector3.ZERO
		move_and_slide()
		return
	var desired_direction := horizontal_offset.normalized()
	var chosen_direction := _choose_walk_direction(desired_direction)
	velocity.x = chosen_direction.x * move_speed
	velocity.z = chosen_direction.z * move_speed
	move_and_slide()
	if chosen_direction.dot(desired_direction) > 0.0:
		_last_steering_direction = chosen_direction

func _choose_walk_direction(desired_direction: Vector3) -> Vector3:
	if not is_inside_tree():
		return desired_direction
	var best_direction := Vector3.ZERO
	var best_score := -INF
	for angle in STEERING_ANGLES:
		var candidate := desired_direction.rotated(Vector3.UP, angle).normalized()
		if test_move(global_transform, candidate * OBSTACLE_PROBE_DISTANCE):
			continue
		var progress_score := candidate.dot(desired_direction)
		var continuity_score := candidate.dot(_last_steering_direction) if _last_steering_direction.length_squared() > 0.01 else 0.0
		var score := progress_score + continuity_score * 0.2
		if score > best_score:
			best_score = score
			best_direction = candidate
	return best_direction

func take_damage(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	health = maxf(0.0, health - amount)
	if health <= 0.0:
		is_dead = true
		velocity = Vector3.ZERO
		died.emit()
