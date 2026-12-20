extends CharacterBody3D
class_name ZombieEnemy

signal died(reward: int, counts_as_player_kill: bool)
signal boss_death_half
signal boss_death_finished(enemy_type: String)
signal summon_minions_requested(minion_type: String, count: int, origin: Vector3)
signal miantuan_projectiles_requested(source_boss: Node3D, origin: Vector3, directions: Array, speed: float, lifetime: float, freeze_duration: float)
signal haoke_projectile_requested(origin: Vector3, target_position: Vector3, damage: float, source_boss: Node3D)
signal shark_missile_requested(origin: Vector3, target: Node3D, damage: float, source_boss: Node3D)
signal halloween_projectiles_requested(origin: Vector3, directions: Array, speed: float, lifetime: float, damage: float, source_boss: Node3D)
signal enemy_ballistic_projectile_requested(origin: Vector3, initial_velocity: Vector3, damage: float, blast_radius: float, source_enemy: Node3D)

const BASE_HP := 55.0
const BASE_DAMAGE := 9.0
const ClownVisualScript = preload("res://scripts/clown_visual.gd")

@export var enemy_type := "Zombie"
@export var max_health := BASE_HP
@export var move_speed := 2.8
@export var attack_damage := BASE_DAMAGE
@export var attack_range := 1.2
@export var view_range := 20.0
@export var attack_interval := 1.6
@export var reward_value := 8
@export var explode_range := 3.0

var health := BASE_HP
var target: Node3D
var _hatred_set: Dictionary = {}
var attack_timer := 0.0
var gravity := 18.0
var is_dead := false
var _death_cleanup_timer := 0.0
var _boss_death_elapsed := 0.0
var _boss_death_half_reached := false
var _boss_death_finished := false
var is_boss := false
var attack_priority := "Hostage"
var _target_refresh_timer := 0.0
var _navigation_agent: NavigationAgent3D
var _navigation_target: Node3D
var _navigation_refresh_timer := 0.0
var _boss_summon_cooldown := 0.0
var _boss_summon_animation_active := false
var _boss_summon_animation_elapsed := 0.0
var _boss_summon_event_fired := false
var _boss_miantuan_throw_pending := false
var _boss_miantuan_throw_timer := 0.0
var _configured := false
var _boss_phase_triggered := false
var _simple_half_hp_elapsed := 0.0
var _simple_half_hp_completed := false
var _boss_skill_timer := 0.0
var _boss_rush_timer := 0.0
var _boss_rushing := false
var _boss_rush_direction := Vector3.ZERO
var _boss_rush_target_position := Vector3.ZERO
var _boss_rush_speed_ratio := 3.2
var _boss_rush_damage_ratio := 1.8
var _boss_rush_hit_radius := 3.5
var _haoke_summon_cooldown := 0.0
var _haoke_summon_active := false
var _haoke_summon_elapsed := 0.0
var _haoke_summon_event_fired := false
var _haoke_tank_cooldown := 0.0
var _haoke_tank_active := false
var _haoke_tank_elapsed := 0.0
var _haoke_tank_direction := Vector3.ZERO
var _haoke_tank_target_position := Vector3.ZERO
var _haoke_tank_hit := false
var _shark_missile_cooldown := 0.0
var _shark_missile_active := false
var _shark_missile_elapsed := 0.0
var _shark_missile_event_fired := false
var _shark_dive_cooldown := 0.0
var _shark_dive_active := false
var _shark_dive_elapsed := 0.0
var _shark_rush_rest_timer := 0.0
var _boss_wind_timer := 0.0
var _wrestler_skill := ""
var _wrestler_skill_elapsed := 0.0
var _wrestler_skill_tick := 0.0
var _wrestler_wind_cooldown := 0.0
var _wrestler_bellow_cooldown := 0.0
var _wrestler_rush_cooldown := 0.0
var _wrestler_rush_stage := 0
var _wrestler_rush_elapsed := 0.0
var _wrestler_rush_recovery_elapsed := 0.0
var _wrestler_rush_hit_targets: Dictionary = {}
var _wrestler_rush_jump_target := Vector3.ZERO
var _wrestler_rush_jump_velocity := Vector3.ZERO
var _wrestler_rush_jump_duration := 0.0
var _wrestler_half_hp_elapsed := 0.0
var _wrestler_half_hp_completed := false
var _halloween_windsword_cooldown := 0.0
var _halloween_windsword_active := false
var _halloween_windsword_elapsed := 0.0
var _halloween_windsword_event_fired := false
var _halloween_half_hp_elapsed := 0.0
var _halloween_half_hp_completed := false
var _halloween_minion_lifetime := 0.0
var _crow_rush_speed := 20.0
var _crow_rush_cooldown := 0.0
var _crow_rush_active := false
var _crow_rush_elapsed := 0.0
var _crow_rush_duration := 0.0
var _crow_rush_hit_targets: Dictionary = {}
var _clown_special_range := 10.0
var _clown_special_mode := false
var _clown_visual
var _clown_attack_animation_locked := false
var _clown_attack_animation: StringName = &""
var _clown_is_firing := false
var _nurse_skill_stage := 0
var _nurse_skill_elapsed := 0.0
var _fatcook_combo_cooldown := 0.0
var _fatcook_combo_stage := 0
var _fatcook_combo_elapsed := 0.0
var _fatcook_combo_total := 0.0
var _fatcook_miantuan_cooldown := 0.0
var _fatcook_miantuan_active := false
var _fatcook_miantuan_elapsed := 0.0
var _fatcook_miantuan_fired := false
var _fatcook_half_hp_elapsed := 0.0
var _fatcook_half_hp_completed := false
var _boss_config_extra: Dictionary = {}
var _freeze_timer := 0.0
var _pre_freeze_speed := 0.0
var _injured_timer := 0.0
var _melee_attack_state_timer := 0.0
var _melee_hit_timer := 0.0
var _melee_voice_timer := 0.0
var _melee_hit_pending := false
var _melee_voice_pending := false
var _freeze_shell: MeshInstance3D
var _freeze_break_particles: GPUParticles3D
var _body_material: StandardMaterial3D
var _enemy_voice_player: AudioStreamPlayer3D
var _enemy_hit_audio_player: AudioStreamPlayer3D
var _status_audio_player: AudioStreamPlayer3D
var _status_audio_cache: Dictionary = {}
var _enemy_voice_cooldown := 0.0
var _enemy_voice_cache: Dictionary = {}
var is_charmed := false
var charm_timer := 0.0
var taunt_timer := 0.0
var permanent_taunt_active := false
var permanent_taunt_target: Node3D
var _original_target: Node3D

func setup(type_name: String, config: Dictionary, standard_hp: float, standard_dps: float, standard_reward: float = 10.0, boss: bool = false) -> void:
	enemy_type = type_name
	max_health = maxf(1.0, standard_hp * float(config.get("hp_ratio", 1.0)))
	health = max_health
	move_speed = float(config.get("move_speed", 2.8))
	attack_damage = standard_dps * float(config.get("damage_ratio", 1.0))
	attack_range = float(config.get("attack_range", 1.2))
	view_range = float(config.get("view_range", 20.0))
	attack_interval = maxf(0.25, float(config.get("attack_frequency", 1.6)))
	attack_priority = str(config.get("attack_priority", "Hostage"))
	reward_value = int(standard_reward * float(config.get("reward_ratio", 1.0)))
	is_boss = boss
	_boss_config_extra = config.get("extra", {}).duplicate(true)
	var extra: Dictionary = config.get("extra", {})
	if enemy_type in ["HalloweenSub", "HalloweenSub_E"]:
		_halloween_minion_lifetime = float(extra.get("LifeTime", 20.0))
		_halloween_windsword_cooldown = randf_range(0.0, float(extra.get("WindSwordCDTime", 8.0)))
	if enemy_type == "Crow":
		_crow_rush_speed = float(extra.get("rushSpeed", 20.0))
	if enemy_type in ["FatCook", "FatCook_E"]:
		attack_interval = float(extra.get("CDNormalAttack", attack_interval))
		attack_timer = attack_interval
		_fatcook_combo_cooldown = float(extra.get("CDComboAttack", 8.0))
		_fatcook_miantuan_cooldown = float(extra.get("CDMiantuan", 12.0))
		_boss_summon_cooldown = float(extra.get("CDMiantuan", 12.0))
	if enemy_type.begins_with("Zombie"):
		_apply_random_run_speed_variant(randi_range(0, 99))
	if enemy_type.begins_with("Boomer") and randi_range(0, 99) % 2 == 1:
		move_speed *= float(extra.get("speedUpRatio", 1.0))
	explode_range = float(extra.get("explodeRange", 3.0))
	if enemy_type.begins_with("Clown"):
		_clown_special_range = float(extra.get("specailAttackRange", 10.0))
	_configured = true

func _apply_random_run_speed_variant(random_roll: int) -> void:
	# ZombieController selects two speed-up run animations out of five.
	if enemy_type.begins_with("Zombie") and random_roll % 5 >= 3:
		move_speed *= float(_boss_config_extra.get("speedUpRatio", 1.0))

func _ready() -> void:
	if not _configured:
		health = max_health
	_navigation_agent = NavigationAgent3D.new()
	_navigation_agent.name = "NavigationAgent"
	_navigation_agent.radius = 0.42
	_navigation_agent.height = 1.75
	_navigation_agent.path_desired_distance = 0.35
	_navigation_agent.target_desired_distance = 0.5
	_navigation_agent.path_max_distance = 1.5
	_navigation_agent.avoidance_enabled = false
	add_child(_navigation_agent)
	_build_body()
	_enemy_voice_player = AudioStreamPlayer3D.new()
	_enemy_voice_player.name = "EnemyVoice"
	_enemy_voice_player.max_distance = 55.0
	_enemy_voice_player.unit_size = 4.0
	add_child(_enemy_voice_player)
	_enemy_hit_audio_player = AudioStreamPlayer3D.new()
	_enemy_hit_audio_player.name = "EnemyHitAudio"
	_enemy_hit_audio_player.max_distance = 40.0
	_enemy_hit_audio_player.unit_size = 3.5
	add_child(_enemy_hit_audio_player)
	_status_audio_player = AudioStreamPlayer3D.new()
	_status_audio_player.name = "EnemyStatusAudio"
	_status_audio_player.max_distance = 45.0
	_status_audio_player.unit_size = 4.0
	add_child(_status_audio_player)

func _build_body() -> void:
	collision_layer = 1
	collision_mask = 1
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 1.75
	collider.shape = capsule
	collider.position.y = 0.88
	add_child(collider)

	if enemy_type == "Clown":
		_build_clown_visual()
		_build_freeze_visuals()
		return

	var visual := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.4
	mesh.height = 1.7
	visual.mesh = mesh
	visual.position.y = 0.88
	_body_material = StandardMaterial3D.new()
	_body_material.albedo_color = Color(0.72, 0.24, 0.12) if is_boss else _body_color()
	_body_material.roughness = 0.95
	visual.material_override = _body_material
	if is_boss:
		visual.scale = Vector3(1.65, 1.55, 1.65)
	add_child(visual)
	_build_freeze_visuals()

	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.25
	head_mesh.height = 0.5
	head.mesh = head_mesh
	head.position = Vector3(0, 1.82, 0)
	head.material_override = _body_material
	add_child(head)

