extends CharacterBody3D
class_name SurvivorPlayer

const ProjectileScript = preload("res://scripts/explosive_projectile.gd")
const BaseballProjectileScript = preload("res://scripts/baseball_projectile.gd")
const SkillGrenadeProjectileScript = preload("res://scripts/skill_grenade_projectile.gd")
const AvatarCatalogScript = preload("res://scripts/avatar_catalog.gd")
const ComboProgressionScript = preload("res://scripts/combo_progression.gd")
const WeaponCatalogScript = preload("res://scripts/weapon_catalog.gd")

signal died

@export var move_speed := 6.0
var avatar_base_move_speed := 6.0
@export var mouse_sensitivity := 0.0022
@export var max_health := 100.0
@export var magazine_size := 30
@export var reload_seconds := 1.0
var health := 100.0
var ammo := 30
var reserve_ammo := 150
var is_reloading := false
var is_dead := false
var avatar_reload_ratio := 1.0
var rpg_shoot_lock_remaining := 0.0
var movement_lock_remaining := 0.0
var gravity := 18.0
var pitch := -0.12
var fire_cooldown := 0.0
var weapon_name := "MP5"
var current_weapon_id := "MP5"
var weapon_type := "Rifle"
var weapon_damage := 1.56
var base_weapon_damage := 1.56
var weapon_damage_level := 1
var weapon_frequency_level := 1
var weapon_clip_level := 1
var weapon_range_level := 1
var weapon_stretch_level := 1
var weapon_stretch_max := 20.0
var weapon_sight_origin := 1.0
var weapon_sight_position := 1.0
var weapon_sight_recover_speed := 30.0
var weapon_sight_stretch_limit := 20.0
var base_fire_interval := 0.105
var fire_interval := 0.105
var combo_value := 0.0
var combo_tier := 0
var combo_damage_ratio := 1.0
var combo_rate_ratio := 1.0
var weapon_range := 70.0
var weapon_config: Dictionary = {}
var avatar_config: Dictionary = {}
var avatar_skill_name := "Whirlwind"
var avatar_damage_multiplier := 1.0
var avatar_armor := 0.0
var avatar_level := 1
var avatar_hp_level := 1
var avatar_damage_level := 1
var avatar_armor_level := 1
var skill_config: Dictionary = {}
var skill_cooldown := 0.0
var skill_level := 1
var active_whirlwind := false
var active_skill_state := false
var active_skill_limit_move := false
var weapon_inventory: Dictionary = {}
var camera: Camera3D
var pivot: Node3D
var weapon_root: Node3D
var _weapon_audio_players: Array[AudioStreamPlayer3D] = []
var _weapon_audio_index := 0
var _weapon_audio_cache: Dictionary = {}

func _ready() -> void:
	health = max_health
	ammo = magazine_size
	avatar_base_move_speed = move_speed
	_build_character()
	_build_weapon_audio_pool()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _build_weapon_audio_pool() -> void:
	for index in range(4):
		var audio_player := AudioStreamPlayer3D.new()
		audio_player.name = "WeaponAudio%d" % index
		audio_player.max_distance = 55.0
		audio_player.unit_size = 4.0
		add_child(audio_player)
		_weapon_audio_players.append(audio_player)

func _get_weapon_fire_sound() -> String:
	var kind := weapon_type.to_lower()
	if kind == "shotgun":
		return "ShotShotGun01_a.wav"
	if kind == "pistol":
		return "ShotPistol01_a.wav"
	if kind == "gatlin" or kind == "gatling":
		return "ShotGatlin02.wav"
	if kind in ["rpg", "rocketlauncher", "m32", "pgm"]:
		return "ShotRPG01_a.wav"
	if kind == "ioncannon":
		return "ShotIonGun01_a.wav"
	if kind == "icegun":
		return "ShotCryoGun01_a.wav"
	if kind == "laser":
		return "ShotLaserGun01.wav"
	if kind == "grenade":
		return "ShotGrenade01_a.wav"
	return "ShotRifle01_a.wav"

func _get_weapon_impact_sound(collider: Object) -> String:
	if collider is Node:
		if collider.is_in_group("wood"):
			return "BulletHitWood01_a.wav"
		if collider.is_in_group("metal"):
			return "BulletHitMetal01_a.wav"
		if collider.has_method("take_damage"):
			return ["BulletHitBody01_a.wav", "BulletHitBody01_b.wav", "BulletHitBody01_c.wav", "BulletHitBody01_d.wav"][randi_range(0, 3)]
	return ["BulletHitDirt01_a.wav", "BulletHitDirt01_b.wav", "BulletHitDirt01_c.wav"][randi_range(0, 2)]

func _get_weapon_reload_sound() -> String:
	var kind := weapon_type.to_lower()
	if kind == "shotgun":
		return "ReloadShotGun01.wav"
	if kind in ["rpg", "rocketlauncher", "m32", "pgm"]:
		return "ReloadRPG01.wav"
	if kind == "grenade":
		return "ReloadGrenade01.wav"
	if kind == "laser":
		return "ReloadLaserGun01.wav"
	return "ReloadRifle01.wav"

func _play_weapon_sound(file_name: String) -> void:
	if _weapon_audio_players.is_empty():
		return
	var stream: AudioStream = _weapon_audio_cache.get(file_name)
	if stream == null:
		var path := "res://assets/unity_import/Assets/AudioClip/%s" % file_name
		if not ResourceLoader.exists(path):
			return
		stream = load(path) as AudioStream
		if stream == null:
			return
		_weapon_audio_cache[file_name] = stream
	var audio_player := _weapon_audio_players[_weapon_audio_index]
	_weapon_audio_index = (_weapon_audio_index + 1) % _weapon_audio_players.size()
	audio_player.stream = stream
	audio_player.play()

