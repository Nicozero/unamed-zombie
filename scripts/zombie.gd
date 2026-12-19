extends CharacterBody3D
class_name ZombieEnemy

signal died

@export var max_health := 65.0
@export var move_speed := 2.0
@export var attack_damage := 9.0
@export var attack_range := 1.65
var health := 65.0
var target: Node3D
var attack_timer := 0.0
var gravity := 18.0
var is_dead := false

func _ready() -> void:
    collision_layer = 1
    collision_mask = 1
    var collider := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.42
    capsule.height = 1.75
    collider.shape = capsule
    collider.position.y = 0.88
    add_child(collider)

    var visual := MeshInstance3D.new()
    var mesh := CapsuleMesh.new()
    mesh.radius = 0.4
    mesh.height = 1.7
    visual.mesh = mesh
    visual.position.y = 0.88
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.35, 0.48, 0.28)
    mat.roughness = 0.95
    visual.material_override = mat
    add_child(visual)

    var head := MeshInstance3D.new()
    var head_mesh := SphereMesh.new()
    head_mesh.radius = 0.25
    head_mesh.height = 0.5
    head.mesh = head_mesh
    head.position = Vector3(0, 1.82, 0)
    head.material_override = mat
    add_child(head)

func _physics_process(delta: float) -> void:
    if is_dead:
        return
    attack_timer = maxf(0.0, attack_timer - delta)
    if not is_on_floor():
        velocity.y -= gravity * delta
    if is_instance_valid(target):
        var offset := target.global_position - global_position
        offset.y = 0
        var distance := offset.length()
        if distance > attack_range:
            var direction := offset.normalized()
            velocity.x = direction.x * move_speed
            velocity.z = direction.z * move_speed
            look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z), Vector3.UP)
        else:
            velocity.x = move_toward(velocity.x, 0.0, move_speed * 5.0 * delta)
            velocity.z = move_toward(velocity.z, 0.0, move_speed * 5.0 * delta)
            if attack_timer <= 0.0 and target.has_method("take_damage"):
                target.take_damage(attack_damage)
                attack_timer = 1.0
    move_and_slide()

func take_damage(amount: float) -> void:
    if is_dead:
        return
    health -= amount
    if health <= 0.0:
        is_dead = true
        died.emit()
        queue_free()