func _body_color() -> Color:
	if is_charmed:
		return Color(0.25, 0.85, 0.55)
	if enemy_type.begins_with("Nurse"):
		return Color(0.72, 0.78, 0.68)
	if enemy_type.begins_with("Boomer"):
		return Color(0.65, 0.34, 0.18)
	if enemy_type == "Clown":
		return Color.WHITE
	if enemy_type.begins_with("Clown"):
		return Color(0.62, 0.25, 0.32)
	if enemy_type.ends_with("_E"):
		return Color(0.48, 0.23, 0.2)
	if enemy_type in ["FatCook", "Haoke_A", "Haoke_B", "Wrestler", "Shark"]:
		return Color(0.38, 0.28, 0.22)
	return Color(0.35, 0.48, 0.28)

func _build_clown_visual() -> void:
	var visual = ClownVisualScript.new()
	visual.name = "ClownVisual"
	add_child(visual)
	_clown_visual = visual
	_body_material = visual.get_body_material()
	visual.animation_event.connect(_on_clown_animation_event)
	visual.animation_finished.connect(_on_clown_animation_finished)


func _build_freeze_visuals() -> void:
	_freeze_shell = MeshInstance3D.new()
	_freeze_shell.name = "FreezeIceShell"
	var shell_mesh := CapsuleMesh.new()
	shell_mesh.radius = 0.49
	shell_mesh.height = 1.92
	_freeze_shell.mesh = shell_mesh
	_freeze_shell.position.y = 0.9
	_freeze_shell.scale = Vector3(1.15, 1.08, 1.15)
	var shell_material := StandardMaterial3D.new()
	shell_material.albedo_color = Color(0.55, 0.86, 1.0, 0.32)
	shell_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shell_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	shell_material.roughness = 0.2
	shell_material.metallic = 0.12
	_freeze_shell.material_override = shell_material
	_freeze_shell.visible = false
	add_child(_freeze_shell)

	_freeze_break_particles = GPUParticles3D.new()
	_freeze_break_particles.name = "FreezeIceBreak"
	_freeze_break_particles.position.y = 0.9
	_freeze_break_particles.amount = 18
	_freeze_break_particles.lifetime = 0.55
	_freeze_break_particles.one_shot = true
	_freeze_break_particles.explosiveness = 0.95
	_freeze_break_particles.emitting = false
	var particle_process := ParticleProcessMaterial.new()
	particle_process.direction = Vector3.UP
	particle_process.spread = 180.0
	particle_process.initial_velocity_min = 1.2
	particle_process.initial_velocity_max = 3.8
	particle_process.gravity = Vector3(0.0, -3.5, 0.0)
	particle_process.scale_min = 0.07
	particle_process.scale_max = 0.16
	_freeze_break_particles.process_material = particle_process
	var shard_mesh := SphereMesh.new()
	shard_mesh.radius = 0.07
	shard_mesh.height = 0.14
	var shard_material := StandardMaterial3D.new()
	shard_material.albedo_color = Color(0.58, 0.88, 1.0, 0.9)
	shard_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shard_mesh.material = shard_material
	_freeze_break_particles.draw_pass_1 = shard_mesh
	add_child(_freeze_break_particles)

func _play_status_sound(clip_name: String) -> void:
	if not is_instance_valid(_status_audio_player):
		return
	var stream: AudioStream = _status_audio_cache.get(clip_name)
	if stream == null:
		var path := "res://assets/unity_import/Assets/AudioClip/%s" % clip_name
		if not ResourceLoader.exists(path):
			return
		stream = load(path) as AudioStream
		if stream == null:
			return
		_status_audio_cache[clip_name] = stream
	_status_audio_player.stream = stream
	_status_audio_player.play()

func apply_freeze(duration: float) -> void:
	if duration <= 0.0 or is_dead:
		return
	_injured_timer = 0.0
	_melee_attack_state_timer = 0.0
	_melee_hit_pending = false
	_melee_voice_pending = false
	var entering_frozen_state := _freeze_timer <= 0.0
	if entering_frozen_state:
		_pre_freeze_speed = move_speed
		_play_status_sound("Weap_freeze_hit01.wav")
	_freeze_timer = maxf(_freeze_timer, duration)
	move_speed = 0.0
	if is_instance_valid(_freeze_shell):
		_freeze_shell.visible = true
	if is_instance_valid(_body_material):
		_body_material.albedo_color = Color(0.35, 0.78, 0.95)
		_body_material.emission_enabled = true
		_body_material.emission = Color(0.12, 0.55, 0.9)

func _exit_frozen_state() -> void:
	move_speed = _pre_freeze_speed
	_pre_freeze_speed = 0.0
	_freeze_timer = 0.0
	if is_instance_valid(_freeze_shell):
		_freeze_shell.visible = false
	if is_instance_valid(_freeze_break_particles):
		_freeze_break_particles.restart()
	if is_instance_valid(_body_material):
		_body_material.albedo_color = Color(0.72, 0.24, 0.12) if is_boss else _body_color()
		_body_material.emission_enabled = false

func _update_freeze(delta: float) -> bool:
	if _freeze_timer <= 0.0:
		return false
	_freeze_timer = maxf(0.0, _freeze_timer - delta)
	if _freeze_timer <= 0.0:
		_exit_frozen_state()
		return false
	velocity = Vector3.ZERO
	return true

func _physics_process(delta: float) -> void:
	_enemy_voice_cooldown = maxf(0.0, _enemy_voice_cooldown - delta)
	if is_dead:
		if is_boss and not _boss_death_finished:
			# Unity EnemyDeadState raises OnBossDeadHalf at 30% and OnBossDeadEnd at 100%.
			# The default Death01 clip is one second long.
			_boss_death_elapsed += delta
			if not _boss_death_half_reached and _boss_death_elapsed >= 0.3:
				_boss_death_half_reached = true
				boss_death_half.emit()
			if _boss_death_elapsed >= 1.0:
				_boss_death_finished = true
				boss_death_finished.emit(enemy_type)
		_death_cleanup_timer = maxf(0.0, _death_cleanup_timer - delta)
		if _death_cleanup_timer <= 0.0:
			queue_free()
		return
	if _halloween_minion_lifetime > 0.0:
		_halloween_minion_lifetime = maxf(0.0, _halloween_minion_lifetime - delta)
		if _halloween_minion_lifetime <= 0.0:
			is_dead = true
			died.emit(0, false)
			queue_free()
			return
	if charm_timer > 0.0:
		charm_timer = maxf(0.0, charm_timer - delta)
		if charm_timer <= 0.0:
			is_charmed = false
			target = _original_target
			_original_target = null
			if is_instance_valid(_body_material):
				_body_material.albedo_color = Color(0.72, 0.24, 0.12) if is_boss else _body_color()
	if permanent_taunt_active:
		if is_instance_valid(permanent_taunt_target):
			target = permanent_taunt_target
		else:
			permanent_taunt_active = false
			permanent_taunt_target = null
			target = _original_target if is_instance_valid(_original_target) else get_tree().get_first_node_in_group("player")
			_original_target = null
	if taunt_timer > 0.0:
		taunt_timer = maxf(0.0, taunt_timer - delta)
		if taunt_timer <= 0.0 and not permanent_taunt_active:
			target = _original_target if is_instance_valid(_original_target) else get_tree().get_first_node_in_group("player")
			_original_target = null
	# Source boss Dologic ticks skill cooldowns even while the boss is idle, frozen, or in its half-HP animation.
	if is_boss:
		_tick_boss_cooldowns(delta)
	# Unity's Damage01 clip is one second; EnemyInjuredState exits at 90% playback.
	if _injured_timer > 0.0:
		_injured_timer = maxf(0.0, _injured_timer - delta)
		velocity = Vector3.ZERO
		if _injured_timer > 0.0:
			move_and_slide()
			return
	_refresh_target_if_needed(delta)
	# Unity's FROZEN_STATE runs its own timer even when no target remains.
	if _update_freeze(delta):
		move_and_slide()
		return
	if _melee_attack_state_timer > 0.0:
		_update_zombie_melee_attack_state(delta)
		if _melee_attack_state_timer > 0.0:
			if not is_on_floor():
				velocity.y -= gravity * delta
			move_and_slide()
			return
	if not is_instance_valid(target):
		return
	if enemy_type in ["HalloweenSub", "HalloweenSub_E"]:
		var halloween_sub_distance := global_position.distance_to(target.global_position)
		if _update_halloween_sub_windsword(delta, halloween_sub_distance):
			move_and_slide()
			return
	if enemy_type == "Crow":
		_crow_rush_cooldown = maxf(0.0, _crow_rush_cooldown - delta)
		if _update_crow_rush(delta):
			move_and_slide()
			return
		var crow_target_point := target.global_position + Vector3.UP
		if _crow_rush_cooldown <= 0.0 and global_position.distance_to(crow_target_point) > attack_range and _has_clear_target_line():
			_start_crow_rush()
			_update_crow_rush(delta)
			move_and_slide()
			return
	if enemy_type in ["FatCook", "FatCook_E"] and _update_fatcook_combo(delta, global_position.distance_to(target.global_position)):
		move_and_slide()
		return
	if enemy_type.begins_with("Nurse") and _nurse_skill_stage > 0 and _update_nurse_skill(delta):
		move_and_slide()
		return
	attack_timer = maxf(0.0, attack_timer - delta)
	if is_boss:
		if enemy_type in ["Wrestler", "Wrestler_E"] and _update_wrestler_special(delta):
			move_and_slide()
			return
		if enemy_type in ["Haoke_A", "Haoke_B", "Shark", "Shark_E"] and _update_simple_boss_half_hp(delta):
			move_and_slide()
			return
		var boss_target_distance := global_position.distance_to(target.global_position)
		if enemy_type in ["Halloween", "Halloween_E"] and _update_halloween_special(delta, boss_target_distance):
			move_and_slide()
			return
		if enemy_type in ["FatCook", "FatCook_E"] and _update_boss_animation_events(delta, boss_target_distance):
			velocity.x = 0.0
			velocity.z = 0.0
			move_and_slide()
			return
		_boss_rush_timer = maxf(0.0, _boss_rush_timer - delta)
		if _boss_rushing:
			var rush_offset := _boss_rush_target_position - global_position
			rush_offset.y = 0.0
			var rush_reached := rush_offset.length_squared() < 1.0
			if _boss_rush_timer <= 0.0 or rush_reached:
				_boss_rushing = false
				velocity.x = 0.0
				velocity.z = 0.0
				attack_timer = attack_interval
				if enemy_type in ["Shark", "Shark_E"]:
					_damage_shark_targets(_boss_rush_hit_radius, attack_damage * _boss_rush_damage_ratio)
					_shark_rush_rest_timer = float(_boss_config_extra.get("rushRestTime", 2.0))
				elif is_instance_valid(target) and global_position.distance_to(target.global_position) <= _boss_rush_hit_radius and target.has_method("take_damage"):
					_damage_target(attack_damage * _boss_rush_damage_ratio)
			else:
				var rush_direction := rush_offset.normalized()
				if is_instance_valid(_navigation_agent) and _navigation_agent.is_navigation_finished() == false:
					var next_rush_point := _navigation_agent.get_next_path_position()
					var path_direction := next_rush_point - global_position
					path_direction.y = 0.0
					if path_direction.length_squared() > 0.001:
						rush_direction = path_direction.normalized()
				velocity.x = rush_direction.x * move_speed * _boss_rush_speed_ratio
				velocity.z = rush_direction.z * move_speed * _boss_rush_speed_ratio
			move_and_slide()
			return
		if enemy_type in ["Haoke_A", "Haoke_B"]:
			var haoke_distance := global_position.distance_to(target.global_position)
			var rush_range := float(_boss_config_extra.get("rushRange", 10.0))
			if not _haoke_summon_active and not _haoke_tank_active and _boss_skill_timer <= 0.0 and health <= max_health * 0.5 and haoke_distance <= rush_range and haoke_distance > attack_range and _has_clear_target_line():
				_start_boss_rush(target.global_position - global_position, float(_boss_config_extra.get("rushSpeedRatio", 5.0)), 2.0, float(_boss_config_extra.get("rushCDTime", 8.0)), float(_boss_config_extra.get("rushDmgRatio", 1.0)))
				move_and_slide()
				return
		if enemy_type in ["Haoke_A", "Haoke_B"] and _update_haoke_summon(delta):
			velocity.x = 0.0
			velocity.z = 0.0
			move_and_slide()
			return
		if enemy_type in ["Haoke_A", "Haoke_B"] and _update_haoke_tank(delta):
			move_and_slide()
			return
		if enemy_type in ["Shark", "Shark_E"] and _update_shark_special(delta):
			move_and_slide()
			return
		if enemy_type in ["Shark", "Shark_E"] and _boss_skill_timer <= 0.0:
			var shark_distance := global_position.distance_to(target.global_position)
			var shark_rush_range := float(_boss_config_extra.get("rushRange", 10.0))
			var shark_rush_min := float(_boss_config_extra.get("rushRangeMin", 0.0))
			if shark_distance <= shark_rush_range and shark_distance >= shark_rush_min and _has_clear_target_line():
				_start_boss_rush(target.global_position - global_position, float(_boss_config_extra.get("rushSpeedRatio", 2.5)), 2.0, float(_boss_config_extra.get("rushCDTime", 8.0)), float(_boss_config_extra.get("rushDmgRatio", 1.0)), 3.0)
				move_and_slide()
				return
	if not is_on_floor():
		velocity.y -= gravity * delta
	var offset := target.global_position - global_position
	offset.y = 0.0
	var distance := offset.length()
	if enemy_type == "Clown" and not _clown_attack_animation_locked:
		var special_stance := _clown_special_mode and distance > attack_range and distance <= _clown_special_range
		_set_clown_locomotion_animation(distance > attack_range and distance <= view_range and not special_stance)
	# Unity clears Clown's alternating special-attack flag whenever its target
	# leaves special_attack_range, including targets beyond the general view range.
	if enemy_type.begins_with("Clown") and distance > _clown_special_range:
		_clown_special_mode = false
	if distance > view_range:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * 4.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * 4.0 * delta)
	elif enemy_type.begins_with("Clown") and _clown_special_mode and distance > attack_range and distance <= _clown_special_range:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * 5.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * 5.0 * delta)
		_face_target()
		if attack_timer <= 0.0:
			if enemy_type == "Clown":
				_start_clown_attack("Attack01")
			else:
				_ranged_attack()
	elif enemy_type.begins_with("Nurse") and distance <= attack_range:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * 5.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * 5.0 * delta)
		_face_target()
		if attack_timer <= 0.0:
			if randi_range(0, 99) >= 80:
				_start_nurse_skill()
			else:
				_ranged_attack()
	elif _is_ranged_type() and distance <= attack_range:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * 5.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * 5.0 * delta)
		_face_target()
		if attack_timer <= 0.0:
			_ranged_attack()
	else:
		if distance > attack_range:
			var navigation_direction := _get_navigation_direction(delta)
			var direction := navigation_direction if navigation_direction.length_squared() > 0.01 else _avoid_obstacles(offset.normalized())
			velocity.x = direction.x * move_speed
			velocity.z = direction.z * move_speed
			if distance > 0.05:
				_face_target()
		else:
			velocity.x = move_toward(velocity.x, 0.0, move_speed * 5.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, move_speed * 5.0 * delta)
			if attack_timer <= 0.0:
				if enemy_type == "Clown":
					_start_clown_attack("Attack02")
				elif _uses_timed_zombie_melee():
					_start_zombie_melee_attack()
				else:
					_melee_attack()
	move_and_slide()