func _stop_weapon_audio() -> void:
	for audio_player in _weapon_audio_players:
		if is_instance_valid(audio_player):
			audio_player.stop()

func setup_weapon(config: Dictionary) -> void:
	var next_weapon_id := str(config.get("name", "MP5"))
	if not current_weapon_id.is_empty() and weapon_inventory.has(current_weapon_id):
		weapon_inventory[current_weapon_id] = _current_weapon_save_data()
	weapon_config = config.duplicate(true)
	_apply_weapon_movement_drag()
	current_weapon_id = next_weapon_id
	var display_name := str(config.get("display_name", next_weapon_id))
	weapon_name = display_name
	weapon_type = str(config.get("type", "Rifle"))
	magazine_size = int(config.get("magazine_size", magazine_size))
	if weapon_inventory.has(next_weapon_id):
		var saved: Dictionary = weapon_inventory[next_weapon_id]
		weapon_damage_level = clampi(int(saved.get("damage_level", 1)), 1, maxi(1, int(config.get("max_level", 1))))
		weapon_frequency_level = clampi(int(saved.get("frequency_level", 1)), 1, maxi(1, int(config.get("max_level", 1))))
		weapon_clip_level = clampi(int(saved.get("clip_level", 1)), 1, maxi(1, int(config.get("max_level", 1))))
		weapon_range_level = clampi(int(saved.get("range_level", 1)), 1, maxi(1, int(config.get("max_level", 1))))
		weapon_stretch_level = clampi(int(saved.get("stretch_level", 1)), 1, maxi(1, int(config.get("max_level", 1))))
		ammo = int(saved.get("ammo", magazine_size))
		reserve_ammo = int(saved.get("reserve", 0))
	else:
		var total_bullets := int(config.get("initial_bullets", magazine_size + reserve_ammo))
		ammo = mini(magazine_size, total_bullets)
		reserve_ammo = maxi(0, total_bullets - ammo)
		weapon_damage_level = 1
		weapon_frequency_level = 1
		weapon_clip_level = 1
		weapon_range_level = 1
		weapon_stretch_level = 1
		weapon_inventory[next_weapon_id] = _current_weapon_save_data()
	var clip_conf_base := int(config.get("magazine_size", magazine_size))
	var clip_conf_max := int(config.get("magazine_max", clip_conf_base))
	var max_level := maxi(1, int(config.get("max_level", 1)))
	magazine_size = int(float(clip_conf_base) + float(weapon_clip_level - 1) * float(clip_conf_max - clip_conf_base) / float(maxi(1, max_level - 1)))
	ammo = mini(ammo, magazine_size)
	base_fire_interval = maxf(0.05, WeaponCatalogScript.get_weapon_frequency(config, weapon_frequency_level))
	fire_interval = maxf(0.05, base_fire_interval / combo_rate_ratio)
	var range_base := float(config.get("range", 0.0))
	var range_max := float(config.get("range_max", range_base))
	weapon_range = range_base + float(weapon_range_level - 1) * (range_max - range_base) / float(maxi(1, max_level - 1))
	if weapon_range <= 0.0:
		weapon_range = 70.0
	_update_weapon_sight_origin(true)
	base_weapon_damage = WeaponCatalogScript.get_weapon_damage_per_shot(config, weapon_damage_level) * avatar_damage_multiplier
	weapon_damage = base_weapon_damage * combo_damage_ratio
	_rebuild_weapon_visual()

func _current_weapon_save_data() -> Dictionary:
	return {
		"ammo": ammo,
		"reserve": reserve_ammo,
		"damage_level": weapon_damage_level,
		"frequency_level": weapon_frequency_level,
		"clip_level": weapon_clip_level,
		"range_level": weapon_range_level,
		"stretch_level": weapon_stretch_level
	}

func get_weapon_upgrade_price(track: String) -> int:
	var level := weapon_damage_level
	if track == "frequency":
		level = weapon_frequency_level
	elif track == "clip":
		level = weapon_clip_level
	elif track == "range":
		level = weapon_range_level
	elif track == "stretch":
		level = weapon_stretch_level
	elif track != "damage":
		return 0
	return WeaponCatalogScript.get_weapon_upgrade_price(weapon_config, track, level)

func apply_weapon_upgrade(track: String) -> bool:
	var max_level := maxi(1, int(weapon_config.get("max_level", 1)))
	match track:
		"damage":
			if weapon_damage_level >= max_level:
				return false
			weapon_damage_level += 1
		"frequency":
			if weapon_frequency_level >= max_level:
				return false
			weapon_frequency_level += 1
		"clip":
			if weapon_clip_level >= max_level:
				return false
			weapon_clip_level += 1
		"range":
			if weapon_range_level >= max_level:
				return false
			weapon_range_level += 1
		"stretch":
			if weapon_stretch_level >= max_level:
				return false
			weapon_stretch_level += 1
		_:
			return false
	if track == "clip":
		var base_clip := int(weapon_config.get("magazine_size", magazine_size))
		var max_clip := int(weapon_config.get("magazine_max", base_clip))
		magazine_size = int(float(base_clip) + float(weapon_clip_level - 1) * float(max_clip - base_clip) / float(maxi(1, max_level - 1)))
	elif track == "frequency":
		base_fire_interval = maxf(0.05, WeaponCatalogScript.get_weapon_frequency(weapon_config, weapon_frequency_level))
		fire_interval = maxf(0.05, base_fire_interval / combo_rate_ratio)
	elif track == "range":
		var range_base := float(weapon_config.get("range", 0.0))
		var range_max := float(weapon_config.get("range_max", range_base))
		weapon_range = range_base + float(weapon_range_level - 1) * (range_max - range_base) / float(maxi(1, max_level - 1))
		if weapon_range <= 0.0:
			weapon_range = 70.0
	elif track == "stretch":
		_update_weapon_sight_origin(false)
	elif track == "damage":
		base_weapon_damage = WeaponCatalogScript.get_weapon_damage_per_shot(weapon_config, weapon_damage_level) * avatar_damage_multiplier
		weapon_damage = base_weapon_damage * combo_damage_ratio
	weapon_inventory[current_weapon_id] = _current_weapon_save_data()
	return true

