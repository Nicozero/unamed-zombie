extends Node3D

const PlayerScript = preload("res://scripts/player.gd")
const ZombieScript = preload("res://scripts/zombie.gd")
const HudScript = preload("res://scripts/hud.gd")

var player: SurvivorPlayer
var hud: CanvasLayer
var wave := 0
var kills := 0
var alive_zombies := 0
var spawn_queue := 0
var spawn_timer := 0.0
var intermission := 3.0

func _ready() -> void:
    _build_world()
    player = PlayerScript.new()
    player.name = "Player"
    add_child(player)
    player.global_position = Vector3(0, 0, 5)
    player.died.connect(_on_player_died)
    hud = HudScript.new()
    add_child(hud)
    _start_next_wave()

func _process(delta: float) -> void:
    if not is_instance_valid(player) or player.is_dead:
        if is_instance_valid(hud):
            hud.update_status(wave, kills, alive_zombies, player.health, player.ammo, player.reserve_ammo)
        return
    if spawn_queue > 0:
        spawn_timer -= delta
        if spawn_timer <= 0.0:
            _spawn_zombie()
            spawn_queue -= 1
            spawn_timer = 0.8
    elif alive_zombies == 0:
        intermission -= delta
        if intermission <= 0.0:
            intermission = 4.0
            _start_next_wave()
    if is_instance_valid(hud):
        hud.update_status(wave, kills, alive_zombies, player.health, player.ammo, player.reserve_ammo)

func _build_world() -> void:
    var floor_body := StaticBody3D.new()
    floor_body.name = "ArenaFloor"
    var floor_mesh := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(70, 70)
    floor_mesh.mesh = plane
    var floor_mat := StandardMaterial3D.new()
    floor_mat.albedo_color = Color(0.16, 0.19, 0.17)
    floor_mat.roughness = 1.0
    floor_mesh.material_override = floor_mat
    floor_body.add_child(floor_mesh)
    var floor_shape := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size = Vector3(70, 0.2, 70)
    floor_shape.shape = box
    floor_shape.position.y = -0.1
    floor_body.add_child(floor_shape)
    add_child(floor_body)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-55, -25, 0)
    sun.light_energy = 1.1
    add_child(sun)
    var world_env := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    env.sky = Sky.new()
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.38, 0.43, 0.48)
    env.ambient_light_energy = 0.55
    world_env.environment = env
    add_child(world_env)

    for i in range(12):
        var angle := TAU * float(i) / 12.0
        var cover := StaticBody3D.new()
        cover.position = Vector3(cos(angle) * 18.0, 1.0, sin(angle) * 18.0)
        var visual := MeshInstance3D.new()
        var mesh := BoxMesh.new()
        mesh.size = Vector3(2.5, 2.0, 1.0)
        visual.mesh = mesh
        var mat := StandardMaterial3D.new()
        mat.albedo_color = Color(0.22, 0.25, 0.23)
        visual.material_override = mat
        cover.add_child(visual)
        var collider := CollisionShape3D.new()
        var shape := BoxShape3D.new()
        shape.size = mesh.size
        collider.shape = shape
        cover.add_child(collider)
        add_child(cover)

func _start_next_wave() -> void:
    wave += 1
    spawn_queue = 4 + wave * 2
    spawn_timer = 0.2
    if is_instance_valid(hud):
        hud.show_message("WAVE %d" % wave)

func _spawn_zombie() -> void:
    var zombie := ZombieScript.new()
    zombie.name = "Zombie_%d" % (kills + alive_zombies + spawn_queue)
    var angle := randf() * TAU
    zombie.global_position = Vector3(cos(angle) * 22.0, 0.0, sin(angle) * 22.0)
    zombie.target = player
    zombie.max_health = 65.0 + wave * 12.0
    zombie.health = zombie.max_health
    zombie.move_speed = 2.0 + minf(float(wave) * 0.06, 1.2)
    zombie.died.connect(_on_zombie_died)
    add_child(zombie)
    alive_zombies += 1

func _on_zombie_died() -> void:
    kills += 1
    alive_zombies = maxi(0, alive_zombies - 1)

func _on_player_died() -> void:
    if is_instance_valid(hud):
        hud.show_message("YOU DIED — KILLS: %d" % kills)