func _get_navigation_direction(delta: float) -> Vector3:
	if not is_instance_valid(_navigation_agent) or not is_instance_valid(target):
		return Vector3.ZERO
	if _navigation_target != target:
		_navigation_target = target
		_navigation_refresh_timer = 0.0
	_navigation_refresh_timer -= delta
	if _navigation_refresh_timer <= 0.0:
		_navigation_agent.target_position = target.global_position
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

func _start_crow_rush() -> void:
	var rush_target := target.global_position + Vector3.UP
	var displacement := rush_target - global_position
	_crow_rush_duration = displacement.length() / maxf(0.1, _crow_rush_speed)
	_crow_rush_elapsed = 0.0
	_crow_rush_active = true
	_crow_rush_hit_targets.clear()

func _update_fatcook_combo(delta: float, target_distance: float) -> bool:
	_fatcook_combo_cooldown = maxf(0.0, _fatcook_combo_cooldown - delta)
	_fatcook_miantuan_cooldown = maxf(0.0, _fatcook_miantuan_cooldown - delta)
	if _fatcook_miantuan_active:
		_fatcook_miantuan_elapsed += delta
		velocity = Vector3.ZERO
		_face_target()
		if not _fatcook_miantuan_fired and _fatcook_miantuan_elapsed >= 1.4:
			_fatcook_miantuan_fired = true
			_emit_fatcook_miantuan_projectiles()
		if _fatcook_miantuan_elapsed + 0.0001 >= 3.1667:
			_fatcook_miantuan_active = false
			_fatcook_miantuan_elapsed = 0.0
			attack_timer = 0.0
		return true
	if _fatcook_combo_stage > 0:
		_face_target()
		if _fatcook_combo_stage == 1:
			# Skill01_01 focus animation; Unity transitions at 90 percent.
			_fatcook_combo_elapsed += delta
			velocity = Vector3.ZERO
			if _fatcook_combo_elapsed >= 0.99:
				_fatcook_combo_stage = 2
				_fatcook_combo_elapsed = 0.0
		elif _fatcook_combo_stage == 2:
			_fatcook_combo_elapsed += delta
			_fatcook_combo_total += delta
			var previous := _fatcook_combo_elapsed - delta
			var current := _fatcook_combo_elapsed
			var cycle_length := 1.4
			var first_cycle := int(floor(previous / cycle_length))
			var last_cycle := int(floor(current / cycle_length))
			for cycle in range(first_cycle, last_cycle + 1):
				for event_time in [float(cycle) * cycle_length + 0.2, float(cycle) * cycle_length + 0.8333333]:
					if previous + 0.0001 < event_time and current + 0.0001 >= event_time and is_instance_valid(target) and global_position.distance_to(target.global_position) <= 3.5:
						_damage_target(attack_damage * float(_boss_config_extra.get("damageRatioCombo", 0.6)))
			var combo_time := float(_boss_config_extra.get("comboAttackTime", 4.0))
			if _fatcook_combo_total >= combo_time:
				_fatcook_combo_stage = 3
				_fatcook_combo_elapsed = 0.0
				velocity = Vector3.ZERO
			else:
				var toward := target.global_position - global_position
				toward.y = 0.0
				if toward.length_squared() > 0.01:
					var direction := toward.normalized()
					velocity.x = direction.x * move_speed
					velocity.z = direction.z * move_speed
		elif _fatcook_combo_stage == 3:
			# Skill01_03 end animation; source exits at 90 percent.
			_fatcook_combo_elapsed += delta
			velocity = Vector3.ZERO
			if _fatcook_combo_elapsed >= 2.13:
				_fatcook_combo_stage = 4
				_fatcook_combo_elapsed = 0.0
		elif _fatcook_combo_stage == 4:
			_fatcook_combo_elapsed += delta
			velocity = Vector3.ZERO
			if _fatcook_combo_elapsed >= float(_boss_config_extra.get("comboRestTime", 3.0)):
				_fatcook_combo_stage = 0
				_fatcook_combo_elapsed = 0.0
				_fatcook_combo_total = 0.0
				attack_timer = 0.0
		return true
	if _boss_phase_triggered and not _fatcook_half_hp_completed:
		_fatcook_half_hp_elapsed += delta
		velocity = Vector3.ZERO
		if _fatcook_half_hp_elapsed >= 1.0:
			_fatcook_half_hp_completed = true
		return true
	var combo_range := float(_boss_config_extra.get("comboViewRange", 10.0))
	var miantuan_range := float(_boss_config_extra.get("miantuanViewRange", 12.0))
	if not _boss_phase_triggered and _fatcook_miantuan_cooldown <= 0.0 and target_distance > combo_range and target_distance <= miantuan_range:
		_fatcook_miantuan_active = true
		_fatcook_miantuan_elapsed = 0.0
		_fatcook_miantuan_fired = false
		_fatcook_miantuan_cooldown = float(_boss_config_extra.get("CDMiantuan", 12.0))
		velocity = Vector3.ZERO
		return true
	if _fatcook_combo_cooldown <= 0.0 and target_distance > attack_range and target_distance <= combo_range:
		_fatcook_combo_stage = 1
		_fatcook_combo_elapsed = 0.0
		_fatcook_combo_total = 0.0
		_fatcook_combo_cooldown = float(_boss_config_extra.get("CDComboAttack", 8.0))
		velocity = Vector3.ZERO
		return true
	return false

func _update_crow_rush(delta: float) -> bool:
	if not _crow_rush_active:
		return false
	if not is_instance_valid(target) or not _has_clear_target_line():
		_crow_rush_active = false
		_crow_rush_cooldown = 2.0
		velocity = Vector3.ZERO
		return true
	_crow_rush_elapsed += delta
	var rush_target := target.global_position + Vector3.UP
	var displacement := rush_target - global_position
	if displacement.length_squared() > 0.001:
		velocity = displacement.normalized() * _crow_rush_speed
	var hit_center := global_position + Vector3.UP * 1.2
	for group_name in ["player", "npcs"]:
		for candidate in get_tree().get_nodes_in_group(group_name):
			if not (candidate is Node3D) or not candidate.has_method("take_damage"):
				continue
			var instance_id := candidate.get_instance_id()
			if _crow_rush_hit_targets.has(instance_id):
				continue
			var candidate_center: Vector3 = candidate.global_position + Vector3.UP * 1.0
			if hit_center.distance_to(candidate_center) <= 1.5:
				_crow_rush_hit_targets[instance_id] = true
				candidate.take_damage(attack_damage)
	if _crow_rush_elapsed >= _crow_rush_duration:
		_crow_rush_active = false
		_crow_rush_cooldown = 2.0
		velocity = Vector3.ZERO
		attack_timer = 0.0
	return true