func _update_weapon_sight_origin(reset_position: bool, running: bool = false) -> void:
	var max_level := maxi(1, int(weapon_config.get("max_level", 1)))
	var stretch_base := float(weapon_config.get("stretch_max", 20.0))
	var stretch_max := float(weapon_config.get("stretch_max_max", stretch_base))
	weapon_stretch_max = stretch_base + float(weapon_stretch_level - 1) * (stretch_max - stretch_base) / float(maxi(1, max_level - 1))
	var origin_key := "stretch_range_run" if running else "stretch_range"
	var configured_origin := float(weapon_config.get(origin_key, weapon_config.get("stretch_range", 0.0)))
	weapon_sight_origin = minf(configured_origin, weapon_stretch_max)
	weapon_sight_stretch_limit = weapon_stretch_max
	weapon_sight_position = minf(weapon_sight_position, weapon_sight_stretch_limit)
	if reset_position:
		weapon_sight_position = weapon_sight_origin

func _recover_weapon_sight(delta: float) -> void:
	weapon_sight_position = move_toward(weapon_sight_position, weapon_sight_origin, weapon_sight_recover_speed * delta)

func _get_recoil_fire_direction() -> Vector3:
	var viewport_size := get_viewport().get_visible_rect().size
	var spread_radius := absf(weapon_sight_position - weapon_sight_origin) * viewport_size.y / 320.0
	if spread_radius <= 0.0:
		return -camera.global_transform.basis.z
	var offset := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * spread_radius
	return camera.project_ray_normal(viewport_size * 0.5 + offset).normalized()

func _apply_weapon_recoil() -> void:
	var recoil := maxf(0.0, float(weapon_config.get("recoil", 0.0)))
	weapon_sight_position = minf(weapon_sight_stretch_limit, weapon_sight_position + recoil)

func configure_avatar(config: Dictionary) -> void:
	if config.is_empty():
		return
	avatar_config = config.duplicate(true)
	avatar_reload_ratio = maxf(0.01, float(config.get("reloadRatio", 1.0)))
	avatar_skill_name = str(config.get("firstSkill", ""))
	var stats: Dictionary = config.get("stats", {})
	var hp_stats: Dictionary = stats.get("hp", {})
	var speed_stats: Dictionary = stats.get("speed", {})
	var damage_stats: Dictionary = stats.get("damage", {})
	var armor_stats: Dictionary = stats.get("armor", {})
	var source_hp := float(hp_stats.get("base", 500.0))
	max_health = maxf(1.0, source_hp / 5.0)
	health = max_health
	avatar_base_move_speed = float(speed_stats.get("base", move_speed))
	_apply_weapon_movement_drag()
	avatar_damage_multiplier = maxf(0.1, float(damage_stats.get("base", 10.0)) / 10.0)
	avatar_armor = maxf(0.0, float(armor_stats.get("base", 0.0)))
	weapon_damage = WeaponCatalogScript.get_weapon_damage_per_shot(weapon_config, weapon_damage_level) * avatar_damage_multiplier
	apply_avatar_progression({})


func apply_avatar_progression(levels: Dictionary) -> void:
	if avatar_config.is_empty():
		return
	var max_level := maxi(1, int(avatar_config.get("maxLevel", 60)))
	avatar_level = clampi(int(levels.get("level", 1)), 1, max_level)
	avatar_hp_level = clampi(int(levels.get("hp", 1)), 1, max_level)
	avatar_damage_level = clampi(int(levels.get("damage", 1)), 1, max_level)
	avatar_armor_level = clampi(int(levels.get("armor", 1)), 1, max_level)
	var stats: Dictionary = avatar_config.get("stats", {})
	var hp_stats: Dictionary = stats.get("hp", {})
	var damage_stats: Dictionary = stats.get("damage", {})
	var armor_stats: Dictionary = stats.get("armor", {})
	var speed_stats: Dictionary = stats.get("speed", {})
	var hp_base := float(hp_stats.get("base", 100.0))
	var hp_ratio := float(avatar_config.get("hpRatio", 1.0))
	var hp_cfgs: Array = AvatarCatalogScript.global_configs.get("AvatarHpCfg", [])
	if not hp_cfgs.is_empty():
		var hp_cfg: Dictionary = hp_cfgs[0]
		var level_value := float(avatar_hp_level)
		max_health = maxf(1.0, (hp_base + (float(hp_cfg.get("ParaA", 0.0)) * level_value * level_value + float(hp_cfg.get("ParaB", 0.0)) * level_value + float(hp_cfg.get("ParaC", 0.0))) * hp_ratio) / 5.0)
	else:
		max_health = hp_base
	var damage_base := float(damage_stats.get("base", 10.0))
	var damage_max := float(damage_stats.get("max", damage_base))
	var damage_progress := pow(float(avatar_damage_level - 1) / float(maxi(1, max_level - 1)), 2.0)
	avatar_damage_multiplier = maxf(0.1, lerpf(damage_base, damage_max, damage_progress) / 10.0)
	var armor_base := float(armor_stats.get("base", 0.0))
	var armor_max := float(armor_stats.get("max", armor_base))
	var armor_progress := pow(float(avatar_armor_level - 1) / float(maxi(1, max_level - 1)), 2.0)
	avatar_armor = maxf(0.0, lerpf(armor_base, armor_max, armor_progress))
	var speed_base := float(speed_stats.get("base", move_speed))
	var speed_max := float(speed_stats.get("max", speed_base))
	avatar_base_move_speed = lerpf(speed_base, speed_max, float(avatar_level - 1) / float(maxi(1, max_level - 1)))
	_apply_weapon_movement_drag()
	health = max_health
	base_weapon_damage = WeaponCatalogScript.get_weapon_damage_per_shot(weapon_config, weapon_damage_level) * avatar_damage_multiplier
	weapon_damage = base_weapon_damage * combo_damage_ratio

