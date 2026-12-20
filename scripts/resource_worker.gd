extends RescueFollower
class_name ResourceWorker

signal resource_delivered(total_delivered: int)

const ARRIVAL_DISTANCE_SQUARED := 2.0
const SWAT_VISUAL_SCENE: PackedScene = preload(
    "res://assets/unity_import/meshes/skinned/NPCSwat_H01_Combined.tscn"
)

var resource_target: Node3D
var home_target: Node3D
var mission_controller: Node
var carrying_resource := false
var delivered_count := 0
var target_resource_count := 2
var worker_state := "idle"
var _interaction_timer := 0.0
var _base_move_speed := 3.2
var _visual: Node3D
var _visual_animation: StringName = &""


func _ready() -> void:
    super._ready()
    fear_on_hit = false
    add_to_group("npcs")
    _visual = SWAT_VISUAL_SCENE.instantiate() as Node3D
    if _visual == null:
        push_error("ResourceWorker could not instantiate the source NPCSwat visual.")
        return
    _visual.name = "NPCSwatVisual"
    add_child(_visual)
    _update_visual_animation()


func configure_routes(
    resource_node: Node3D,
    home_node: Node3D,
    mission: Node,
    starting_health: float,
    speed: float,
    target_count: int = 2,
) -> void:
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
    _update_visual_animation()


func _physics_process(delta: float) -> void:
    _update_visual_animation()
    if is_dead or worker_state == "finished" or worker_state == "idle":
        _interaction_timer = 0.0
        velocity.x = 0.0
        velocity.z = 0.0
        move_and_slide()
        return
    if _interaction_timer > 0.0:
        _interaction_timer = maxf(0.0, _interaction_timer - delta)
        velocity.x = 0.0
        velocity.z = 0.0
        velocity.y = -0.1 if is_on_floor() else velocity.y
        move_and_slide()
        if _interaction_timer <= 0.0:
            _finish_resource_action()
        return
    if _injured_timer > 0.0:
        _update_hit_reaction(delta)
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
    if is_dead or not is_instance_valid(_follow_target):
        return
    if global_position.distance_squared_to(_follow_target.global_position) < ARRIVAL_DISTANCE_SQUARED:
        worker_state = "putting_down" if carrying_resource else "taking_up"
        velocity = Vector3.ZERO
        _update_visual_animation()
        if worker_state == "taking_up" and _visual != null and _visual.has_method("attach_resource_box"):
            if not bool(_visual.call("attach_resource_box")):
                push_error("ResourceWorker failed to attach the source resource cube to Bip01 Prop1.")
        var action_clip: StringName = &"PutDown01" if carrying_resource else &"TakeUp01"
        _interaction_timer = _visual_animation_length(action_clip) * 0.95


func _finish_resource_action() -> void:
    if is_dead:
        return
    if worker_state == "taking_up":
        carrying_resource = true
        worker_state = "carrying"
        _follow_target = home_target
        move_speed = _base_move_speed * 0.5
        _update_visual_animation()
    elif worker_state == "putting_down":
        _deliver_resource()


func _deliver_resource() -> void:
    if _visual != null and _visual.has_method("remove_resource_box"):
        _visual.call("remove_resource_box")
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
    _update_visual_animation()


func take_damage(amount: float) -> void:
    super.take_damage(amount)
    _update_visual_animation()


func _update_visual_animation() -> void:
    if _visual == null or not _visual.has_method("play_animation"):
        return

    var desired: StringName = &"Idle01"
    if is_dead:
        desired = &"Death01"
    elif _injured_timer > 0.0:
        desired = &"Take_Damage01" if carrying_resource else &"Damage01"
    elif worker_state == "taking_up":
        desired = &"TakeUp01"
    elif worker_state == "putting_down":
        desired = &"PutDown01"
    elif worker_state == "carrying":
        desired = &"Carry01"
    elif worker_state == "to_resource":
        desired = &"Forward01"

    if desired == _visual_animation:
        return
    if bool(_visual.call("play_animation", desired, 0.12)):
        _visual_animation = desired


func _visual_animation_length(animation_name: StringName) -> float:
    if _visual == null:
        return 1.0
    if _visual.has_method("get_source_animation_length"):
        var source_length := float(_visual.call("get_source_animation_length", animation_name))
        if source_length > 0.0:
            return source_length
    var player := _visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
    if player == null or not player.has_animation(animation_name):
        return 1.0
    var animation := player.get_animation(animation_name)
    return animation.length if animation != null and animation.length > 0.0 else 1.0


func _should_react_to_damage() -> bool:
    # Unity WorkerController.OnHit applies damage during TakeUp/PutDown but
    # deliberately does not replace those animation states with Injured.
    return worker_state != "taking_up" and worker_state != "putting_down"