func _update_halloween_sub_windsword(delta: float, target_distance: float) -> bool:
	_halloween_windsword_cooldown = maxf(0.0, _halloween_windsword_cooldown - delta)
	if _halloween_windsword_active:
		_halloween_windsword_elapsed += delta
		velocity = Vector3.ZERO
		_face_target()
		if not _halloween_windsword_event_fired and _halloween_windsword_elapsed >= 3.1:
			_halloween_windsword_event_fired = true
			var forward := -global_transform.basis.z
			var directions: Array = [
				forward.rotated(Vector3.UP, deg_to_rad(25.0)).normalized(),
				forward.normalized(),
				forward.rotated(Vector3.UP, deg_to_rad(-25.0)).normalized()
			]
			var projectile_speed := float(_boss_config_extra.get("WindSwordSpeed", 8.0))
			var projectile_damage := attack_damage * float(_boss_config_extra.get("WindSwordDmgRatio", 0.5))
			halloween_projectiles_requested.emit(global_position + Vector3.UP, directions, projectile_speed, 4.0, projectile_damage, self)
		if _halloween_windsword_elapsed >= 4.3:
			_halloween_windsword_active = false
			_halloween_windsword_elapsed = 0.0
			attack_timer = attack_interval
		return true
	var wind_range := float(_boss_config_extra.get("WindSwordRange", 12.0))
	if _halloween_windsword_cooldown <= 0.0 and target_distance <= wind_range and _has_clear_target_line():
		_halloween_windsword_active = true
		_halloween_windsword_elapsed = 0.0
		_halloween_windsword_event_fired = false
		_halloween_windsword_cooldown = float(_boss_config_extra.get("WindSwordCDTime", 17.0))
		velocity = Vector3.ZERO
		return true
	return false

func _update_halloween_special(delta: float, target_distance: float) -> bool:
	_halloween_windsword_cooldown = maxf(0.0, _halloween_windsword_cooldown - delta)
	_boss_summon_cooldown = maxf(0.0, _boss_summon_cooldown - delta)
	if _halloween_windsword_active:
		_halloween_windsword_elapsed += delta
		velocity.x = 0.0
		velocity.z = 0.0
		_face_target()
		if not _halloween_windsword_event_fired and _halloween_windsword_elapsed >= 3.1:
			_halloween_windsword_event_fired = true
			var forward := -global_transform.basis.z
			var directions: Array = [
				forward.rotated(Vector3.UP, deg_to_rad(25.0)).normalized(),
				forward.normalized(),
				forward.rotated(Vector3.UP, deg_to_rad(-25.0)).normalized()
			]
			var projectile_speed := float(_boss_config_extra.get("WindSwordSpeed", 8.0))
			var projectile_damage := attack_damage * float(_boss_config_extra.get("WindSwordDmgRatio", 1.0))
			halloween_projectiles_requested.emit(global_position + Vector3.UP, directions, projectile_speed, 4.0, projectile_damage, self)
		if _halloween_windsword_elapsed >= 4.3:
			_halloween_windsword_active = false
			_halloween_windsword_elapsed = 0.0
			attack_timer = attack_interval
		return true
	if _boss_summon_animation_active:
		_boss_summon_animation_elapsed += delta
		velocity.x = 0.0
		velocity.z = 0.0
		if not _boss_summon_event_fired and _boss_summon_animation_elapsed >= 0.5:
			_boss_summon_event_fired = true
			trigger_boss_summon()
		if _boss_summon_animation_elapsed >= 1.0:
			_boss_summon_animation_active = false
			_boss_summon_animation_elapsed = 0.0
			attack_timer = attack_interval
		return true
	if _boss_phase_triggered and not _halloween_half_hp_completed:
		_halloween_half_hp_elapsed += delta
		velocity = Vector3.ZERO
		if _halloween_half_hp_elapsed >= 1.0:
			_halloween_half_hp_completed = true
		return true
	var wind_range := float(_boss_config_extra.get("WindSwordRange", 20.0))
	if _halloween_windsword_cooldown <= 0.0 and target_distance <= wind_range and _has_clear_target_line():
		_halloween_windsword_active = true
		_halloween_windsword_elapsed = 0.0
		_halloween_windsword_event_fired = false
		_halloween_windsword_cooldown = float(_boss_config_extra.get("WindSwordCDTime", 8.0))
		velocity.x = 0.0
		velocity.z = 0.0
		return true
	if _boss_summon_cooldown <= 0.0:
		_boss_summon_animation_active = true
		_boss_summon_animation_elapsed = 0.0
		_boss_summon_event_fired = false
		_boss_summon_cooldown = float(_boss_config_extra.get("replicationCDTime", 25.0))
		velocity.x = 0.0
		velocity.z = 0.0
		return true
	return false

func _update_boss_animation_events(delta: float, target_distance: float) -> bool:
	if enemy_type in ["FatCook", "FatCook_E"]:
		# FatCook's source enable_miantuanAttack cooldown gates both summon and
		# Miantuan states; _update_fatcook_combo ticks this timer every frame.
		if _boss_miantuan_throw_pending:
			_boss_miantuan_throw_timer -= delta
			if _boss_miantuan_throw_timer <= 0.0:
				_boss_miantuan_throw_pending = false
				_emit_fatcook_miantuan_projectiles()
			return true
		if not _boss_phase_triggered or not _fatcook_half_hp_completed:
			return false
		var combo_range := float(_boss_config_extra.get("comboViewRange", 10.0))
		var miantuan_range := float(_boss_config_extra.get("miantuanViewRange", 12.0))
		if not _boss_summon_animation_active and _fatcook_miantuan_cooldown <= 0.0 and target_distance > combo_range and target_distance <= miantuan_range:
			_boss_summon_animation_active = true
			_boss_summon_animation_elapsed = 0.0
			_boss_summon_event_fired = false
			# Unity disables enable_miantuanAttack when entering either summon
			# or Miantuan state, then Dologic restores it after CDMiantuan.
			_fatcook_miantuan_cooldown = float(_boss_config_extra.get("CDMiantuan", 12.0))
		if not _boss_summon_animation_active:
			return false
		_boss_summon_animation_elapsed += delta
		if not _boss_summon_event_fired and _boss_summon_animation_elapsed >= 0.7666667:
			_boss_summon_event_fired = true
			trigger_boss_summon()
		if _boss_summon_animation_elapsed >= 1.0:
			_boss_summon_animation_active = false
			_boss_miantuan_throw_pending = true
			_boss_miantuan_throw_timer = 1.4
		return true
	return false

func _emit_fatcook_miantuan_projectiles() -> void:
	if not is_instance_valid(target):
		return
	var boss_origin := global_position if is_inside_tree() else position
	boss_origin += Vector3.UP * 1.6
	var target_origin := target.global_position if target.is_inside_tree() else target.position
	target_origin += Vector3.UP * 1.6
	var center_direction := (target_origin - boss_origin).normalized()
	var directions: Array = [center_direction]
	if _boss_phase_triggered:
		var distance := boss_origin.distance_to(target_origin)
		var spread_angle := atan2(1.5, maxf(0.01, distance))
		directions = [
			center_direction.rotated(Vector3.UP, spread_angle),
			center_direction,
			center_direction.rotated(Vector3.UP, -spread_angle)
		]
	var projectile_speed := float(_boss_config_extra.get("miantuanSpeed", 35.0))
	var freeze_duration := float(_boss_config_extra.get("CDAvatarFreeze", 3.0))
	miantuan_projectiles_requested.emit(self, boss_origin, directions, projectile_speed, 4.0, freeze_duration)

func _refresh_target_if_needed(delta: float) -> void:
	if taunt_timer > 0.0 or permanent_taunt_active:
		return
	_target_refresh_timer = maxf(0.0, _target_refresh_timer - delta)
	if _target_refresh_timer > 0.0:
		return
	for candidate in _hatred_set.keys():
		if _target_is_unavailable(candidate):
			_hatred_set.erase(candidate)
	if is_charmed:
		if _target_is_unavailable(target):
			target = _find_nearest_other_zombie()
			_remember_hate_target(target)
	elif _target_is_unavailable(target) or _hatred_set.is_empty():
		_select_target()
	else:
		_select_highest_hate_target()
	# Unity CheckTargetPlayer evaluates threat at the configured two-second cadence.
	_target_refresh_timer = 2.0

func _target_is_unavailable(candidate: Variant) -> bool:
	if not is_instance_valid(candidate):
		return true
	var dead_state: Variant = candidate.get("is_dead")
	return dead_state != null and bool(dead_state)

func _select_target() -> void:
	var preferred_group := "npcs" if attack_priority == "Hostage" else "player"
	var fallback_group := "player" if preferred_group == "npcs" else "npcs"
	var selected := _nearest_live_target(preferred_group)
	if not is_instance_valid(selected):
		selected = _nearest_live_target(fallback_group)
	if is_instance_valid(selected):
		target = selected
		_remember_hate_target(selected)

func _remember_hate_target(candidate: Node3D) -> void:
	if is_instance_valid(candidate) and not _hatred_set.has(candidate):
		_hatred_set[candidate] = 1.0

func _record_hate_damage(attacker: Node3D, amount: float) -> void:
	if not is_instance_valid(attacker) or amount <= 0.0:
		return
	if not _hatred_set.has(attacker):
		_hatred_set[attacker] = 1.0
	_hatred_set[attacker] = float(_hatred_set[attacker]) + amount

func _select_highest_hate_target() -> void:
	var selected: Node3D = target if not _target_is_unavailable(target) else null
	var selected_hate := float(_hatred_set.get(selected, -INF))
	for candidate in _hatred_set.keys():
		if _target_is_unavailable(candidate) or not candidate is Node3D:
			continue
		var candidate_hate := float(_hatred_set[candidate])
		if selected == null or candidate_hate > selected_hate:
			selected = candidate
			selected_hate = candidate_hate
	if is_instance_valid(selected):
		target = selected
		_remember_hate_target(selected)

func _nearest_live_target(group_name: String) -> Node3D:
	var nearest: Node3D
	var best_distance := INF
	for candidate in get_tree().get_nodes_in_group(group_name):
		if not is_instance_valid(candidate) or not candidate is Node3D or not candidate.has_method("take_damage"):
			continue
		var dead_state: Variant = candidate.get("is_dead")
		if dead_state != null and bool(dead_state):
			continue
		var distance: float = global_position.distance_to(candidate.global_position)
		if distance < best_distance:
			best_distance = distance
			nearest = candidate
	return nearest