func _apply_weapon_movement_drag() -> void:
	var drag := float(weapon_config.get("move_speed_drag", 0.0))
	move_speed = maxf(0.0, avatar_base_move_speed - drag)

func configure_skill(config: Dictionary, level: int = 1) -> void:
	skill_config = config.duplicate(true)
	skill_level = clampi(level, 1, int(skill_config.get("maxLevel", 20)))
	skill_cooldown = 0.0

func can_add_reserve_ammo(amount: int) -> bool:
	return amount > 0 and ammo + reserve_ammo + amount <= 19999

func add_reserve_ammo(amount: int) -> bool:
	if not can_add_reserve_ammo(amount):
		return false
	reserve_ammo += amount
	return true

func add_battle_reserve_ammo(amount: int) -> bool:
	if amount <= 0:
		return false
	reserve_ammo += amount
	return true

func equip_weapon(config: Dictionary) -> void:
	if active_whirlwind or active_skill_state:
		return
	setup_weapon(config)
	is_reloading = false
	fire_cooldown = 0.0

func _build_character() -> void:
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.8
	collider.shape = capsule
	collider.position.y = 0.9
	add_child(collider)

	var body := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.36
	body_mesh.height = 1.65
	body.mesh = body_mesh
	body.position.y = 0.9
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.18, 0.34, 0.42)
	body.material_override = body_mat
	add_child(body)

	pivot = Node3D.new()
	pivot.position = Vector3(0, 1.55, 0)
	add_child(pivot)
	camera = Camera3D.new()
	camera.position = Vector3(0, 0.25, 4.6)
	camera.current = true
	pivot.add_child(camera)
	camera.look_at(Vector3.ZERO, Vector3.UP)
	_rebuild_weapon_visual()


func _rebuild_weapon_visual() -> void:
	if not is_instance_valid(camera):
		return
	if is_instance_valid(weapon_root):
		weapon_root.queue_free()
	weapon_root = Node3D.new()
	weapon_root.name = "WeaponVisual_" + current_weapon_id
	weapon_root.position = Vector3(0.34, -0.28, -0.58)
	camera.add_child(weapon_root)
	var is_shotgun := weapon_type.to_lower() == "shotgun"
	var receiver := BoxMesh.new()
	receiver.size = Vector3(0.19, 0.16, 0.52 if is_shotgun else 0.42)
	_add_weapon_mesh(receiver, Vector3(0.0, 0.0, 0.0), Color(0.105, 0.12, 0.13))
	var stock := BoxMesh.new()
	stock.size = Vector3(0.17, 0.13, 0.26)
	_add_weapon_mesh(stock, Vector3(0.0, 0.015, 0.31), Color(0.19, 0.16, 0.12))
	var grip := BoxMesh.new()
	grip.size = Vector3(0.11, 0.22, 0.13)
	_add_weapon_mesh(grip, Vector3(0.0, -0.16, 0.08), Color(0.12, 0.13, 0.13))
	var magazine := BoxMesh.new()
	magazine.size = Vector3(0.12, 0.2 if is_shotgun else 0.25, 0.15)
	_add_weapon_mesh(magazine, Vector3(0.0, -0.17, -0.04), Color(0.16, 0.17, 0.17))
	var barrel_count := 2 if is_shotgun else 1
	for index in range(barrel_count):
		var barrel := CylinderMesh.new()
		barrel.top_radius = 0.027 if is_shotgun else 0.018
		barrel.bottom_radius = barrel.top_radius
		barrel.height = 0.42 if is_shotgun else 0.36
		var x_offset := (float(index) - 0.5) * 0.075 if is_shotgun else 0.0
		var barrel_node := _add_weapon_mesh(barrel, Vector3(x_offset, 0.015, -0.43), Color(0.075, 0.085, 0.09))
		barrel_node.rotation.x = PI * 0.5

