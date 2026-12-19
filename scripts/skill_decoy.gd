extends StaticBody3D
class_name SkillDecoy

var health := 300.0
var lifetime := 5.0

func setup(starting_health: float, duration: float) -> void:
	health = maxf(1.0, starting_health)
	lifetime = maxf(0.1, duration)

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.5
	shape.shape = capsule
	shape.position.y = 0.75
	add_child(shape)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.65, 1.4, 0.35)
	visual.mesh = mesh
	visual.position.y = 0.7
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.68, 0.48, 0.16)
	visual.material_override = material
	add_child(visual)
	_expire()

func _expire() -> void:
	await get_tree().create_timer(lifetime).timeout
	if is_instance_valid(self):
		queue_free()

func take_damage(amount: float) -> void:
	health -= amount
	if health <= 0.0:
		queue_free()