func _avoid_obstacles(direction: Vector3) -> Vector3:
	if not is_inside_tree():
		return direction
	var origin := global_position + Vector3.UP * 0.85
	var forward_distance := _ray_distance(origin, direction, 1.6)
	if forward_distance >= 1.5:
		return direction
	var side := Vector3(-direction.z, 0.0, direction.x)
	var left_direction := (direction + side * 0.9).normalized()
	var right_direction := (direction - side * 0.9).normalized()
	var left_clearance := _ray_distance(origin, left_direction, 1.8)
	var right_clearance := _ray_distance(origin, right_direction, 1.8)
	var steer := side if left_clearance >= right_clearance else -side
	return (direction + steer * 1.25).normalized()

func _ray_distance(origin: Vector3, direction: Vector3, length: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * length)
	var exclusions: Array[RID] = [get_rid()]
	if is_instance_valid(target):
		exclusions.append(target.get_rid())
	query.exclude = exclusions
	query.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return length
	return origin.distance_to(hit.get("position", origin))

func _is_ranged_type() -> bool:
	return enemy_type.begins_with("Nurse")

func _face_target() -> void:
	if not is_instance_valid(target):
		return
	look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z), Vector3.UP)

func _uses_timed_zombie_melee() -> bool:
	return enemy_type in ["Zombie", "Zombie_E"]

func _start_zombie_melee_attack(attack_variant: int = -1) -> void:
	var selected_variant := attack_variant if attack_variant >= 0 and attack_variant <= 2 else randi_range(0, 2)
	var hit_delays := [1.0, 0.43333334, 0.36666667]
	var voice_delays := [0.9666666, 0.5, 0.3]
	_melee_attack_state_timer = 1.0
	_melee_hit_timer = float(hit_delays[selected_variant])
	_melee_voice_timer = float(voice_delays[selected_variant])
	_melee_hit_pending = true
	_melee_voice_pending = true
	attack_timer = attack_interval

func _update_zombie_melee_attack_state(delta: float) -> void:
	_face_target()
	_melee_attack_state_timer = maxf(0.0, _melee_attack_state_timer - delta)
	if _melee_hit_pending:
		_melee_hit_timer = maxf(0.0, _melee_hit_timer - delta)
		if _melee_hit_timer <= 0.0:
			_melee_hit_pending = false
			_melee_attack(false, false)
	if _melee_voice_pending:
		_melee_voice_timer = maxf(0.0, _melee_voice_timer - delta)
		if _melee_voice_timer <= 0.0:
			_melee_voice_pending = false
			_play_enemy_voice("attack")
	velocity.x = 0.0
	velocity.z = 0.0

func _start_clown_attack(animation_name: StringName) -> void:
	if not is_instance_valid(_clown_visual) or _clown_attack_animation_locked:
		return
	_clown_attack_animation_locked = true
	_clown_attack_animation = animation_name
	_clown_is_firing = animation_name == "Attack01"
	attack_timer = attack_interval
	_face_target()
	_clown_visual.play_animation(animation_name, 0.08)


func _set_clown_locomotion_animation(moving: bool) -> void:
	if not is_instance_valid(_clown_visual) or _clown_attack_animation_locked or is_dead:
		return
	var animation_name: StringName = "Forward01" if moving else "Walk01"
	if _clown_visual.get_current_animation() == animation_name:
		return
	_clown_visual.play_animation(animation_name, 0.12)


func _on_clown_animation_event(function_name: String, data: String) -> void:
	match function_name:
		"PlayAudio":
			if data == "VoClownAttack01":
				_play_enemy_voice("attack")
			elif data == "VoClownDeath01":
				_play_enemy_voice("death", true, ["VoClownDeath01_a.wav", "VOClownDeath01_b.wav"])
			elif data == "VoClownDeath02":
				_play_enemy_voice("death", true, ["VoClownDeath02_a.wav", "VoClownDeath02_b.wav"])
			elif data == "JumpClown01":
				_play_status_sound("JumpClown01.wav")
		"OnAttack":
			# Route the hit from the attack state captured when the animation
			# started. AnimationPlayer can report a blended/current clip that
			# differs from the event-owning clip during cross-fades.
			match _clown_attack_animation:
				&"Attack01":
					_ranged_attack()
				&"Attack02":
					_melee_attack(false, false)
		"OnAttackAfter":
			_clown_is_firing = false


func _on_clown_animation_finished(animation_name: StringName) -> void:
	if animation_name in ["Attack01", "Attack02", "damage01", "damage02", "damage03", "damage_OT01"]:
		_clown_attack_animation_locked = false
		_clown_attack_animation = &""
		_clown_is_firing = false
		if not is_dead:
			_set_clown_locomotion_animation(false)


func _melee_attack(reset_cooldown: bool = true, play_voice: bool = true) -> void:
	if play_voice:
		_play_enemy_voice("attack")
	if enemy_type.begins_with("Boomer"):
		_explode()
		return
	if enemy_type.begins_with("Zombie"):
		_damage_zombie_melee_targets()
	elif is_instance_valid(target) and target.has_method("take_damage"):
		_damage_target(attack_damage)
	if enemy_type.begins_with("Clown"):
		_clown_special_mode = true
	if reset_cooldown:
		attack_timer = attack_interval

func _damage_zombie_melee_targets() -> void:
	var victims: Array = []
	if is_charmed:
		# ZombieController.CheckHit routes enchanted attacks to Enemy_Set only.
		for enemy in get_tree().get_nodes_in_group("zombies"):
			if enemy != self and is_instance_valid(enemy) and not enemy.is_dead and not enemy.is_charmed:
				victims.append(enemy)
	else:
		# Normal ZombieController checks every overlapping player, NPC and GuardianForce collider.
		victims = get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("npcs") + get_tree().get_nodes_in_group("guardian_forces")
	var hit_origin := global_position + Vector3.UP * 1.6 - global_transform.basis.z * 0.15
	var hit_radius := maxf(0.85, attack_range + 0.1)
	for victim in victims:
		if not is_instance_valid(victim) or not victim is Node3D or not victim.has_method("take_damage"):
			continue
		if victim == self:
			continue
		var dead_state: Variant = victim.get("is_dead")
		if dead_state != null and bool(dead_state):
			continue
		var victim_point: Vector3 = victim.global_position + Vector3.UP * 0.8
		if hit_origin.distance_to(victim_point) > hit_radius:
			continue
		if victim is ZombieEnemy:
			victim.take_damage(attack_damage, false, self)
		else:
			victim.take_damage(attack_damage)

func _start_nurse_skill() -> void:
	_nurse_skill_stage = 1
	_nurse_skill_elapsed = 0.0
	velocity = Vector3.ZERO

func _update_nurse_skill(delta: float) -> bool:
	if _nurse_skill_stage <= 0:
		return false
	velocity = Vector3.ZERO
	_face_target()
	_nurse_skill_elapsed += delta
	if _nurse_skill_stage == 1 and _nurse_skill_elapsed >= 1.52:
		_nurse_skill_stage = 2
		_nurse_skill_elapsed = 0.0
	elif _nurse_skill_stage == 2 and _nurse_skill_elapsed >= 1.5:
		_nurse_skill_stage = 3
		_nurse_skill_elapsed = 0.0
	elif _nurse_skill_stage == 3 and _nurse_skill_elapsed >= 0.95:
		_nurse_skill_stage = 0
		_nurse_skill_elapsed = 0.0
		attack_timer = attack_interval
	return true

func _ranged_attack() -> void:
	if is_instance_valid(target) and target.has_method("take_damage"):
		var projectile_origin := global_position + Vector3.UP * 1.4
		if enemy_type == "Clown" and is_instance_valid(_clown_visual):
			var mouth_node: Node3D = _clown_visual.get_rig_bone("Bip01 R Forearm")
			if mouth_node != null:
				projectile_origin = mouth_node.global_position
		var target_point := target.global_position + Vector3.UP * 1.6
		var displacement := target_point - projectile_origin
		var distance := displacement.length()
		var projectile_speed := 12.0
		var flight_time := distance / projectile_speed
		var vertical_speed := 4.905 * flight_time
		var initial_velocity := displacement.normalized() * projectile_speed + Vector3.UP * vertical_speed
		var projectile_damage := attack_damage
		var blast_radius := 0.0
		if enemy_type.begins_with("Clown"):
			projectile_damage *= float(_boss_config_extra.get("damageRatio", 1.5))
			blast_radius = 2.0
		enemy_ballistic_projectile_requested.emit(projectile_origin, initial_velocity, projectile_damage, blast_radius, self)
	attack_timer = attack_interval

func _explode() -> void:
	if is_dead:
		return
	is_dead = true
	var explosion_targets: Array = []
	if is_charmed:
		for enemy in get_tree().get_nodes_in_group("zombies"):
			if enemy != self and is_instance_valid(enemy) and not enemy.is_dead and not enemy.is_charmed:
				explosion_targets.append(enemy)
	else:
		explosion_targets = get_tree().get_nodes_in_group("player")
		explosion_targets.append_array(get_tree().get_nodes_in_group("npcs"))
		# Unity's normal Boomer also hits Enemy_Enchant_Set, not only players.
		for enemy in get_tree().get_nodes_in_group("zombies"):
			if enemy != self and is_instance_valid(enemy) and not enemy.is_dead and enemy.is_charmed:
				explosion_targets.append(enemy)
	for victim in explosion_targets:
		if not is_instance_valid(victim) or not victim.has_method("take_damage"):
			continue
		if global_position.distance_to(victim.global_position) > explode_range:
			continue
		if not _has_clear_explosion_path(victim):
			continue
		if victim is ZombieEnemy:
			victim.take_damage(attack_damage, false)
		else:
			victim.take_damage(attack_damage)
	_complete_death(0, false)

func _has_clear_explosion_path(victim: Node3D) -> bool:
	var world := get_world_3d()
	if world == null:
		return true
	var ray_start := global_position + Vector3.UP * 0.85
	var ray_end := victim.global_position + Vector3.UP * 0.85
	var query := PhysicsRayQueryParameters3D.create(ray_start, ray_end)
	query.exclude = [get_rid()]
	query.collision_mask = 1
	var hit := world.direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.get("collider") == victim

func charm_permanently() -> void:
	if is_dead or is_charmed:
		return
	is_charmed = true
	charm_timer = 0.0
	_hatred_set.clear()
	_original_target = get_tree().get_first_node_in_group("player")
	target = _find_nearest_other_zombie()
	_remember_hate_target(target)
	if is_instance_valid(_body_material):
		_body_material.albedo_color = Color(0.25, 0.85, 0.55)

func charm_for_duration(duration: float) -> void:
	if is_dead or duration <= 0.0:
		return
	charm_permanently()
	charm_timer = duration