func _add_weapon_mesh(mesh: Mesh, local_position: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = local_position
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.45
	material.roughness = 0.55
	instance.material_override = material
	weapon_root.add_child(instance)
	return instance

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		pitch = clampf(pitch - event.relative.y * mouse_sensitivity, -0.85, 0.45)
		pivot.rotation.x = pitch
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	rpg_shoot_lock_remaining = maxf(0.0, rpg_shoot_lock_remaining - delta)
	movement_lock_remaining = maxf(0.0, movement_lock_remaining - delta)
	_recover_weapon_sight(delta)
	skill_cooldown = maxf(0.0, skill_cooldown - delta)
	_update_combo(delta)
	if Input.is_action_just_pressed("skill"):
		use_skill()
	var input_2d := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	if movement_lock_remaining > 0.0:
		input_2d = Vector2.ZERO
	_update_weapon_sight_origin(false, not input_2d.is_zero_approx())
	var local_movement := _get_directional_movement_velocity(input_2d)
	var world_movement := transform.basis * local_movement
	velocity.x = world_movement.x
	velocity.z = world_movement.z
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = 5.0
	else:
		velocity.y = 0.0
	move_and_slide()
	if Input.is_action_pressed("fire"):
		fire()
	if Input.is_action_just_pressed("reload"):
		reload()

func _get_directional_movement_velocity(input_2d: Vector2) -> Vector3:
	if active_skill_limit_move:
		return Vector3.ZERO
	return Vector3(
		input_2d.x * move_speed * 0.8,
		0.0,
		input_2d.y * (move_speed * 0.5 if input_2d.y > 0.0 else move_speed)
	)

func apply_movement_lock(duration: float) -> void:
	movement_lock_remaining = maxf(movement_lock_remaining, maxf(0.0, duration))

func fire() -> void:
	if is_dead or active_whirlwind or active_skill_state or is_reloading or fire_cooldown > 0.0:
		return
	var infinite_ammo := bool(weapon_config.get("infinite_ammo", false))
	if ammo <= 0 and not infinite_ammo:
		reload()
		return
	if not infinite_ammo:
		ammo -= 1
	fire_cooldown = fire_interval
	_play_weapon_sound(_get_weapon_fire_sound())
	if weapon_type.to_lower() == "rocketlauncher" or current_weapon_id.to_lower() == "rpg":
		rpg_shoot_lock_remaining = 1.0
	var hit_any := false
	var weapon_type_lower := weapon_type.to_lower()
	var direction: Vector3 = -camera.global_transform.basis.z
	if weapon_type_lower == "rifle" or weapon_type_lower == "pistol" or weapon_type_lower == "gatling" or weapon_type_lower == "gatlin":
		direction = _get_recoil_fire_direction()
	_apply_weapon_recoil()
	if weapon_type_lower == "icegun":
		_fire_ice_beam(direction)
		return
	if weapon_type_lower == "laser":
		_fire_piercing_beam(direction)
		return
	if weapon_type_lower == "shotgun":
		_fire_shotgun_cone()
		return
	if weapon_type_lower == "rpg" or weapon_type_lower == "m32" or weapon_type_lower == "ioncannon" or weapon_type_lower == "pgm":
		var projectile_damage := weapon_damage
		var blast_radius := 4.0
		var projectile_speed := 20.0
		var projectile_color := Color(1.0, 0.38, 0.12)
		var source_blast_radius := float(weapon_config.get("explode_range", 0.0))
		if source_blast_radius > 0.0:
			blast_radius = source_blast_radius
		if weapon_type_lower == "pgm":
			projectile_speed = 20.0
			projectile_color = Color(0.72, 0.78, 0.88)
		elif weapon_type_lower == "ioncannon":
			projectile_speed = 28.0
			projectile_color = Color(0.25, 0.75, 1.0)
		var projectile = ProjectileScript.new()
		projectile.configure(direction, projectile_damage, blast_radius, projectile_speed, get_rid(), projectile_color, float(weapon_config.get("combo_base", 0.0)), self)
		if weapon_type_lower == "pgm":
			projectile.homing_target = _find_pgm_target(direction)
		get_parent().add_child(projectile)
		projectile.global_position = camera.global_position + direction * 0.8
		return
	var from := camera.global_position
	var to := from + direction * weapon_range
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [get_rid()]
	query.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var collider = hit.get("collider")
		# Unity EnemyController.OnHitSound emits body impacts at the enemy position.
		if not collider is ZombieEnemy:
			_play_weapon_sound(_get_weapon_impact_sound(collider))
		if collider and collider.has_method("take_weapon_damage"):
			collider.take_weapon_damage(weapon_damage, weapon_type_lower, 0.0, true, self)
			hit_any = true
		elif collider and collider.has_method("take_damage"):
			collider.take_damage(weapon_damage, true, self)
			hit_any = true
	if hit_any:
		add_combo_value(float(weapon_config.get("combo_base", 0.0)))


func _find_pgm_target(direction: Vector3) -> Node3D:
	var best_target: Node3D
	var best_distance := weapon_range
	for enemy in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(enemy):
			continue
		var target_point: Vector3 = enemy.global_position + Vector3.UP * 0.85
		var offset: Vector3 = target_point - camera.global_position
		var distance := offset.length()
		if distance <= 0.1 or distance >= best_distance:
			continue
		if direction.dot(offset / distance) < 0.72:
			continue
		var query := PhysicsRayQueryParameters3D.create(camera.global_position, target_point)
		query.exclude = [get_rid()]
		query.collision_mask = 1
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and hit.get("collider") != enemy:
			continue
		best_target = enemy
		best_distance = distance
	return best_target

func _fire_ice_beam(direction: Vector3) -> void:
	var freeze_duration := float(weapon_config.get("frozen_time", 2.5))
	var hit_any := false
	var cone_limit := cos(deg_to_rad(30.0))
	for enemy in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(enemy) or not enemy.has_method("take_damage"):
			continue
		var target_point: Vector3 = enemy.global_position + Vector3.UP * 0.85
		var offset: Vector3 = target_point - camera.global_position
		var distance := offset.length()
		if distance > weapon_range or distance <= 0.1:
			continue
		var target_direction := offset / distance
		if direction.dot(target_direction) < cone_limit:
			continue
		var query := PhysicsRayQueryParameters3D.create(camera.global_position, target_point)
		query.exclude = [get_rid()]
		query.collision_mask = 1
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or hit.get("collider") == enemy:
			if enemy.has_method("take_weapon_damage"):
				enemy.take_weapon_damage(weapon_damage, "icegun", freeze_duration, true, self)
			else:
				enemy.take_damage(weapon_damage)
				if enemy.has_method("apply_freeze"):
					enemy.apply_freeze(freeze_duration)
			hit_any = true
	if hit_any:
		add_combo_value(float(weapon_config.get("combo_base", 0.0)))

func _is_within_shotgun_cone(target_position: Vector3) -> bool:
	var local_position := to_local(target_position)
	if local_position.z >= 0.0:
		return false
	return absf(local_position.x) < (-local_position.z / tan(PI / 3.0))

func _has_shotgun_line_of_sight(target_position: Vector3) -> bool:
	var origin := global_position + Vector3.UP * 0.9
	var query := PhysicsRayQueryParameters3D.create(origin, target_position)
	query.collision_mask = 0xFFFFFFFF
	var excluded: Array[RID] = [get_rid()]
	for group_name in ["zombies", "npcs", "players"]:
		for candidate in get_tree().get_nodes_in_group(group_name):
			if is_instance_valid(candidate) and candidate is CollisionObject3D:
				excluded.append(candidate.get_rid())
	query.exclude = excluded
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _fire_shotgun_cone() -> void:
	var hit_any := false
	var origin := global_position + Vector3.UP * 0.9
	for enemy in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(enemy) or bool(enemy.get("is_dead")):
			continue
		var target_position: Vector3 = enemy.global_position + Vector3.UP * 0.9
		if origin.distance_to(target_position) >= weapon_range:
			continue
		if not _is_within_shotgun_cone(target_position) or not _has_shotgun_line_of_sight(target_position):
			continue
		if enemy.has_method("take_weapon_damage"):
			enemy.take_weapon_damage(weapon_damage, "shotgun", 0.0, true, self)
		elif enemy.has_method("take_damage"):
			enemy.take_damage(weapon_damage, true, self)
		hit_any = true
	if hit_any:
		add_combo_value(float(weapon_config.get("combo_base", 0.0)))

func _fire_piercing_beam(direction: Vector3) -> void:
	var targets: Array[Dictionary] = []
	for enemy in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(enemy) or not enemy.has_method("take_damage"):
			continue
		var target_point: Vector3 = enemy.global_position + Vector3.UP * 0.85
		var offset: Vector3 = target_point - camera.global_position
		var distance := offset.length()
		if distance > weapon_range or distance <= 0.1:
			continue
		var target_direction := offset / distance
		if direction.dot(target_direction) < 0.995:
			continue
		targets.append({"enemy": enemy, "point": target_point, "distance": distance})
	targets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.distance) < float(b.distance))
	for target_data in targets:
		var enemy = target_data.enemy
		var query := PhysicsRayQueryParameters3D.create(camera.global_position, target_data.point)
		query.exclude = [get_rid()]
		query.collision_mask = 1
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and hit.get("collider") != enemy:
			continue
		if enemy.has_method("take_weapon_damage"):
			enemy.take_weapon_damage(weapon_damage, weapon_type.to_lower(), 0.0, true, self)
		else:
			enemy.take_damage(weapon_damage)
		add_combo_value(float(weapon_config.get("combo_base", 0.0)))

