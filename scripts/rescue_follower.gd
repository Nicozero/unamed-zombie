extends CharacterBody3D
class_name RescueFollower

signal died

var health := 200.0
var max_health := 200.0
var move_speed := 1.8
var is_dead := false

func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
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

func follow_target(follow_target: Node3D, delta: float) -> void:
	if is_dead or not is_instance_valid(follow_target):
		return
	var offset := follow_target.global_position - global_position
	var distance := offset.length()
	var stop_distance := sqrt(2.0)
	if distance <= stop_distance:
		return
	var step := minf(move_speed * delta, distance - stop_distance)
	global_position += offset.normalized() * step

func take_damage(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	health = maxf(0.0, health - amount)
	if health <= 0.0:
		is_dead = true
		died.emit()
