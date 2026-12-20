extends CharacterBody3D
class_name RescueFollower

signal died

var health := 200.0
var max_health := 200.0
var move_speed := 1.8
var is_dead := false
var _injured_timer := 0.0
var _fear_timer := 0.0
var fear_on_hit := true
var _last_steering_direction := Vector3.ZERO
var _follow_target: Node3D
var _navigation_agent: NavigationAgent3D
var _navigation_refresh_timer := 0.0
const STOP_DISTANCE_SQUARED := 2.0
const SIDE_STEP_PROBE_DISTANCE := 1.0

func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	floor_stop_on_slope = true
	floor_snap_length = 0.5
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.65
	collision.shape = capsule
	collision.position.y = 0.85
	add_child(collision)
	_navigation_agent = NavigationAgent3D.new()
	_navigation_agent.name = "NavigationAgent"
	_navigation_agent.radius = 0.34
	_navigation_agent.height = 1.65
	_navigation_agent.path_desired_distance = 0.3
	_navigation_agent.target_desired_distance = sqrt(STOP_DISTANCE_SQUARED)
	_navigation_agent.avoidance_enabled = false
	add_child(_navigation_agent)

func setup(starting_health: float, speed: float) -> void:
	max_health = maxf(1.0, starting_health)
	health = max_health
	move_speed = maxf(0.0, speed)

func follow_target(target_node: Node3D, _delta: float = 0.0) -> void:
	if _follow_target != target_node:
		_follow_target = target_node
		_navigation_refresh_timer = 0.0

func _physics_process(delta: float) -> void:
	if is_dead or delta <= 0.0:
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y = 0.0
		move_and_slide()
		return
	if _injured_timer > 0.0 or _fear_timer > 0.0:
		_update_hit_reaction(delta)
		return
	if not is_instance_valid(_follow_target):
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y = 0.0
		move_and_slide()
		return
	var offset := _follow_target.global_position - global_position
	if offset.length_squared() < STOP_DISTANCE_SQUARED:
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y = -0.1 if is_on_floor() else velocity.y
		_last_steering_direction = Vector3.ZERO
		move_and_slide()
		return
	var desired_direction := Vector3(offset.x, 0.0, offset.z).normalized()
	var navigation_direction := _get_navigation_direction(delta)
	var has_navigation_path := navigation_direction.length_squared() > 0.01
	var chosen_direction := navigation_direction if has_navigation_path else _choose_walk_direction(desired_direction)
	velocity.x = chosen_direction.x * move_speed
	velocity.z = chosen_direction.z * move_speed
	if has_navigation_path:
		if is_on_floor():
			velocity.y = -0.1
		else:
			velocity.y -= 9.8 * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	if chosen_direction.length_squared() > 0.01:
		_last_steering_direction = chosen_direction

func _get_navigation_direction(delta: float) -> Vector3:
	if not is_instance_valid(_navigation_agent) or not is_instance_valid(_follow_target):
		return Vector3.ZERO
	_navigation_refresh_timer -= delta
	if _navigation_refresh_timer <= 0.0:
		_navigation_agent.target_position = _follow_target.global_position
		_navigation_refresh_timer = 0.25
	var next_path_position := _navigation_agent.get_next_path_position()
	var path := _navigation_agent.get_current_navigation_path()
	if path.size() < 2:
		return Vector3.ZERO
	var direction := next_path_position - global_position
	direction.y = 0.0
	if direction.length_squared() < 0.02:
		return Vector3.ZERO
	return direction.normalized()

func _choose_walk_direction(desired_direction: Vector3) -> Vector3:
	if desired_direction.length_squared() < 0.01 or not is_inside_tree():
		return Vector3.ZERO
	var space := get_world_3d().direct_space_state
	var ray_from := global_position + Vector3.UP * 0.85
	var ray_to := _follow_target.global_position + Vector3.UP * 0.85
	var query := PhysicsRayQueryParameters3D.create(ray_from, ray_to, collision_mask)
	query.exclude = [get_rid()]
	var obstruction := space.intersect_ray(query)
	if obstruction.is_empty():
		return desired_direction
	var normal: Vector3 = obstruction.get("normal", Vector3.ZERO)
	normal.y = 0.0
	if normal.length_squared() < 0.01:
		return desired_direction
	var tangent := Vector3.UP.cross(normal).normalized()
	if _last_steering_direction.dot(tangent) < 0.0:
		tangent = -tangent
	var alternate := -tangent
	var tangent_blocked := test_move(global_transform, tangent * SIDE_STEP_PROBE_DISTANCE)
	var alternate_blocked := test_move(global_transform, alternate * SIDE_STEP_PROBE_DISTANCE)
	if tangent_blocked and alternate_blocked:
		return Vector3.ZERO
	if tangent_blocked:
		return alternate
	return tangent

func _start_hit_reaction(use_fear: bool) -> void:
	if use_fear:
		_fear_timer = 5.0
		_injured_timer = 0.0
	else:
		_injured_timer = 0.95
		_fear_timer = 0.0

func _update_hit_reaction(delta: float) -> void:
	if _fear_timer > 0.0:
		_fear_timer = maxf(0.0, _fear_timer - delta)
	else:
		_injured_timer = maxf(0.0, _injured_timer - delta)
	velocity = Vector3.ZERO
	move_and_slide()

func take_damage(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	health = maxf(0.0, health - amount)
	if health <= 0.0:
		is_dead = true
		_injured_timer = 0.0
		_fear_timer = 0.0
		velocity = Vector3.ZERO
		died.emit()
	elif _injured_timer <= 0.0 and _fear_timer <= 0.0 and _should_react_to_damage():
		# Unity FollowerController randomly chooses its five-second Fear state or 95% hit reaction.
		_start_hit_reaction(fear_on_hit and randi_range(0, 99) % 2 == 0)

func _should_react_to_damage() -> bool:
	return true
