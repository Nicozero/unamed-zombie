extends RescueFollower
class_name ResourceWorker

signal resource_delivered(total_delivered: int)

const ARRIVAL_DISTANCE_SQUARED := 2.0
var resource_target: Node3D
var home_target: Node3D
var mission_controller: Node
var carrying_resource := false
var delivered_count := 0
var target_resource_count := 2
var worker_state := "idle"
var _base_move_speed := 3.2

func _ready() -> void:
	super._ready()
	fear_on_hit = false
	add_to_group("npcs")

func configure_routes(resource_node: Node3D, home_node: Node3D, mission: Node, starting_health: float, speed: float, target_count: int = 2) -> void:
	resource_target = resource_node
	home_target = home_node
	mission_controller = mission
	target_resource_count = maxi(1, target_count)
	_base_move_speed = maxf(0.0, speed)
	setup(starting_health, _base_move_speed)
	carrying_resource = false
	delivered_count = 0
	worker_state = "to_resource"
	_follow_target = resource_target

func _physics_process(delta: float) -> void:
	if _injured_timer > 0.0:
		_update_hit_reaction(delta)
		return
	if is_dead or worker_state == "finished" or worker_state == "idle":
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return
	if carrying_resource:
		if not is_instance_valid(home_target):
			velocity.x = 0.0
			velocity.z = 0.0
			move_and_slide()
			return
		_follow_target = home_target
		move_speed = _base_move_speed * 0.5
	else:
		if not is_instance_valid(resource_target):
			velocity.x = 0.0
			velocity.z = 0.0
			move_and_slide()
			return
		_follow_target = resource_target
		move_speed = _base_move_speed
	super._physics_process(delta)
	if not is_instance_valid(_follow_target):
		return
	var distance := global_position.distance_squared_to(_follow_target.global_position)
	if distance < ARRIVAL_DISTANCE_SQUARED:
		if carrying_resource:
			_deliver_resource()
		else:
			carrying_resource = true
			worker_state = "carrying"
			move_speed = _base_move_speed * 0.5

func _deliver_resource() -> void:
	carrying_resource = false
	delivered_count += 1
	resource_delivered.emit(delivered_count)
	var mission_complete := false
	if is_instance_valid(mission_controller) and mission_controller.has_method("add_resources"):
		mission_complete = bool(mission_controller.call("add_resources", 1))
	if mission_complete or delivered_count >= target_resource_count:
		worker_state = "finished"
		_follow_target = null
		velocity = Vector3.ZERO
	else:
		worker_state = "to_resource"
		_follow_target = resource_target
		move_speed = _base_move_speed