func add_combo_value(value: float) -> void:
	if value <= 0.0:
		return
	combo_value = minf(40.0, combo_value + value)
	var next_tier := ComboProgressionScript.tier_for_value(combo_value, combo_tier)
	if next_tier > combo_tier:
		combo_tier = next_tier
		_apply_combo_tier()

func _update_combo(delta: float) -> void:
	if combo_value <= 0.0:
		return
	combo_value = maxf(0.0, combo_value - delta * ComboProgressionScript.decay_rate(combo_tier))
	if combo_value <= 0.0:
		combo_tier = 0
		_apply_combo_tier()

func get_combo_limit() -> float:
	return ComboProgressionScript.limit_for_tier(combo_tier)

func _apply_combo_tier() -> void:
	combo_damage_ratio = 1.0
	combo_rate_ratio = 1.0
	if combo_tier > 0:
		var combo_configs: Array = AvatarCatalogScript.combo_configs
		var index := mini(combo_tier - 1, combo_configs.size() - 1)
		if index >= 0:
			var config: Dictionary = combo_configs[index]
			combo_damage_ratio = float(config.get("DmgRatio", 1.0))
			combo_rate_ratio = float(config.get("RateRatio", 1.0))
	weapon_damage = base_weapon_damage * combo_damage_ratio
	fire_interval = maxf(0.05, base_fire_interval / combo_rate_ratio)

func _transfer_reload_ammo() -> int:
	if bool(weapon_config.get("infinite_ammo", false)) or ammo >= magazine_size or reserve_ammo <= 0:
		return 0
	var loaded := mini(magazine_size - ammo, reserve_ammo)
	ammo += loaded
	reserve_ammo -= loaded
	return loaded

func can_start_reload() -> bool:
	if is_dead or active_whirlwind or active_skill_state or is_reloading or bool(weapon_config.get("infinite_ammo", false)) or ammo >= magazine_size or reserve_ammo <= 0:
		return false
	if (weapon_type.to_lower() == "rocketlauncher" or current_weapon_id.to_lower() == "rpg") and rpg_shoot_lock_remaining > 0.0:
		return false
	return true

func get_reload_animation_duration() -> float:
	return reload_seconds / maxf(0.01, avatar_reload_ratio)

func reload() -> void:
	if not can_start_reload() or _transfer_reload_ammo() <= 0:
		return
	is_reloading = true
	_play_weapon_sound(_get_weapon_reload_sound())
	await get_tree().create_timer(get_reload_animation_duration() * 0.85).timeout
	if not is_inside_tree():
		return
	is_reloading = false

func take_damage(amount: float) -> void:
	# Unity PlayerController.EnableControll rejects hits during IDLE_SHOOT_LOCK.
	if is_dead or rpg_shoot_lock_remaining > 0.0 or amount <= 0.0:
		return
	var armor_reduction := clampf(avatar_armor / 100.0, 0.0, 0.95)
	health = maxf(0.0, health - amount * (1.0 - armor_reduction))
	if health <= 0.0:
		health = 0.0
		is_dead = true
		_stop_weapon_audio()
		is_reloading = false
		active_whirlwind = false
		active_skill_state = false
		died.emit()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func use_skill() -> void:
	if is_dead or active_whirlwind or active_skill_state or skill_config.is_empty() or skill_cooldown > 0.0:
		return
	var skill_name := str(skill_config.get("name", avatar_skill_name))
	var stats: Dictionary = skill_config.get("stats", {})
	var cooldown_stats: Dictionary = stats.get("cdtime", {})
	var cooldown := _skill_stat(cooldown_stats, "base", 10.0)
	skill_cooldown = maxf(0.1, cooldown)
	match skill_name:
		"Whirlwind":
			_start_whirlwind(stats)
		"Grenade":
			_run_avatar_skill_state("Grenade", Callable(self, "_throw_skill_grenade").bind(stats))
		"BaseballRobot":
			_deploy_pitcher(stats)
		"Scarecrow":
			_run_avatar_skill_state("Scarecrow", Callable(self, "_deploy_scarecrow").bind(stats))
		"Enchant":
			_run_avatar_skill_state("Enchant", Callable(self, "_charm_aimed_zombies"))
		_:
			skill_cooldown = 0.0