func apply_permanent_taunt(decoy: Node3D) -> void:
	if is_dead or is_charmed or not is_instance_valid(decoy):
		return
	if not permanent_taunt_active and not is_instance_valid(_original_target):
		_original_target = target
	permanent_taunt_active = true
	permanent_taunt_target = decoy
	_hatred_set[decoy] = float(_hatred_set.get(decoy, 0.0)) + 1000.0
	target = decoy

func apply_taunt(decoy: Node3D, duration: float) -> void:
	if is_dead or not is_instance_valid(decoy):
		return
	if not is_instance_valid(_original_target):
		_original_target = target
	target = decoy
	taunt_timer = maxf(taunt_timer, duration)

func _find_nearest_other_zombie() -> Node3D:
	var nearest: Node3D
	var best_distance := INF
	for other in get_tree().get_nodes_in_group("zombies"):
		if other == self or not is_instance_valid(other) or other.is_dead or other.is_charmed:
			continue
		var distance := global_position.distance_to(other.global_position)
		if distance < best_distance:
			best_distance = distance
			nearest = other
	return nearest

func _damage_target(amount: float) -> void:
	if not is_instance_valid(target) or not target.has_method("take_damage"):
		return
	if target is ZombieEnemy:
		# A charmed enemy is the actual attacker; preserve its identity for the
		# victim's Unity-style hatred table and injured-state transition.
		target.take_damage(amount, false, self)
	else:
		target.take_damage(amount)

func _play_enemy_voice(event_name: String, ignore_cooldown: bool = false,
		override_clips: Array[String] = []) -> void:
	if not is_instance_valid(_enemy_voice_player) or (_enemy_voice_cooldown > 0.0 and not ignore_cooldown):
		return
	var clips: Array[String] = override_clips.duplicate()
	if event_name == "bellow":
		if enemy_type.begins_with("Wrestler"):
			clips = ["VOWrestlerGrowl01_a.wav", "VOWrestlerGrowl01_b.wav"]
		elif enemy_type.begins_with("Haoke"):
			clips = ["VOHaokeBreath01_a.wav"]
		elif enemy_type.begins_with("FatCook"):
			clips = ["VOBossFatCookBreath01_a.wav", "VOBossFatCookBreath01_b.wav"]
	elif event_name == "damage":
		if enemy_type.begins_with("Wrestler"):
			clips = ["VOWrestlerHurt01_a.wav", "VOWrestlerHurt01_b.wav"]
		elif enemy_type.begins_with("Haoke"):
			clips = ["VOHaokeDamage01_a.wav", "VOHaokeDamage01_b.wav", "VOHaokeDamage02_a.wav", "VOHaokeDamage02_b.wav", "VOHaokeDamage02_c.wav"]
		elif enemy_type.begins_with("FatCook"):
			clips = ["VOBossFatCookDamage01_a.wav", "VOBossFatCookDamage01_b.wav", "VOBossFatCookDamage01_c.wav", "VOBossFatCookDamage02_a.wav", "VOBossFatCookDamage02_b.wav", "VOBossFatCookDamage02_c.wav"]
	elif event_name == "attack":
		if enemy_type.begins_with("Wrestler"):
			clips = ["VOWrestlerAttack01_a.wav", "VOWrestlerAttack01_b.wav"]
		elif enemy_type.begins_with("Haoke"):
			clips = ["VOHaokeAttack01_a.wav", "VOHaokeAttack01_b.wav", "VOHaokeAttack01_c.wav"]
		elif enemy_type.begins_with("FatCook"):
			clips = ["VOBossFatCookAttack01_a.wav", "VOBossFatCookAttack01_b.wav", "VOBossFatCookAttack01_c.wav"]
		elif enemy_type.begins_with("Clown"):
			clips = ["VOClownAttack01_a.wav", "VOClownAttack01_b.wav"]
		elif enemy_type.begins_with("Nurse"):
			clips = ["VONurseZombieAttack01_a.wav", "VONurseZombieAttack01_b.wav"]
		elif enemy_type.begins_with("Crow"):
			clips = ["VoCrowAttack01.wav"]
		elif enemy_type.contains("Hook"):
			clips = ["VOZombieHookAttack01_a.wav", "VOZombieHookAttack02_a.wav"]
		elif enemy_type.begins_with("Zombie"):
			clips = ["VOZombieAttack01_a.wav", "VOZombieAttack01_b.wav", "VOZombieAttack01_c.wav", "VOZombieAttack01_d.wav"]
	if clips.is_empty():
		return
	var clip_name := clips[randi_range(0, clips.size() - 1)]
	var stream: AudioStream = _enemy_voice_cache.get(clip_name)
	if stream == null:
		var path := "res://assets/unity_import/Assets/AudioClip/%s" % clip_name
		if not ResourceLoader.exists(path):
			return
		stream = load(path) as AudioStream
		if stream == null:
			return
		_enemy_voice_cache[clip_name] = stream
	_enemy_voice_player.stream = stream
	_enemy_voice_player.play()
	_enemy_voice_cooldown = 1.4 if event_name == "attack" else 2.2

func _play_enemy_hit_sound(weapon_kind: String) -> void:
	if not is_instance_valid(_enemy_hit_audio_player):
		return
	var kind := weapon_kind.to_lower()
	var clips: Array[String] = []
	if kind in ["rifle", "assault_rifle", "pistol", "shotgun", "gatlin", "gatling", "machinegun"]:
		clips = ["BulletHitBody01_a.wav", "BulletHitBody01_b.wav", "BulletHitBody01_c.wav", "BulletHitBody01_d.wav"]
	elif kind == "baseball":
		clips = ["BluntHitBody01_a.wav", "BluntHitBody01_b.wav"]
	if clips.is_empty():
		return
	var clip_name := clips[randi_range(0, clips.size() - 1)]
	var stream := load("res://assets/unity_import/Assets/AudioClip/%s" % clip_name) as AudioStream
	if stream == null:
		return
	_enemy_hit_audio_player.stream = stream
	_enemy_hit_audio_player.volume_db = -1.94
	_enemy_hit_audio_player.unit_size = 8.0 if kind == "baseball" else 3.0
	_enemy_hit_audio_player.max_distance = 30.0 if kind == "baseball" else 15.0
	_enemy_hit_audio_player.play()

func take_weapon_damage(amount: float, weapon_kind: String, freeze_duration: float = 0.0, caused_by_player: bool = true, attacker: Node3D = null) -> void:
	if is_dead or amount <= 0.0:
		return
	if (enemy_type in ["Haoke_A", "Haoke_B"] and _haoke_tank_active) or (enemy_type in ["Shark", "Shark_E"] and _shark_dive_active):
		return
	_play_enemy_hit_sound(weapon_kind)
	if weapon_kind.to_lower() == "icegun":
		var already_frozen := _freeze_timer > 0.0
		take_damage(amount, caused_by_player, attacker, already_frozen)
		if is_dead:
			_play_status_sound("Weap_freeze_burst01.wav")
			# Unity ZombieController.OnIceBodyCrash breaks the ice-covered body on lethal Ice Gun hits.
			if is_instance_valid(_freeze_break_particles):
				_freeze_break_particles.restart()
		elif not already_frozen:
			apply_freeze(freeze_duration)
		return
	take_damage(amount, caused_by_player, attacker)

func _complete_death(reward: int, counts_as_player_kill: bool) -> void:
	if _death_cleanup_timer > 0.0:
		return
	# SetState(DEAD_STATE) exits Unity's frozen state, which breaks the ice shell.
	if _freeze_timer > 0.0:
		_exit_frozen_state()
	_injured_timer = 0.0
	_melee_attack_state_timer = 0.0
	_melee_hit_pending = false
	_melee_voice_pending = false
	is_dead = true
	_death_cleanup_timer = 3.0
	if enemy_type == "Clown" and is_instance_valid(_clown_visual):
		_clown_attack_animation_locked = true
		_clown_is_firing = false
		var death_animations: Array[StringName] = ["Death01", "Death02", "Death03", "Death04"]
		_clown_visual.play_animation(death_animations[randi_range(0, death_animations.size() - 1)], 0.05)
	_boss_death_elapsed = 0.0
	_boss_death_half_reached = false
	_boss_death_finished = false
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	remove_from_group("zombies")
	remove_from_group("bosses")
	remove_from_group("enemies")
	died.emit(reward, counts_as_player_kill)

func take_damage(amount: float, caused_by_player: bool = true, attacker: Node3D = null, preserve_frozen_state: bool = false) -> void:
	if is_dead or amount <= 0.0:
		return
	# Unity Haoke ignores hits during its tank state; Shark hides its body and disables its collider while diving.
	if (enemy_type in ["Haoke_A", "Haoke_B"] and _haoke_tank_active) or (enemy_type in ["Shark", "Shark_E"] and _shark_dive_active):
		return
	_record_hate_damage(attacker, amount)
	var previous_health := health
	health -= amount
	if is_boss and health > 0.0:
		_play_enemy_voice("damage")
	if is_boss and not _boss_phase_triggered and previous_health > max_health * 0.5 and health <= max_health * 0.5:
		_boss_phase_triggered = true
		_trigger_boss_phase()
	if health <= 0.0:
		_complete_death(reward_value, caused_by_player)
	elif is_instance_valid(attacker) and not preserve_frozen_state:
		# A non-Ice-Gun hit interrupts FROZEN_STATE and enters injury; an Ice Gun hit in the same state does neither.
		if _freeze_timer > 0.0:
			_exit_frozen_state()
		# Unity OnHit only enters INJURED_STATE when not already injured; another hit
		# updates damage/hate but does not restart the active Damage01 animation.
		if _injured_timer <= 0.0:
			_melee_attack_state_timer = 0.0
			_melee_hit_pending = false
			_melee_voice_pending = false
			_injured_timer = 0.9
			if enemy_type == "Clown" and is_instance_valid(_clown_visual):
				_clown_attack_animation_locked = true
				_clown_is_firing = false
				var damage_animations: Array[StringName] = ["damage01", "damage02", "damage03"]
				_clown_visual.play_animation(damage_animations[randi_range(0, damage_animations.size() - 1)], 0.05)
		velocity = Vector3.ZERO

func _tick_boss_cooldowns(delta: float) -> void:
	_boss_skill_timer = maxf(0.0, _boss_skill_timer - delta)
	_boss_wind_timer = maxf(0.0, _boss_wind_timer - delta)
	if enemy_type in ["Haoke_A", "Haoke_B"]:
		_haoke_summon_cooldown = maxf(0.0, _haoke_summon_cooldown - delta)
		_haoke_tank_cooldown = maxf(0.0, _haoke_tank_cooldown - delta)
	if enemy_type in ["Shark", "Shark_E"]:
		_shark_dive_cooldown = maxf(0.0, _shark_dive_cooldown - delta)
		_shark_missile_cooldown = maxf(0.0, _shark_missile_cooldown - delta)

func _update_simple_boss_half_hp(delta: float) -> bool:
	if not _boss_phase_triggered or _simple_half_hp_completed:
		return false
	_simple_half_hp_elapsed += delta
	velocity.x = 0.0
	velocity.z = 0.0
	if _simple_half_hp_elapsed >= 1.0:
		_simple_half_hp_completed = true
	return true