func _skill_stat(stats: Dictionary, key: String, fallback: float) -> float:
	if not stats.has("base"):
		return fallback
	return AvatarCatalogScript.get_skill_stat_value(skill_config, key, skill_level, fallback)

func _get_whirlwind_tick_damage(stats: Dictionary) -> float:
	var duration := maxf(0.01, _skill_stat(stats.get("lifetime", {}), "base", 4.0))
	var frequency := maxf(0.1, _skill_stat(stats.get("frequency", {}), "base", 0.5))
	var total_damage := _skill_stat(stats.get("damage", {}), "base", 90.0)
	return total_damage / duration * frequency

func _get_avatar_skill_state_profile(skill_name: String) -> Dictionary:
	match skill_name:
		"Grenade":
			return {"duration": 0.85, "event_delay": 0.533333, "limit_move": false}
		"Enchant":
			return {"duration": 0.95, "event_delay": 0.033333, "limit_move": false}
		"BaseballRobot", "Scarecrow":
			return {"duration": 0.85, "event_delay": 0.0, "limit_move": true}
	return {"duration": 0.0, "event_delay": 0.0, "limit_move": false}

func _run_avatar_skill_state(skill_name: String, event_action: Callable, exit_action: Callable = Callable()) -> void:
	var profile := _get_avatar_skill_state_profile(skill_name)
	_run_timed_skill_state(float(profile.get("duration", 0.0)), float(profile.get("event_delay", 0.0)), event_action, bool(profile.get("limit_move", false)), exit_action)

func _run_timed_skill_state(duration: float, event_delay: float, event_action: Callable, limit_move: bool, exit_action: Callable) -> void:
	active_skill_state = true
	active_skill_limit_move = limit_move
	if is_instance_valid(weapon_root):
		weapon_root.visible = false
	var safe_duration := maxf(0.0, duration)
	var safe_event_delay := clampf(event_delay, 0.0, safe_duration)
	if safe_event_delay > 0.0:
		await get_tree().create_timer(safe_event_delay).timeout
		if not is_inside_tree():
			return
	if not is_dead and event_action.is_valid():
		event_action.call()
	var remaining := safe_duration - safe_event_delay
	if remaining > 0.0:
		await get_tree().create_timer(remaining).timeout
	if not is_inside_tree():
		return
	if exit_action.is_valid():
		exit_action.call()
	active_skill_state = false
	active_skill_limit_move = false
	if is_instance_valid(weapon_root):
		weapon_root.visible = not is_dead

func _start_whirlwind(stats: Dictionary) -> void:
	if active_whirlwind:
		return
	active_whirlwind = true
	if is_instance_valid(weapon_root):
		weapon_root.visible = false
	var duration := _skill_stat(stats.get("lifetime", {}), "base", 4.0)
	var frequency := maxf(0.1, _skill_stat(stats.get("frequency", {}), "base", 0.5))
	var damage := _get_whirlwind_tick_damage(stats)
	var radius := _skill_stat(stats.get("range", {}), "base", 5.0)
	_run_whirlwind(duration, frequency, damage, radius)

func _get_whirlwind_pulse_times(duration: float, frequency: float) -> Array[float]:
	var pulse_times: Array[float] = []
	var pulse := maxf(0.01, frequency)
	var next_pulse := pulse
	while next_pulse <= duration + 0.000001:
		pulse_times.append(next_pulse)
		next_pulse += pulse
	return pulse_times

func _run_whirlwind(duration: float, frequency: float, damage: float, radius: float) -> void:
	var elapsed := 0.0
	for pulse_time in _get_whirlwind_pulse_times(duration, frequency):
		await get_tree().create_timer(pulse_time - elapsed).timeout
		elapsed = pulse_time
		if not is_inside_tree() or is_dead:
			break
		_damage_enemies_in_radius(global_position, radius, damage)
	active_whirlwind = false
	if is_instance_valid(weapon_root):
		weapon_root.visible = not is_dead

func _throw_skill_grenade(stats: Dictionary) -> void:
	var damage := _skill_stat(stats.get("damage", {}), "base", 21.0)
	var radius := _skill_stat(stats.get("range", {}), "base", 3.0)
	var forward := -camera.global_transform.basis.z.normalized()
	var origin := camera.global_position + forward
	var horizontal_speed := 12.0
	var flight_time := 10.0 / horizontal_speed
	var vertical_speed := 0.5 * 9.81 * flight_time
	var initial_velocity := forward * horizontal_speed + Vector3.UP * vertical_speed
	var grenade = SkillGrenadeProjectileScript.new()
	get_tree().current_scene.add_child(grenade)
	grenade.call("setup", origin, initial_velocity, damage, radius, self)