func _trigger_boss_phase() -> void:
	# Crossing half health enters the source phase/skill state. The summon
	# itself is dispatched later by the boss animation event.
	if enemy_type in ["FatCook", "FatCook_E"]:
		_fatcook_half_hp_elapsed = 0.0
		_fatcook_half_hp_completed = false
		_fatcook_combo_cooldown = float(_boss_config_extra.get("CDComboAttack", 8.0))
		_fatcook_miantuan_cooldown = float(_boss_config_extra.get("CDMiantuan", 12.0))
		attack_interval = float(_boss_config_extra.get("CDNormalAttack", 5.0))
		attack_timer = attack_interval

func trigger_boss_summon() -> void:
	# Mirrors FatCook.SummonTimerBoomer and Halloween.OnReplicationCast,
	# both called by their respective summon animation events.
	var summon_origin := global_position if is_inside_tree() else position
	match enemy_type:
		"FatCook":
			summon_minions_requested.emit("BoomerTimer", 8, summon_origin)
		"FatCook_E":
			summon_minions_requested.emit("BoomerTimer_E", 12, summon_origin)
		"Halloween":
			summon_minions_requested.emit("HalloweenSub", 2, summon_origin)
		"Halloween_E":
			summon_minions_requested.emit("HalloweenSub_E", 3, summon_origin)


func _update_wrestler_special(delta: float) -> bool:
	_wrestler_wind_cooldown = maxf(0.0, _wrestler_wind_cooldown - delta)
	_wrestler_bellow_cooldown = maxf(0.0, _wrestler_bellow_cooldown - delta)
	_wrestler_rush_cooldown = maxf(0.0, _wrestler_rush_cooldown - delta)
	if _wrestler_rush_stage > 0:
		return _update_wrestler_rush(delta)
	if _wrestler_skill == "" and _boss_phase_triggered and not _wrestler_half_hp_completed:
		# Unity enters BossHalfHpState before choosing another Wrestler skill.
		# The source Zombie_Wrestler_Bellow01 clip has a one-second stop time.
		_wrestler_half_hp_elapsed += delta
		velocity = Vector3.ZERO
		if _wrestler_half_hp_elapsed >= 1.0:
			_wrestler_half_hp_completed = true
		return true
	if _wrestler_skill == "":
		var distance := global_position.distance_to(target.global_position)
		# Unity prioritizes Bellow, then Rush, then Wind.
		if _wrestler_bellow_cooldown <= 0.0:
			_wrestler_skill = "bellow"
			_wrestler_skill_elapsed = 0.0
			_wrestler_skill_tick = 0.3
			_wrestler_bellow_cooldown = float(_boss_config_extra.get("bellowCDTime", 16.0))
			_play_enemy_voice("bellow")
			velocity.x = 0.0
			velocity.z = 0.0
			return true
		var rush_min := float(_boss_config_extra.get("rushRangeMin", 12.0))
		var rush_max := float(_boss_config_extra.get("rushRange", 25.0))
		var rush_ready := _wrestler_rush_cooldown <= 0.0 and distance >= rush_min and distance <= rush_max and _has_clear_target_line()
		if rush_ready:
			_wrestler_rush_stage = 1
			_wrestler_rush_elapsed = 0.0
			_wrestler_rush_cooldown = float(_boss_config_extra.get("rushCDTime", 8.0))
			_wrestler_rush_hit_targets.clear()
			_play_enemy_voice("attack")
			return true
		if not rush_ready and _wrestler_wind_cooldown <= 0.0 and distance <= float(_boss_config_extra.get("windRange", 12.0)) and _has_clear_target_line():
			_wrestler_skill = "wind"
			_wrestler_skill_elapsed = 0.0
			_wrestler_skill_tick = 0.3
			_wrestler_wind_cooldown = float(_boss_config_extra.get("windCDTime", 14.0))
			_play_enemy_voice("attack")
			return true
		return false

	_wrestler_skill_elapsed += delta
	_wrestler_skill_tick += delta
	var startup := 0.9
	var active_time := float(_boss_config_extra.get("windTime", 3.0)) if _wrestler_skill == "wind" else float(_boss_config_extra.get("bellowTime", 2.5))
	var damage_range := float(_boss_config_extra.get("windDmgRange", 5.0)) if _wrestler_skill == "wind" else float(_boss_config_extra.get("bellowDmgRange", 9.0))
	var damage_ratio := float(_boss_config_extra.get("windDmgRatio", 0.4)) if _wrestler_skill == "wind" else float(_boss_config_extra.get("bellowDmgRatio", 0.3))
	if _wrestler_skill == "wind" and _wrestler_skill_elapsed >= startup and _wrestler_skill_elapsed < startup + active_time:
		var toward := target.global_position - global_position
		toward.y = 0.0
		if toward.length_squared() > 0.01:
			var direction := toward.normalized()
			var speed_ratio := float(_boss_config_extra.get("windSpeedRatio", 1.3))
			velocity.x = direction.x * move_speed * speed_ratio
			velocity.z = direction.z * move_speed * speed_ratio
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * 8.0 * delta)

	if _wrestler_skill_elapsed >= startup and _wrestler_skill_elapsed < startup + active_time and _wrestler_skill_tick >= 0.3:
		_wrestler_skill_tick = 0.0
		_damage_wrestler_skill_targets(damage_range, attack_damage * damage_ratio)
	if _wrestler_skill_elapsed >= startup + active_time + 1.0:
		_wrestler_skill = ""
		_wrestler_skill_elapsed = 0.0
		_wrestler_skill_tick = 0.0
		velocity.x = 0.0
		velocity.z = 0.0
		attack_timer = attack_interval
	return true

func _update_wrestler_rush(delta: float) -> bool:
	var rush_speed := float(_boss_config_extra.get("rushSpeedRatio", 2.0))
	if _wrestler_rush_stage == 1:
		# Unity's Rush_01 wind-up advances into Rush_02 before the timed charge.
		_wrestler_rush_elapsed += delta
		velocity.x = 0.0
		velocity.z = 0.0
		if _wrestler_rush_elapsed >= 0.9:
			_wrestler_rush_stage = 2
			_wrestler_rush_elapsed = 0.0
			_wrestler_rush_hit_targets.clear()
		return true
	if _wrestler_rush_stage == 2:
		# Unity loads WrestlerController.rush_time from the configured rushTime field (6 seconds here).
		_wrestler_rush_elapsed += delta
		var offset := target.global_position - global_position
		offset.y = 0.0
		var distance := offset.length()
		var jump_min := float(_boss_config_extra.get("rushJumpRangeMin", 6.0))
		var jump_max := float(_boss_config_extra.get("rushJumpRange", 8.0))
		if distance >= jump_min and distance <= jump_max and _has_clear_target_line():
			_wrestler_rush_jump_target = target.global_position
			_wrestler_rush_stage = 3
			_wrestler_rush_elapsed = 0.0
			velocity = Vector3.ZERO
			return true
		if (distance < jump_min and _has_clear_target_line()) or _wrestler_rush_elapsed >= float(_boss_config_extra.get("rushTime", 6.0)):
			_wrestler_rush_stage = 0
			_wrestler_rush_elapsed = 0.0
			velocity = Vector3.ZERO
			attack_timer = attack_interval
			return true
		if distance > 0.05:
			var direction := _get_navigation_direction(delta)
			if direction.length_squared() <= 0.001:
				direction = offset.normalized()
			velocity.x = direction.x * move_speed * rush_speed
			velocity.z = direction.z * move_speed * rush_speed
		_damage_wrestler_rush_targets()
		return true
	if _wrestler_rush_stage == 3:
		# Unity plays Rush_03 to completion before starting the ballistic jump.
		_wrestler_rush_elapsed += delta
		velocity = Vector3.ZERO
		_damage_wrestler_rush_targets()
		if _wrestler_rush_elapsed >= 1.0:
			var jump_vector := _wrestler_rush_jump_target - global_position
			var jump_distance := maxf(0.1, jump_vector.length() - 1.0)
			_wrestler_rush_jump_duration = jump_distance / 10.0
			_wrestler_rush_jump_velocity = jump_vector.normalized() * 10.0 + Vector3.UP * (4.905 * _wrestler_rush_jump_duration)
			_wrestler_rush_stage = 4
			_wrestler_rush_elapsed = 0.0
		return true
	if _wrestler_rush_stage == 4:
		_wrestler_rush_elapsed += delta
		_wrestler_rush_jump_velocity += Vector3.DOWN * gravity * delta
		velocity = _wrestler_rush_jump_velocity
		_damage_wrestler_rush_targets()
		if _wrestler_rush_elapsed >= _wrestler_rush_jump_duration:
			_wrestler_rush_stage = 5
			_wrestler_rush_elapsed = 0.0
			velocity = Vector3.ZERO
		elif global_position.distance_to(_wrestler_rush_jump_target) <= 1.0:
			# Unity starts Rush_05 immediately at the almost-finished threshold.
			# Its one-second animation runs concurrently with the remaining jump timer.
			_wrestler_rush_stage = 6
			_wrestler_rush_recovery_elapsed = 0.0
			velocity = Vector3.ZERO
		# Unity applies Rush damage through its enabled rush trigger, not a
		# second synthetic landing hit.
		return true
	if _wrestler_rush_stage == 6:
		_wrestler_rush_elapsed += delta
		_wrestler_rush_recovery_elapsed += delta
		velocity = Vector3.ZERO
		# Dummy01 remains enabled while Rush_05 plays. Unity exits when this
		# animation finishes; the remaining jump timer runs concurrently.
		_damage_wrestler_rush_targets()
		if _wrestler_rush_recovery_elapsed >= 1.0:
			_wrestler_rush_stage = 0
			_wrestler_rush_elapsed = 0.0
			_wrestler_rush_recovery_elapsed = 0.0
			attack_timer = attack_interval
		return true
	if _wrestler_rush_stage == 5:
		# Rush_05 is the one-second landing/recovery animation. Unity keeps
		# Dummy01 enabled until the state exits, including during this clip.
		_wrestler_rush_elapsed += delta
		velocity = Vector3.ZERO
		_damage_wrestler_rush_targets()
		if _wrestler_rush_elapsed >= 1.0:
			_wrestler_rush_stage = 0
			_wrestler_rush_elapsed = 0.0
			attack_timer = attack_interval
		return true
	return false

func _damage_wrestler_rush_targets() -> void:
	# Unity's Dummy01 is a radius-2 trigger centered one unit above the boss.
	# OnTriggerEnter fires again if a target exits and later re-enters during Rush.
	var trigger_center := global_position + Vector3.UP
	var overlapping_targets: Dictionary = {}
	var damage := attack_damage * float(_boss_config_extra.get("rushDmgRatio", 2.5))
	for group_name in ["player", "npcs"]:
		for candidate in get_tree().get_nodes_in_group(group_name):
			if not (candidate is Node3D) or not candidate.has_method("take_damage"):
				continue
			var instance_id := candidate.get_instance_id()
			var candidate_center: Vector3 = candidate.global_position + Vector3.UP
			if trigger_center.distance_to(candidate_center) > 2.0:
				continue
			overlapping_targets[instance_id] = true
			if _wrestler_rush_hit_targets.has(instance_id):
				continue
			if candidate is ZombieEnemy:
				candidate.take_damage(damage, false)
			else:
				candidate.take_damage(damage)
	_wrestler_rush_hit_targets = overlapping_targets