func _deploy_pitcher(stats: Dictionary) -> void:
	var duration := _skill_stat(stats.get("lifetime", {}), "base", 12.0)
	var frequency := maxf(0.1, _skill_stat(stats.get("frequency", {}), "base", 0.2))
	var damage := _get_pitcher_projectile_damage(stats)
	var radius := _skill_stat(stats.get("range", {}), "base", 30.0)
	var turret := Node3D.new()
	turret.name = "RoboPitcher"
	get_tree().current_scene.add_child(turret)
	turret.global_position = global_position + (-global_transform.basis.z) * 1.8
	var base := MeshInstance3D.new()
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.42
	base_mesh.bottom_radius = 0.5
	base_mesh.height = 0.75
	base.mesh = base_mesh
	base.position.y = 0.38
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.18, 0.25, 0.32)
	base.material_override = base_mat
	turret.add_child(base)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.32
	head_mesh.height = 0.55
	head.mesh = head_mesh
	head.position.y = 0.95
	head.material_override = base_mat
	turret.add_child(head)
	_run_avatar_skill_state("BaseballRobot", Callable(), Callable(self, "_run_pitcher").bind(turret, duration, frequency, damage, radius))

func _get_pitcher_projectile_damage(stats: Dictionary) -> float:
	var duration := maxf(0.01, _skill_stat(stats.get("lifetime", {}), "base", 12.0))
	var frequency := maxf(0.1, _skill_stat(stats.get("frequency", {}), "base", 0.2))
	var total_damage := _skill_stat(stats.get("damage", {}), "base", 60.0)
	return total_damage / duration * frequency

func _run_pitcher(turret: Node3D, duration: float, frequency: float, damage: float, radius: float) -> void:
	var elapsed := 0.0
	var fire_timer := 0.0
	var target_refresh_timer := 0.0
	var target_enemy: Node3D
	while elapsed < duration and is_instance_valid(turret) and is_inside_tree():
		var step := minf(0.05, duration - elapsed)
		target_refresh_timer += step
		if target_refresh_timer >= 0.1:
			target_refresh_timer = 0.0
			if not is_instance_valid(target_enemy) or target_enemy.is_dead or target_enemy.is_charmed:
				target_enemy = _find_pitcher_target(turret)
		if is_instance_valid(target_enemy):
			var distance := turret.global_position.distance_to(target_enemy.global_position)
			if distance <= radius and not _pitcher_target_is_blocked(turret, target_enemy) and fire_timer <= 0.0:
				var origin := turret.global_position + Vector3.UP * 1.2
				var destination := target_enemy.global_position + Vector3.UP * 0.85
				var projectile = BaseballProjectileScript.new()
				get_tree().current_scene.add_child(projectile)
				projectile.call("setup", origin, (destination - origin).normalized(), 35.0, 5.0, damage, turret, self)
				fire_timer = frequency
		fire_timer = maxf(0.0, fire_timer - step)
		await get_tree().create_timer(step).timeout
		elapsed += step
	if is_instance_valid(turret):
		turret.queue_free()

func _find_pitcher_target(turret: Node3D) -> Node3D:
	var nearest: Node3D
	var best_distance := INF
	for enemy in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(enemy) or enemy.is_dead:
			continue
		var distance := turret.global_position.distance_to(enemy.global_position)
		if distance < best_distance and not _pitcher_target_is_blocked(turret, enemy):
			best_distance = distance
			nearest = enemy
	return nearest

func _pitcher_target_is_blocked(turret: Node3D, enemy: Node3D) -> bool:
	var from := turret.global_position + Vector3.UP * 1.0
	var to := enemy.global_position + Vector3.UP * 0.8
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	var excluded: Array[RID] = []
	if turret is CollisionObject3D:
		excluded.append((turret as CollisionObject3D).get_rid())
	query.exclude = excluded
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.get("collider") != enemy

func _deploy_scarecrow(stats: Dictionary) -> void:
	var health_value := _skill_stat(stats.get("hp", {}), "base", 300.0)
	var taunt_interval := _skill_stat(stats.get("frequency", {}), "base", 5.0)
	var taunt_radius := _skill_stat(stats.get("range", {}), "base", 10.0)
	var explosion_damage := _skill_stat(stats.get("damage", {}), "base", 30.0)
	var decoy_script = load("res://scripts/skill_decoy.gd")
	var decoy = decoy_script.new()
	get_tree().current_scene.add_child(decoy)
	decoy.global_position = global_position + (-global_transform.basis.z) * 4.0
	decoy.setup(health_value, taunt_radius, taunt_interval, explosion_damage, 5.0)
	decoy.activate()

func _charm_aimed_zombies() -> void:
	if camera == null or get_world_3d() == null:
		return
	var allowed_types := AvatarCatalogScript.get_enchantable_enemy_types(skill_level)
	var ray_origin := camera.global_position
	var ray_direction := -camera.global_transform.basis.z.normalized()
	var candidates: Array[Dictionary] = []
	for enemy in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(enemy) or enemy.is_dead or enemy.is_charmed:
			continue
		if str(enemy.get("enemy_type")) not in allowed_types:
			continue
		var target_point: Vector3 = enemy.global_position + Vector3.UP * 0.85
		var offset := target_point - ray_origin
		var depth := offset.dot(ray_direction)
		if depth <= 0.0 or depth > 1000.0:
			continue
		var lateral_distance := (offset - ray_direction * depth).length()
		if lateral_distance > 0.7:
			continue
		candidates.append({"enemy": enemy, "depth": depth})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("depth", INF)) < float(b.get("depth", INF))
	)
	var charmed_count := 0
	for candidate in candidates:
		var enemy: Node3D = candidate.get("enemy")
		if is_instance_valid(enemy):
			enemy.call("charm_permanently")
			charmed_count += 1
			if charmed_count >= 2:
				break

func _damage_enemies_in_radius(center: Vector3, radius: float, damage: float) -> void:
	var center_centroid := center + Vector3.UP * 0.9
	for enemy in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(enemy) or enemy.is_dead:
			continue
		var enemy_centroid: Vector3 = enemy.global_position + Vector3.UP * 0.9
		if center_centroid.distance_to(enemy_centroid) < radius:
			if enemy is ZombieEnemy:
				enemy.take_damage(damage, true, self)
			else:
				enemy.take_damage(damage)