func _damage_wrestler_skill_targets(radius: float, damage: float) -> void:
	var victims: Array[Node] = []
	victims.append_array(get_tree().get_nodes_in_group("player"))
	victims.append_array(get_tree().get_nodes_in_group("npcs"))
	victims.append_array(get_tree().get_nodes_in_group("guardian_forces"))
	for enemy in get_tree().get_nodes_in_group("zombies"):
		if enemy != self and is_instance_valid(enemy) and enemy.is_charmed:
			victims.append(enemy)
	for victim in victims:
		if not is_instance_valid(victim) or not victim is Node3D or not victim.has_method("take_damage"):
			continue
		var point: Vector3 = victim.global_position + Vector3.UP * 0.8
		if global_position.distance_to(point) > radius or not _has_clear_line_to(victim as Node3D):
			continue
		var victim_damage := damage
		# Source Wind applies the unscaled base damage to GuardianForce and enchanted enemies.
		if _wrestler_skill == "wind" and (victim.is_in_group("guardian_forces") or victim is ZombieEnemy):
			victim_damage = attack_damage
		if victim is ZombieEnemy:
			victim.take_damage(victim_damage, false)
		else:
			victim.take_damage(victim_damage)

func _has_clear_line_to(victim: Node3D) -> bool:
	if get_world_3d() == null:
		return true
	var ray_from := global_position + Vector3.UP * 1.6
	var ray_to := victim.global_position + Vector3.UP * 0.8
	var query := PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.get("collider") == victim

func _update_shark_special(delta: float) -> bool:
	if _shark_rush_rest_timer > 0.0:
		_shark_rush_rest_timer = maxf(0.0, _shark_rush_rest_timer - delta)
		velocity.x = 0.0
		velocity.z = 0.0
		return true
	if _shark_dive_active:
		_shark_dive_elapsed += delta
		var dive_direction := _get_navigation_direction(delta)
		if dive_direction.length_squared() <= 0.001:
			dive_direction = target.global_position - global_position
			dive_direction.y = 0.0
			dive_direction = dive_direction.normalized()
		# SharkDiveState calls OnSharkDiveReady(), which sets the nav speed to rush_speed_ratio.
		# The original controller reads diveSpeedRatio but never uses it for this movement.
		var dive_speed_ratio := float(_boss_config_extra.get("rushSpeedRatio", 5.0))
		velocity.x = dive_direction.x * move_speed * dive_speed_ratio
		velocity.z = dive_direction.z * move_speed * dive_speed_ratio
		if not is_on_floor():
			velocity.y -= gravity * delta
		if _shark_dive_elapsed >= float(_boss_config_extra.get("diveTime", 1.0)):
			_damage_shark_dive_targets()
			_shark_dive_active = false
			velocity.x = 0.0
			velocity.z = 0.0
			attack_timer = attack_interval
		return true
	if _shark_missile_active:
		_shark_missile_elapsed += delta
		velocity.x = 0.0
		velocity.z = 0.0
		if not _shark_missile_event_fired and _shark_missile_elapsed >= 0.75:
			_shark_missile_event_fired = true
			var distance := global_position.distance_to(target.global_position)
			var spawn_height := clampf(0.1 + distance * 0.05, 0.1, 2.0)
			var forward := -global_transform.basis.z.normalized()
			var origin := global_position + Vector3.UP * (1.6 + spawn_height) + forward * 0.6
			shark_missile_requested.emit(origin, target, attack_damage * float(_boss_config_extra.get("missileDmgRatio", 1.0)), self)
		if _shark_missile_elapsed >= 1.0:
			_shark_missile_active = false
		return true
	var distance := global_position.distance_to(target.global_position)
	var dive_range := float(_boss_config_extra.get("diveRange", 10.0))
	if _shark_dive_cooldown <= 0.0 and distance <= dive_range and _has_clear_target_line():
		_shark_dive_active = true
		_shark_dive_elapsed = 0.0
		_shark_dive_cooldown = float(_boss_config_extra.get("diveCDTime", 8.0))
		return true
	var missile_range := float(_boss_config_extra.get("missileRange", 15.0))
	if _shark_missile_cooldown <= 0.0 and distance <= missile_range and _has_clear_target_line():
		_shark_missile_active = true
		_shark_missile_elapsed = 0.0
		_shark_missile_event_fired = false
		_shark_missile_cooldown = float(_boss_config_extra.get("missileCDTime", 8.0))
		return true
	return false

func _damage_shark_dive_targets() -> void:
	var radius := float(_boss_config_extra.get("diveDmgRange", 3.0))
	var damage := attack_damage * float(_boss_config_extra.get("diveDmgRatio", 1.0))
	_damage_shark_targets(radius, damage)

func _damage_shark_targets(radius: float, damage: float) -> void:
	var victims: Array = get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("npcs") + get_tree().get_nodes_in_group("guardian_forces")
	# Unity SharkController.CheckHit also damages enchanted enemies in Enemy_Enchant_Set.
	for enemy in get_tree().get_nodes_in_group("zombies"):
		if enemy != self and is_instance_valid(enemy) and bool(enemy.get("is_charmed")):
			victims.append(enemy)
	for victim in victims:
		if not is_instance_valid(victim) or not victim is Node3D or not victim.has_method("take_damage"):
			continue
		var offset: Vector3 = victim.global_position - global_position
		offset.y = 0.0
		if offset.length() > radius or not _has_clear_line_to(victim):
			continue
		if victim is ZombieEnemy:
			victim.take_damage(damage, false)
		else:
			victim.take_damage(damage)

func _has_clear_target_line() -> bool:
	if not is_instance_valid(target) or get_world_3d() == null:
		return false
	var ray_from: Vector3 = global_position + Vector3.UP * 1.0
	var ray_to: Vector3 = target.global_position + Vector3.UP * 0.8
	var query := PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.get("collider") == target

func _update_haoke_summon(delta: float) -> bool:
	if _haoke_tank_active:
		return false
	if not _haoke_summon_active:
		var distance := global_position.distance_to(target.global_position)
		var summon_range := float(_boss_config_extra.get("summonRange", 10.0))
		if _haoke_summon_cooldown <= 0.0 and distance <= summon_range and distance > attack_range and _has_clear_target_line():
			_haoke_summon_active = true
			_haoke_summon_elapsed = 0.0
			_haoke_summon_event_fired = false
			_haoke_summon_cooldown = float(_boss_config_extra.get("summonCDTime", 6.0))
	if not _haoke_summon_active:
		return false
	_haoke_summon_elapsed += delta
	if not _haoke_summon_event_fired and _haoke_summon_elapsed >= 0.75:
		_haoke_summon_event_fired = true
		var origin := global_position + Vector3.UP * 1.6
		var target_position := target.global_position + Vector3.UP * 0.8
		var damage_ratio := float(_boss_config_extra.get("summonDmgRatio", 1.0))
		haoke_projectile_requested.emit(origin, target_position, attack_damage * damage_ratio, self)
	if _haoke_summon_elapsed >= 1.5:
		_haoke_summon_active = false
	return true

func _update_haoke_tank(delta: float) -> bool:
	if _haoke_summon_active:
		return false
	if not _haoke_tank_active:
		var distance := global_position.distance_to(target.global_position)
		var tank_range := float(_boss_config_extra.get("tankRange", 10.0))
		if _haoke_tank_cooldown <= 0.0 and distance < tank_range and distance > attack_range and _has_clear_target_line():
			_haoke_tank_active = true
			_haoke_tank_elapsed = 0.0
			_play_enemy_voice("attack")
			_haoke_tank_direction = (target.global_position - global_position).normalized()
			_haoke_tank_target_position = target.global_position
			if is_inside_tree() and is_instance_valid(_navigation_agent):
				_navigation_agent.target_position = _haoke_tank_target_position
				_navigation_target = null
				_navigation_refresh_timer = 0.25
			_haoke_tank_hit = false
			_haoke_tank_cooldown = float(_boss_config_extra.get("tankCDTime", 8.0))
			velocity.y = 10.0
	if not _haoke_tank_active:
		return false
	_haoke_tank_elapsed += delta
	if not is_on_floor():
		velocity.y -= gravity * delta
	var tank_speed_ratio := float(_boss_config_extra.get("rushSpeedRatio", 5.0))
	var tank_offset := _haoke_tank_target_position - global_position
	tank_offset.y = 0.0
	var tank_direction := tank_offset.normalized() if tank_offset.length_squared() > 0.001 else _haoke_tank_direction
	if is_instance_valid(_navigation_agent) and not _navigation_agent.is_navigation_finished():
		var next_tank_point := _navigation_agent.get_next_path_position()
		var tank_path_direction := next_tank_point - global_position
		tank_path_direction.y = 0.0
		if tank_path_direction.length_squared() > 0.001:
			tank_direction = tank_path_direction.normalized()
	velocity.x = tank_direction.x * move_speed * tank_speed_ratio
	velocity.z = tank_direction.z * move_speed * tank_speed_ratio
	if not _haoke_tank_hit and global_position.distance_to(_haoke_tank_target_position) < 1.0:
		_damage_target(attack_damage * float(_boss_config_extra.get("tankDmgRatio", 1.0)))
		_haoke_tank_hit = true
	if _haoke_tank_hit or _haoke_tank_elapsed >= 2.0:
		_haoke_tank_active = false
		# HaokeTankState.OnTankSkillOver applies a backwards/upward VelocityChange impulse.
		velocity = -global_transform.basis.z * 5.0 + Vector3.UP * 7.0
		attack_timer = attack_interval
	return true

func _start_boss_rush(direction: Vector3, speed_ratio: float = 3.2, duration: float = 1.25, cooldown: float = 8.0, damage_ratio: float = 1.8, hit_radius: float = 3.5) -> void:
	_boss_rushing = true
	_boss_rush_direction = direction.normalized()
	_play_enemy_voice("attack")
	var rush_start_position := global_position if is_inside_tree() else position
	_boss_rush_target_position = rush_start_position + direction
	if is_instance_valid(target):
		_boss_rush_target_position = target.global_position if target.is_inside_tree() else target.position
	if is_inside_tree() and is_instance_valid(_navigation_agent):
		_navigation_agent.target_position = _boss_rush_target_position
		_navigation_target = null
		_navigation_refresh_timer = 0.25
	_boss_rush_speed_ratio = speed_ratio
	_boss_rush_damage_ratio = damage_ratio
	_boss_rush_hit_radius = hit_radius
	_boss_rush_timer = duration
	_boss_skill_timer = cooldown

