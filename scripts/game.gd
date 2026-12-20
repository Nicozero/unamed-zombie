extends Node3D

const PlayerScript = preload("res://scripts/player.gd")
const PickupDropManagerScript = preload("res://scripts/pickup_drop_manager.gd")
const WorldPickupScript = preload("res://scripts/world_pickup.gd")
const ZombieScript = preload("res://scripts/zombie.gd")
const MiantuanProjectileScript = preload("res://scripts/miantuan_projectile.gd")
const HaokeProjectileScript = preload("res://scripts/haoke_projectile.gd")
const SharkProjectileScript = preload("res://scripts/shark_projectile.gd")
const HalloweenProjectileScript = preload("res://scripts/halloween_projectile.gd")
const EnemyBallisticProjectileScript = preload("res://scripts/enemy_ballistic_projectile.gd")
const HudScript = preload("res://scripts/hud.gd")
const EnemyCatalog = preload("res://scripts/enemy_catalog.gd")
const NpcCatalog = preload("res://scripts/npc_catalog.gd")
const NpcResourceWaveCatalog = preload("res://scripts/npc_resource_wave_catalog.gd")
const ResourceWorkerScript = preload("res://scripts/resource_worker.gd")
const NpcResourcesMissionScript = preload("res://scripts/npc_resources_mission.gd")
const RuntimeNavigationBuilder = preload("res://scripts/runtime_navigation_builder.gd")
const RescueFollowerScript = preload("res://scripts/rescue_follower.gd")
const WeaponCatalog = preload("res://scripts/weapon_catalog.gd")
const SideQuestCatalogScript = preload("res://scripts/side_quest_catalog.gd")
const AvatarCatalogScript = preload("res://scripts/avatar_catalog.gd")
const DEFAULT_MAP_SPAWNS_PATH := "res://data/maps/com2_easy_1_spawns.json"
const JunkyardMapBuilder = preload("res://scripts/junkyard_map_builder.gd")
const DepotMapBuilder = preload("res://scripts/depot_map_builder.gd")
const ChurchMapBuilder = preload("res://scripts/church_map_builder.gd")
const Com2Zero1MapBuilder = preload("res://scripts/com2_zero_1_map_builder.gd")
const Com2Normal1MapBuilder = preload("res://scripts/com2_normal_1_map_builder.gd")
const Com2Normal2MapBuilder = preload("res://scripts/com2_normal_2_map_builder.gd")
const Com2Normal3MapBuilder = preload("res://scripts/com2_normal_3_map_builder.gd")
const LabBossMapBuilder = preload("res://scripts/lab_boss_map_builder.gd")
const Com2EasyVariantMapBuilder = preload("res://scripts/com2_easy_variant_map_builder.gd")
const LabArenaMapBuilder = preload("res://scripts/lab_arena_map_builder.gd")
const StreetMapBuilder = preload("res://scripts/street_map_builder.gd")
const LAB_STANDALONE_MAPS := {
	"labdefend1": "res://data/maps/lab_defend_01_spawns.json",
	"labdefend2": "res://data/maps/lab_defend_02_spawns.json",
	"labkill1": "res://data/maps/lab_kill_01_spawns.json",
	"labkill2": "res://data/maps/lab_kill_02_spawns.json",
	"labkill3": "res://data/maps/lab_kill_03_spawns.json"
}
var map_spawns_path := DEFAULT_MAP_SPAWNS_PATH
const MapBuilder = preload("res://scripts/com2_easy_1_map_builder.gd")
const CampaignDirectorScript = preload("res://scripts/campaign_director.gd")
const SaveManagerScript = preload("res://scripts/save_manager.gd")

const STANDARD_ENEMY_HP := 55.0
const STANDARD_ENEMY_DPS := 9.0

var player
var hud: CanvasLayer
var pickup_drop_manager = PickupDropManagerScript.new()
var pickup_rng := RandomNumberGenerator.new()
var wave := 0
var kills := 0
var cash := 0
var vouchers := 0
var crystals := 0
var owned_weapons: Array[String] = ["MP5"]
var alive_zombies := 0
var spawn_plan: Array = []
var spawn_group_index := 0
var spawn_group_remaining := 0
var spawn_group_waiting := false
var spawn_timer := 0.0
var intermission := 3.0
var game_over := false
var map_spawns: Dictionary = {}
var map_root: Node3D
var active_map_scene := ""
var bosses_remaining := 0
var pending_boss_death_completions: Dictionary = {}
var campaign: CampaignDirector
var extraction_marker: MeshInstance3D
var rescue_npc: Node3D
var wave_cleared := false
var saved_progress: Dictionary = {}
var save_timer := 0.0
var daily_challenge_mode := false
var endless_mode := false
var endless_day_level := 30
var endless_day_timer := 0.0
var endless_mission_time := 0.0
var endless_spawn_timer := 0.75
var endless_spawn_rate := 0.75
var endless_max_enemy_count := 12
var endless_boss_spawned_day := -1
var daily_challenge_level := 1
var daily_challenge_crazy := false
var daily_challenge_loops_remaining := 1
var boss_minion_spawn_plan: Array = []
var boss_wave_loop_timer := 0.0
var selected_avatar_name := "Human"
var selected_skill_level := 1
var skill_level_was_overridden := false
var saved_skill_levels: Dictionary = {}
var saved_avatar_progress: Dictionary = {}
var side_quest_mode := false
var side_quest_level := 1
var side_quest_use_spare := false
var active_side_quest: Dictionary = {}
var side_quest_timer := 90.0
var side_quest_start_delay := 0.0
var side_quest_started := false
var side_quest_target_kills := 0
var side_quest_kills := 0
var side_quest_spawn_delay := 1.0
var side_quest_wave_loop_timer := 0.0
var supply_cache: MeshInstance3D
var resource_worker: Node3D
var resource_mission: Node
var resource_pickup_marker: Node3D
var resource_home_marker: Node3D
var resource_spawn_active := false
var resource_spawn_phase := "idle"
var resource_spawn_timer := 0.0
var resource_spawn_entries: Array = []
var resource_spawn_entry_index := 0
var resource_spawn_remaining := 0
var resource_spawn_type := ""
var resource_spawn_kind := "grave"
var standalone_map_name := ""

func _ready() -> void:
	pickup_rng.randomize()
	EnemyCatalog.load_all()
	NpcCatalog.load_all()
	NpcResourceWaveCatalog.load_all()
	WeaponCatalog.load_all()
	QuestCatalog.load_all()
	SideQuestCatalogScript.load_all()
	AvatarCatalogScript.load_all()
	_parse_game_mode_arguments()
	saved_progress = SaveManagerScript.load_progress()
	cash = int(saved_progress.get("cash", 0))
	vouchers = int(saved_progress.get("vouchers", 0))
	crystals = int(saved_progress.get("crystals", 0))
	saved_skill_levels = saved_progress.get("skill_levels", {}).duplicate(true) if saved_progress.get("skill_levels", {}) is Dictionary else {}
	saved_avatar_progress = saved_progress.get("avatar_progress", {}).duplicate(true) if saved_progress.get("avatar_progress", {}) is Dictionary else {}
	if not skill_level_was_overridden:
		selected_skill_level = maxi(1, int(saved_skill_levels.get(selected_avatar_name, 1)))
	kills = int(saved_progress.get("kills", 0))
	wave = maxi(0, int(saved_progress.get("wave", 0)) - 1)
	if daily_challenge_mode or side_quest_mode:
		wave = 0
	owned_weapons.clear()
	for saved_weapon in saved_progress.get("owned_weapons", ["MP5"]):
		if saved_weapon is String and not owned_weapons.has(saved_weapon):
			owned_weapons.append(saved_weapon)
	if owned_weapons.is_empty():
		owned_weapons.append("MP5")
	campaign = CampaignDirectorScript.new()
	campaign.mission_started.connect(_on_campaign_started)
	campaign.mission_updated.connect(_on_campaign_updated)
	campaign.mission_completed.connect(_on_campaign_completed)
	for completed_level in saved_progress.get("completed_campaign_levels", []):
		campaign.completed_levels.append(int(completed_level))
	_load_map_spawns()
	_build_world()
	_build_map_blockout()
	player = PlayerScript.new()
	player.name = "Player"
	add_child(player)
	player.global_position = _vector3_from_data(map_spawns.get("player_spawn", [0.0, 0.0, 5.0]))
	var saved_inventory = saved_progress.get("weapon_inventory", {})
	player.weapon_inventory = saved_inventory.duplicate(true) if saved_inventory is Dictionary else {}
	var saved_weapon_id := str(saved_progress.get("current_weapon", "MP5"))
	if not owned_weapons.has(saved_weapon_id):
		saved_weapon_id = "MP5"
	player.current_weapon_id = ""
	player.setup_weapon(WeaponCatalog.get_weapon(saved_weapon_id))
	player.configure_avatar(AvatarCatalogScript.get_avatar(selected_avatar_name))
	player.apply_avatar_progression(saved_avatar_progress.get(selected_avatar_name, {}))
	player.configure_skill(AvatarCatalogScript.get_skill_for_avatar(selected_avatar_name), selected_skill_level)
	player.add_to_group("player")
	player.health = clampf(float(saved_progress.get("health", player.max_health)), 1.0, player.max_health)
	player.died.connect(_on_player_died)
	hud = HudScript.new()
	add_child(hud)
	_start_next_wave()
	if daily_challenge_mode and is_instance_valid(hud):
		hud.update_objective("DAILY CHALLENGE %02d / 26" % daily_challenge_level)
	_save_progress()


func _parse_game_mode_arguments() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--skill-level="):
			selected_skill_level = clampi(int(argument.trim_prefix("--skill-level=")), 1, 20)
			skill_level_was_overridden = true
		elif argument.begins_with("--avatar="):
			var requested_avatar := argument.trim_prefix("--avatar=")
			if AvatarCatalogScript.avatar_configs.has(requested_avatar):
				selected_avatar_name = requested_avatar
			else:
				push_warning("Unknown avatar %s; using Human." % requested_avatar)
		elif argument == "--mode=daily":
			daily_challenge_mode = true
		elif argument == "--crazy-daily":
			daily_challenge_crazy = true
		elif argument.begins_with("--daily-level="):
			daily_challenge_level = clampi(int(argument.trim_prefix("--daily-level=")), 1, 26)
		elif argument == "--mode=side-quest":
			side_quest_mode = true
		elif argument.begins_with("--side-quest-level="):
			side_quest_level = maxi(1, int(argument.trim_prefix("--side-quest-level=")))
		elif argument == "--side-quest-spare":
			side_quest_use_spare = true
		elif argument.begins_with("--map="):
			standalone_map_name = argument.trim_prefix("--map=").to_lower()

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or game_over:
		return
	if event.keycode == KEY_B:
		_buy_next_weapon()
	elif event.keycode == KEY_U:
		_upgrade_avatar_skill()
	elif event.keycode == KEY_H:
		_upgrade_avatar_stat("hp")
	elif event.keycode == KEY_J:
		_upgrade_avatar_stat("damage")
	elif event.keycode == KEY_K:
		_upgrade_avatar_stat("armor")
	elif event.keycode == KEY_L:
		_upgrade_avatar_level()
	elif event.keycode == KEY_V:
		_buy_ammo(false)
	elif event.keycode == KEY_N:
		_buy_ammo(true)
	elif event.keycode == KEY_O:
		_upgrade_weapon("damage")
	elif event.keycode == KEY_P:
		_upgrade_weapon("frequency")
	elif event.keycode == KEY_C:
		_upgrade_weapon("clip")
	elif event.keycode == KEY_X:
		_upgrade_weapon("range")
	elif event.keycode == KEY_Z:
		_upgrade_weapon("stretch")
	elif event.keycode == KEY_E:
		_try_extract()
	elif event.keycode >= KEY_1 and event.keycode <= KEY_9:
		var slot := int(event.keycode - KEY_1)
		if slot < owned_weapons.size():
			_equip_weapon(owned_weapons[slot])

func _process(delta: float) -> void:
	if game_over:
		return
	save_timer += delta
	if endless_mode:
		_process_endless_mode(delta)
	elif side_quest_mode and not active_side_quest.is_empty() and int(active_side_quest.get("mode", 0)) == 2:
		if not side_quest_started:
			side_quest_start_delay = maxf(0.0, side_quest_start_delay - delta)
			if side_quest_start_delay <= 0.0:
				side_quest_started = true
			if is_instance_valid(hud):
				hud.update_objective("SURVIVE: %02d SECONDS — KILLS %d/%d" % [ceili(side_quest_timer), side_quest_kills, side_quest_target_kills])
			return
		side_quest_timer = maxf(0.0, side_quest_timer - delta)
		if is_instance_valid(hud):
			hud.update_objective("SURVIVE: %02d SECONDS — KILLS %d/%d" % [ceili(side_quest_timer), side_quest_kills, side_quest_target_kills])
		if side_quest_timer <= 0.0:
			if side_quest_kills >= side_quest_target_kills:
				_complete_side_quest()
			else:
				_fail_side_quest()
			return
	if save_timer >= 10.0:
		save_timer = 0.0
		_save_progress()
	if side_quest_mode and int(active_side_quest.get("mode", 0)) == 3:
		_process_resource_wave_spawning(delta)
	elif spawn_group_remaining > 0:
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			if daily_challenge_mode and alive_zombies >= 12:
				spawn_timer = 2.0
				return
			if side_quest_mode and int(active_side_quest.get("mode", 0)) == 1 and alive_zombies >= 8:
				spawn_timer = 0.3
				return
			if side_quest_mode and int(active_side_quest.get("mode", 0)) == 2 and alive_zombies >= 16:
				spawn_timer = 0.3
				return
			if _is_boss_mission_active() and alive_zombies >= 8:
				spawn_timer = 1.0
				return
			var group: Dictionary = spawn_plan[spawn_group_index]
			var is_boss := bool(group.get("boss", false))
			_spawn_zombie(str(group.get("type", "Zombie")), str(group.get("spawn", "grave")), is_boss)
			spawn_group_remaining -= 1
			spawn_timer = 1.0 if daily_challenge_mode else (side_quest_spawn_delay if side_quest_mode and int(active_side_quest.get("mode", 0)) == 2 else (0.2 if side_quest_mode and int(active_side_quest.get("mode", 0)) == 1 else (0.3 if _is_boss_mission_active() else 0.55)))
			if spawn_group_remaining <= 0:
				spawn_group_index += 1
				_advance_spawn_plan()
	elif spawn_group_index < spawn_plan.size():
		_advance_spawn_plan()
	elif side_quest_mode and int(active_side_quest.get("mode", 0)) == 2 and side_quest_started and side_quest_timer > 0.0:
		side_quest_wave_loop_timer -= delta
		if side_quest_wave_loop_timer <= 0.0:
			spawn_plan = EnemyCatalog.get_campaign_wave(side_quest_level, false)
			spawn_group_index = 0
			spawn_group_remaining = 0
			spawn_group_waiting = false
			_advance_spawn_plan()
			spawn_timer = 0.0
	elif _is_boss_mission_active() and not boss_minion_spawn_plan.is_empty():
		boss_wave_loop_timer -= delta
		if boss_wave_loop_timer <= 0.0:
			spawn_plan = boss_minion_spawn_plan.duplicate(true)
			spawn_group_index = 0
			spawn_group_remaining = 0
			spawn_group_waiting = false
			_advance_spawn_plan()
			spawn_timer = 0.0
	elif alive_zombies == 0:
		intermission -= delta
		if intermission <= 0.0:
			intermission = 4.0
			_start_next_wave()
	if is_instance_valid(rescue_npc) and campaign != null and campaign.rescue_person_found and is_instance_valid(player) and not bool(rescue_npc.get("is_dead")):
		rescue_npc.call("follow_target", player, delta)
	if is_instance_valid(hud) and is_instance_valid(player):
		hud.update_status(wave, kills, alive_zombies, player.health, player.ammo, player.reserve_ammo, player.weapon_name, cash, owned_weapons.size(), str(player.skill_config.get("showName", player.avatar_skill_name)), player.skill_level, int(player.skill_config.get("maxLevel", 20)), player.skill_cooldown, player.avatar_hp_level, player.avatar_damage_level, player.avatar_armor_level, player.avatar_level, player.combo_tier, player.combo_value, player.get_combo_limit(), vouchers, crystals)
		hud.update_boss_status(_get_active_boss())
		if is_instance_valid(extraction_marker):
			extraction_marker.visible = campaign != null and campaign.rescue_ready

func _load_map_spawns() -> void:
	map_spawns_path = DEFAULT_MAP_SPAWNS_PATH
	if standalone_map_name == "easy2":
		map_spawns_path = "res://data/maps/com2_easy_2_spawns.json"
	elif standalone_map_name == "easy3":
		map_spawns_path = "res://data/maps/com2_easy_3_spawns.json"
	elif standalone_map_name == "hard1":
		map_spawns_path = "res://data/maps/com2_hard_1_spawns.json"
	elif standalone_map_name.begins_with("kill"):
		map_spawns_path = "res://data/maps/com2_kill_%s_spawns.json" % standalone_map_name.trim_prefix("kill")
	elif LAB_STANDALONE_MAPS.has(standalone_map_name):
		map_spawns_path = LAB_STANDALONE_MAPS[standalone_map_name]
	elif standalone_map_name == "street":
		map_spawns_path = "res://data/maps/street_spawns.json"
	elif standalone_map_name == "tutorial":
		map_spawns_path = "res://data/maps/game_tutorial_spawns.json"
	_load_map_data(map_spawns_path)

func _load_map_data(path: String) -> void:
	if not FileAccess.file_exists(path):
		push_warning("Map spawn data missing at %s; using fallback arena spawns." % path)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		map_spawns = parsed
		active_map_scene = str(map_spawns.get("source_scene", ""))
	else:
		push_error("Map spawn data is not a JSON object.")

func _build_map_blockout() -> void:
	map_root = Node3D.new()
	map_root.name = "MapGeometry"
	add_child(map_root)
	_create_map_floor(map_root)
	_build_selected_map(map_root)

func _create_map_floor(parent: Node3D) -> void:
	var floor_body := StaticBody3D.new()
	floor_body.name = "ArenaFloor"
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	var arena_size := _vector3_from_data(map_spawns.get("arena_size", [76.0, 0.0, 61.0]))
	var arena_center := _vector3_from_data(map_spawns.get("arena_center", [5.0, 0.0, -18.0]))
	plane.size = Vector2(arena_size.x, arena_size.z)
	floor_body.position = arena_center
	floor_mesh.mesh = plane
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.16, 0.19, 0.17)
	floor_mat.roughness = 1.0
	floor_mesh.material_override = floor_mat
	floor_body.add_child(floor_mesh)
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(arena_size.x, 0.2, arena_size.z)
	floor_shape.shape = box
	floor_shape.position.y = -0.1
	floor_body.add_child(floor_shape)
	parent.add_child(floor_body)

func _build_selected_map(parent: Node3D) -> void:
	if active_map_scene.ends_with("/Junkyard.unity"):
		JunkyardMapBuilder.build(parent, map_spawns)
	elif active_map_scene.ends_with("/Depot.unity"):
		DepotMapBuilder.build(parent, map_spawns)
	elif active_map_scene.ends_with("/Church.unity"):
		ChurchMapBuilder.build(parent, map_spawns)
	elif active_map_scene.ends_with("/COM2_ZERO_1.unity"):
		Com2Zero1MapBuilder.build(parent, map_spawns)
	elif active_map_scene.ends_with("/COM2_NORMAL_1.unity"):
		Com2Normal1MapBuilder.build(parent, map_spawns)
	elif active_map_scene.ends_with("/COM2_NORMAL_2.unity"):
		Com2Normal2MapBuilder.build(parent, map_spawns)
	elif active_map_scene.ends_with("/COM2_NORMAL_3.unity"):
		Com2Normal3MapBuilder.build(parent, map_spawns)
	elif active_map_scene.ends_with("/Lab_Boss_01.unity") or active_map_scene.ends_with("/Lab_Boss_02.unity"):
		LabBossMapBuilder.build(parent, map_spawns)
	elif active_map_scene.ends_with("/COM2_EASY_2.unity") or active_map_scene.ends_with("/COM2_EASY_3.unity") or active_map_scene.ends_with("/COM2_HARD_1.unity") or active_map_scene.contains("/COM2_KILL_"):
		Com2EasyVariantMapBuilder.build(parent, map_spawns)
	elif active_map_scene.contains("/Lab_"):
		LabArenaMapBuilder.build(parent, map_spawns)
	elif active_map_scene.ends_with("/Street.unity") or active_map_scene.ends_with("/GameTutorial.unity"):
		StreetMapBuilder.build(parent, map_spawns)
	else:
		MapBuilder.build(parent, map_spawns)

func _select_standalone_map(map_name: String) -> bool:
	var map_path := ""
	match map_name.to_lower():
		"easy2":
			map_path = "res://data/maps/com2_easy_2_spawns.json"
			standalone_map_name = "easy2"
		"easy3":
			map_path = "res://data/maps/com2_easy_3_spawns.json"
			standalone_map_name = "easy3"
		"hard1":
			map_path = "res://data/maps/com2_hard_1_spawns.json"
			standalone_map_name = "hard1"
		"kill1", "kill2", "kill3", "kill4", "kill5", "kill6":
			map_path = "res://data/maps/com2_kill_%s_spawns.json" % map_name.to_lower().trim_prefix("kill")
			standalone_map_name = map_name.to_lower()
		"labdefend1", "labdefend2", "labkill1", "labkill2", "labkill3":
			map_path = LAB_STANDALONE_MAPS[map_name.to_lower()]
			standalone_map_name = map_name.to_lower()
		"street":
			map_path = "res://data/maps/street_spawns.json"
			standalone_map_name = "street"
		"tutorial":
			map_path = "res://data/maps/game_tutorial_spawns.json"
			standalone_map_name = "tutorial"
		_:
			return false
	_load_map_data(map_path)
	if map_spawns.is_empty():
		return false
	map_spawns_path = map_path
	if is_instance_valid(map_root):
		map_root.queue_free()
	map_root = Node3D.new()
	map_root.name = "MapGeometry_" + map_name.to_upper()
	add_child(map_root)
	_create_map_floor(map_root)
	_build_selected_map(map_root)
	if is_instance_valid(player):
		player.global_position = _vector3_from_data(map_spawns.get("player_spawn", [0.0, 0.0, 5.0]))
		player.velocity = Vector3.ZERO
	return true

func _ensure_map_for_quest(quest: Dictionary) -> void:
	if not standalone_map_name.is_empty():
		return
	var scene_name := str(quest.get("scene", ""))
	var map_path := ""
	match scene_name:
		"Junkyard":
			map_path = "res://data/maps/junkyard_spawns.json"
		"Depot":
			map_path = "res://data/maps/depot_spawns.json"
		"Church":
			map_path = "res://data/maps/church_spawns.json"
		"COM2_ZERO_1":
			map_path = "res://data/maps/com2_zero_1_spawns.json"
		"COM2_NORMAL_1":
			map_path = "res://data/maps/com2_normal_1_spawns.json"
		"COM2_NORMAL_2":
			map_path = "res://data/maps/com2_normal_2_spawns.json"
		"COM2_NORMAL_3":
			map_path = "res://data/maps/com2_normal_3_spawns.json"
		"Lab_Boss_01":
			map_path = "res://data/maps/lab_boss_01_spawns.json"
		"Lab_Boss_02":
			map_path = "res://data/maps/lab_boss_02_spawns.json"
		"COM2_EASY_1":
			map_path = DEFAULT_MAP_SPAWNS_PATH
		"COM2_EASY_2":
			map_path = "res://data/maps/com2_easy_2_spawns.json"
		"COM2_EASY_3":
			map_path = "res://data/maps/com2_easy_3_spawns.json"
		"COM2_HARD_1":
			map_path = "res://data/maps/com2_hard_1_spawns.json"
		"COM2_KILL_1", "COM2_KILL_2", "COM2_KILL_3", "COM2_KILL_4", "COM2_KILL_5", "COM2_KILL_6":
			map_path = "res://data/maps/com2_kill_%s_spawns.json" % scene_name.trim_prefix("COM2_KILL_").to_lower()
		"Lab_Defend_01":
			map_path = "res://data/maps/lab_defend_01_spawns.json"
		"Lab_Defend_02":
			map_path = "res://data/maps/lab_defend_02_spawns.json"
		"Lab_Kill_01":
			map_path = "res://data/maps/lab_kill_01_spawns.json"
		"Lab_Kill_02":
			map_path = "res://data/maps/lab_kill_02_spawns.json"
		"Lab_Kill_03":
			map_path = "res://data/maps/lab_kill_03_spawns.json"
		_:
			return
	if active_map_scene.ends_with("/" + scene_name + ".unity"):
		return
	_load_map_data(map_path)
	if not active_map_scene.ends_with("/" + scene_name + ".unity"):
		return
	if is_instance_valid(map_root):
		map_root.queue_free()
	map_root = Node3D.new()
	map_root.name = "MapGeometry_" + scene_name
	add_child(map_root)
	_create_map_floor(map_root)
	_build_selected_map(map_root)
	if is_instance_valid(player):
		player.global_position = _vector3_from_data(map_spawns.get("player_spawn", [0.0, 0.0, 5.0]))
		player.velocity = Vector3.ZERO

func _vector3_from_data(value: Array) -> Vector3:
	if value.size() < 3:
		return Vector3.ZERO
	return Vector3(float(value[0]), float(value[1]), float(value[2]))

func _build_world() -> void:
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

func _start_endless_mode() -> void:
	wave = 30
	endless_day_level = 30
	endless_day_timer = 0.0
	endless_mission_time = 0.0
	endless_spawn_rate = 0.75
	endless_spawn_timer = 0.75
	endless_max_enemy_count = 12
	endless_boss_spawned_day = -1
	bosses_remaining = 0
	spawn_plan.clear()
	spawn_group_index = 0
	spawn_group_remaining = 0
	_ensure_runtime_navigation()
	if is_instance_valid(hud):
		hud.update_objective("ENDLESS DAY 30")

func _process_endless_mode(delta: float) -> void:
	endless_mission_time += delta
	endless_day_timer += delta
	if endless_day_timer >= 45.0:
		endless_day_timer -= 45.0
		endless_day_level += 5
		wave = endless_day_level
		var parameters := EnemyCatalog.get_endless_spawn_parameters(endless_day_level)
		endless_max_enemy_count = int(parameters.get("max_enemies", 12))
		endless_spawn_rate = float(parameters.get("spawn_rate", 0.75))
		if is_instance_valid(hud):
			hud.update_objective("ENDLESS DAY %d" % endless_day_level)
		_spawn_endless_boss_wave(endless_day_level)
	endless_spawn_timer -= delta
	if endless_spawn_timer > 0.0:
		return
	var capped_enemy_count := _get_endless_normal_enemy_count()
	if capped_enemy_count >= endless_max_enemy_count:
		endless_spawn_timer = 1.0
		return
	var wave_entries := EnemyCatalog.get_endless_wave(endless_day_level)
	if wave_entries.is_empty():
		endless_spawn_timer = 1.0
		return
	var selected_entry: Dictionary = wave_entries[randi_range(0, wave_entries.size() - 1)]
	_spawn_zombie(str(selected_entry.get("type", "Zombie")), str(selected_entry.get("spawn", "grave")), false)
	endless_spawn_timer = endless_spawn_rate

func _get_endless_normal_enemy_count() -> int:
	var count := 0
	for enemy in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(enemy) and not bool(enemy.get("is_dead")) and not bool(enemy.get("is_boss")):
			count += 1
	return count

func _spawn_endless_boss_wave(day_level: int) -> void:
	if endless_boss_spawned_day == day_level:
		return
	var boss_groups := EnemyCatalog.get_endless_boss_wave(day_level)
	if boss_groups.is_empty():
		return
	endless_boss_spawned_day = day_level
	var boss_types: Array[String] = []
	for group in boss_groups:
		var enemy_type := str(group.get("type", ""))
		if not enemy_type.is_empty() and not boss_types.has(enemy_type):
			boss_types.append(enemy_type)
	_spawn_endless_bosses(boss_types)

func _spawn_endless_bosses(boss_types: Array[String]) -> void:
	for index in range(boss_types.size()):
		if game_over:
			return
		_spawn_zombie(boss_types[index], "grave", true)
		if index < boss_types.size() - 1:
			await get_tree().create_timer(3.0).timeout

func _start_next_wave() -> void:
	if endless_mode:
		_start_endless_mode()
		return
	wave += 1
	boss_minion_spawn_plan.clear()
	boss_wave_loop_timer = 0.0
	wave_cleared = false
	bosses_remaining = 0
	if daily_challenge_mode:
		if wave == 1:
			daily_challenge_loops_remaining = 2 if daily_challenge_crazy else 1
		spawn_plan = EnemyCatalog.get_daily_wave(daily_challenge_level, daily_challenge_crazy)
	elif side_quest_mode:
		active_side_quest = SideQuestCatalogScript.get_order(side_quest_level, side_quest_use_spare)
		if active_side_quest.is_empty():
			game_over = true
			if is_instance_valid(hud):
				hud.show_message("SIDE QUEST DATA UNAVAILABLE")
			return
		side_quest_timer = 90.0
		side_quest_start_delay = 0.0
		side_quest_started = false
		side_quest_target_kills = 0
		side_quest_kills = 0
		side_quest_spawn_delay = 1.0
		side_quest_wave_loop_timer = 0.0
		_ensure_map_for_quest(active_side_quest)
		var side_mode := int(active_side_quest.get("mode", 0))
		if side_mode == 4:
			campaign.active_quest = active_side_quest.duplicate(true)
			campaign.rescue_ready = false
			campaign.rescue_person_found = false
			_on_campaign_started(active_side_quest)
		elif side_mode == 3:
			if not is_instance_valid(resource_mission):
				resource_mission = NpcResourcesMissionScript.new()
				resource_mission.name = "NPCResourceMission"
				add_child(resource_mission)
				resource_mission.connect("mission_completed", _complete_side_quest)
				resource_mission.connect("progress_changed", _on_resource_mission_progress)
				if not resource_mission.call("start_mission", side_quest_level):
					game_over = true
					if is_instance_valid(hud):
						hud.show_message("RESOURCE MISSION DATA UNAVAILABLE")
					return
				_create_resource_worker()
				_start_resource_enemy_loop()
			spawn_plan = []
		else:
			if side_mode == 2:
				var time_parameters := SideQuestCatalogScript.get_time_mission_parameters(side_quest_level)
				side_quest_timer = float(time_parameters.get("duration", 60.0))
				side_quest_target_kills = int(time_parameters.get("target_kills", 20))
				side_quest_spawn_delay = float(time_parameters.get("spawn_delay", 1.0))
				side_quest_start_delay = 4.5
				side_quest_wave_loop_timer = EnemyCatalog.normal_wave_interval
				spawn_plan = EnemyCatalog.get_campaign_wave(side_quest_level, false)
			elif side_mode == 5:
				var side_boss := str(active_side_quest.get("boss", ""))
				boss_minion_spawn_plan = EnemyCatalog.get_campaign_boss_wave(side_quest_level)
				spawn_plan = []
				if not side_boss.is_empty() and side_boss != "0":
					spawn_plan.append({"type": side_boss, "count": 1, "spawn": "grave", "boss": true})
					bosses_remaining += 1
				spawn_plan.append_array(boss_minion_spawn_plan.duplicate(true))
			else:
				spawn_plan = EnemyCatalog.get_cleaner_wave(side_quest_level) if side_mode == 1 else EnemyCatalog.get_campaign_wave(side_quest_level, false)
		if spawn_plan.is_empty() and side_mode != 3:
			game_over = true
			if is_instance_valid(hud):
				hud.show_message("SIDE QUEST WAVE DATA UNAVAILABLE")
			return
	else:
		var quest_data := QuestCatalog.get_quest(wave)
		_ensure_map_for_quest(quest_data)
		var quest := campaign.begin_for_wave(wave)
		if not quest.is_empty() and campaign.is_boss_mission():
			boss_minion_spawn_plan = EnemyCatalog.get_campaign_boss_wave(wave)
			spawn_plan = [{"type": campaign.get_boss_to_spawn(), "count": 1, "spawn": "grave", "boss": true}]
			spawn_plan.append_array(boss_minion_spawn_plan.duplicate(true))
			bosses_remaining += 1
		else:
			spawn_plan = EnemyCatalog.get_campaign_wave(wave, false)
		var boss_groups := EnemyCatalog.get_endless_boss_wave(wave)
		for boss_group in boss_groups:
			var marked_group: Dictionary = boss_group.duplicate(true)
			marked_group["boss"] = true
			bosses_remaining += int(marked_group.get("count", 1))
			spawn_plan.append(marked_group)
			_ensure_runtime_navigation()
	spawn_group_index = 0
	spawn_group_remaining = 0
	spawn_group_waiting = false
	spawn_timer = 0.25
	intermission = 4.0
	if not (side_quest_mode and int(active_side_quest.get("mode", 0)) == 3):
		_advance_spawn_plan()
	if side_quest_mode and int(active_side_quest.get("mode", 0)) == 2:
		spawn_timer = 0.0
	if is_instance_valid(hud):
		if side_quest_mode:
			if int(active_side_quest.get("mode", 0)) == 3 and is_instance_valid(resource_mission):
				hud.update_objective("RECOVER SUPPLIES: " + str(resource_mission.call("get_progress_text")))
			else:
				hud.update_objective("SIDE QUEST %02d — %s" % [side_quest_level, str(active_side_quest.get("description", "OBJECTIVE")).to_upper()])
			hud.show_message("SIDE QUEST %02d" % side_quest_level)
		else:
			hud.show_message("BOSS WAVE %02d" % wave if bosses_remaining > 0 else "WAVE %02d" % wave)

func _advance_spawn_plan() -> void:
	while spawn_group_index < spawn_plan.size():
		var group: Dictionary = spawn_plan[spawn_group_index]
		spawn_group_remaining = int(group.get("count", 1))
		if spawn_group_remaining > 0:
			if side_quest_mode and int(active_side_quest.get("mode", 0)) == 2:
				spawn_timer = side_quest_spawn_delay if spawn_group_index == 0 else EnemyCatalog.normal_line_interval
			elif _is_boss_mission_active():
				if spawn_group_index == 0:
					spawn_timer = 0.0
				elif spawn_group_index == 1:
					spawn_timer = 1.0
				else:
					spawn_timer = EnemyCatalog.boss_line_interval
			elif daily_challenge_mode:
				spawn_timer = 1.0 if spawn_group_index == 0 else (EnemyCatalog.crazy_daily_line_interval if daily_challenge_crazy else EnemyCatalog.daily_line_interval)
			elif side_quest_mode and int(active_side_quest.get("mode", 0)) == 1:
				spawn_timer = 0.2 if spawn_group_index == 0 else EnemyCatalog.normal_line_interval * 0.5
			else:
				spawn_timer = 0.3 if side_quest_mode and int(active_side_quest.get("mode", 0)) == 3 else 0.35
			return
		spawn_group_index += 1
	if spawn_group_index >= spawn_plan.size() and side_quest_mode and int(active_side_quest.get("mode", 0)) == 2 and side_quest_started:
		side_quest_wave_loop_timer = EnemyCatalog.normal_wave_interval
	elif spawn_group_index >= spawn_plan.size() and _is_boss_mission_active() and not boss_minion_spawn_plan.is_empty():
		boss_wave_loop_timer = EnemyCatalog.boss_wave_interval
	elif spawn_group_index >= spawn_plan.size() and alive_zombies == 0:
		intermission = NpcResourceWaveCatalog.wave_interval if side_quest_mode and int(active_side_quest.get("mode", 0)) == 3 else 3.0

func _start_resource_enemy_loop() -> void:
	resource_spawn_active = true
	resource_spawn_phase = "initial_wait"
	resource_spawn_timer = 1.0
	resource_spawn_entries.clear()
	resource_spawn_entry_index = 0
	resource_spawn_remaining = 0
	resource_spawn_type = ""
	resource_spawn_kind = "grave"

func _process_resource_wave_spawning(delta: float) -> void:
	if not resource_spawn_active or not is_instance_valid(resource_mission) or bool(resource_mission.get("is_finished")):
		return
	resource_spawn_timer -= delta
	if resource_spawn_timer > 0.0:
		return
	if resource_spawn_phase == "initial_wait" or resource_spawn_phase == "wave_wait":
		var wave_data: Dictionary = resource_mission.get("selected_wave") if resource_spawn_phase == "initial_wait" else NpcResourceWaveCatalog.get_random_wave_for_day(side_quest_level)
		resource_mission.set("selected_wave", wave_data)
		resource_spawn_entries = wave_data.get("spawn_info_list", [])
		resource_spawn_entry_index = 0
		resource_spawn_remaining = 0
		resource_spawn_phase = "entry"
		resource_spawn_timer = 0.0
	if resource_spawn_phase == "line_wait":
		resource_spawn_phase = "entry"
		resource_spawn_timer = 0.0
	if resource_spawn_phase != "entry":
		return
	if resource_spawn_entry_index >= resource_spawn_entries.size():
		resource_spawn_phase = "wave_wait"
		resource_spawn_timer = NpcResourceWaveCatalog.wave_interval
		return
	if resource_spawn_remaining <= 0:
		var entry: Dictionary = resource_spawn_entries[resource_spawn_entry_index]
		resource_spawn_type = str(entry.get("type", "Zombie"))
		resource_spawn_kind = str(entry.get("spawn", "grave"))
		resource_spawn_remaining = maxi(0, int(entry.get("count", 0)))
		if resource_spawn_remaining <= 0:
			resource_spawn_entry_index += 1
			resource_spawn_phase = "line_wait"
			resource_spawn_timer = NpcResourceWaveCatalog.line_interval
			return
	if alive_zombies >= 8:
		resource_spawn_timer = 1.0
		return
	_spawn_zombie(resource_spawn_type, resource_spawn_kind, false)
	resource_spawn_remaining -= 1
	if resource_spawn_remaining > 0:
		resource_spawn_timer = 0.3
	else:
		resource_spawn_entry_index += 1
		if resource_spawn_entry_index < resource_spawn_entries.size():
			resource_spawn_phase = "line_wait"
			resource_spawn_timer = 0.3 + NpcResourceWaveCatalog.line_interval
		else:
			resource_spawn_phase = "wave_wait"
			resource_spawn_timer = 0.3 + NpcResourceWaveCatalog.wave_interval

func _get_standard_enemy_reward() -> int:
	if daily_challenge_mode:
		return EnemyCatalog.get_daily_standard_reward(daily_challenge_level, daily_challenge_crazy)
	if side_quest_mode:
		return EnemyCatalog.get_side_standard_reward(side_quest_level)
	if campaign != null and not campaign.active_quest.is_empty():
		return EnemyCatalog.get_main_standard_reward(int(campaign.active_quest.get("level", wave)))
	return EnemyCatalog.get_side_standard_reward(wave)

func _spawn_zombie(type_name: String, spawn_kind: String, is_boss: bool = false) -> void:
	var zombie = ZombieScript.new()
	zombie.name = "%s_%d" % [type_name, kills + alive_zombies + spawn_group_index]
	var config := EnemyCatalog.get_enemy_config(type_name)
	zombie.setup(type_name, config, STANDARD_ENEMY_HP, STANDARD_ENEMY_DPS, _get_standard_enemy_reward(), is_boss)
	if is_boss and endless_mode:
		zombie.max_health *= 2.5
		zombie.health = zombie.max_health
		bosses_remaining += 1
	var angle := randf() * TAU
	var spawn_position := Vector3.ZERO
	var points: Array = map_spawns.get("nest_spawns", [])
	if is_boss and not endless_mode and map_spawns.has("boss_spawn"):
		spawn_position = _vector3_from_data(map_spawns.get("boss_spawn", [0.0, 0.0, 0.0]))
	elif is_boss and endless_mode:
		var boss_graves: Array = map_spawns.get("grave_spawns", [])
		var nearest_distance := INF
		for grave in boss_graves:
			var grave_position := _vector3_from_data(grave)
			var distance: float = player.global_position.distance_squared_to(grave_position)
			if distance < nearest_distance:
				nearest_distance = distance
				spawn_position = grave_position
	elif spawn_kind == "grave":
		var graves: Array = map_spawns.get("grave_spawns", [])
		if not graves.is_empty():
			spawn_position = _vector3_from_data(graves[randi() % graves.size()])
		elif not points.is_empty():
			spawn_position = _vector3_from_data(points[randi() % points.size()])
	elif not points.is_empty():
		spawn_position = _vector3_from_data(points[randi() % points.size()])
	else:
		spawn_position = Vector3(cos(angle) * randf_range(19.0, 25.0), 0.0, sin(angle) * randf_range(19.0, 25.0))
	var jitter := 0.0 if is_boss else randf_range(1.0, 3.0)
	zombie.target = player
	zombie.add_to_group("zombies")
	if is_boss:
		zombie.add_to_group("bosses")
	zombie.died.connect(func(reward: int, counts_as_player_kill: bool): _on_zombie_died(reward, counts_as_player_kill, zombie.global_position))
	zombie.summon_minions_requested.connect(_on_boss_summon_requested)
	zombie.miantuan_projectiles_requested.connect(_on_miantuan_projectiles_requested)
	zombie.haoke_projectile_requested.connect(_on_haoke_projectile_requested)
	zombie.shark_missile_requested.connect(_on_shark_missile_requested)
	zombie.halloween_projectiles_requested.connect(_on_halloween_projectiles_requested)
	zombie.enemy_ballistic_projectile_requested.connect(_on_enemy_ballistic_projectile_requested)
	if is_boss:
		zombie.died.connect(func(_reward: int, _counts_as_player_kill: bool): _on_boss_died(0, type_name))
		zombie.boss_death_finished.connect(_on_boss_death_finished)
	add_child(zombie)
	zombie.global_position = Vector3(spawn_position.x + cos(angle) * jitter, spawn_position.y, spawn_position.z + sin(angle) * jitter)
	alive_zombies += 1


func _get_active_boss() -> Node:
	for boss in get_tree().get_nodes_in_group("bosses"):
		if is_instance_valid(boss) and not boss.is_dead:
			return boss
	return null

func _is_boss_mission_active() -> bool:
	return bosses_remaining > 0 and ((campaign != null and campaign.is_boss_mission()) or (side_quest_mode and int(active_side_quest.get("mode", 0)) == 5))

func _on_boss_died(_reward: int, enemy_type: String = "") -> void:
	var was_boss_mission := _is_boss_mission_active()
	bosses_remaining = maxi(0, bosses_remaining - 1)
	if was_boss_mission:
		boss_minion_spawn_plan.clear()
		boss_wave_loop_timer = 0.0
		spawn_plan.clear()
		spawn_group_index = 0
		spawn_group_remaining = 0
	if side_quest_mode and int(active_side_quest.get("mode", 0)) == 5 and str(active_side_quest.get("boss", "")) == enemy_type:
		pending_boss_death_completions[enemy_type] = "side_quest"
	elif campaign != null and campaign.is_boss_mission() and campaign.get_boss_to_spawn() == enemy_type:
		pending_boss_death_completions[enemy_type] = "campaign"
	if is_instance_valid(hud):
		hud.show_message("BOSS DEFEATED — %d LEFT" % bosses_remaining)

func _on_boss_death_finished(enemy_type: String) -> void:
	var completion_kind := str(pending_boss_death_completions.get(enemy_type, ""))
	pending_boss_death_completions.erase(enemy_type)
	if completion_kind == "side_quest":
		_complete_side_quest()
	elif completion_kind == "campaign" and campaign != null:
		campaign.on_boss_defeated(enemy_type)

func _spawn_enemy_pickups(death_position: Vector3) -> void:
	if not is_instance_valid(player):
		return
	for drop in pickup_drop_manager.roll_drops(endless_mode, pickup_rng):
		var item_type := str(drop.get("item_type", ""))
		var item_value := int(drop.get("value", 0))
		if item_type == "bullet":
			item_value = maxi(1, int(float(player.weapon_config.get("buy_bullets", 90)) * pickup_drop_manager.bullet_package_ratio))
		elif item_type == "gold":
			item_value = pickup_drop_manager.cash_package_value
		elif item_type == "crystal":
			item_value = 1
		var pickup = WorldPickupScript.new()
		pickup.setup(item_type, item_value)
		pickup.collected.connect(_on_world_pickup_collected)
		add_child(pickup)
		pickup.global_position = death_position + Vector3.UP * 0.5

func _on_world_pickup_collected(item_type: String, item_value: int) -> void:
	if not is_instance_valid(player) or player.is_dead:
		return
	_apply_pickup_reward(item_type, item_value)
	_save_progress()

func _apply_pickup_reward(item_type: String, item_value: int) -> void:
	match item_type:
		"hp":
			player.health = minf(player.max_health, player.health + player.max_health * pickup_drop_manager.hp_package_ratio)
			if is_instance_valid(hud):
				hud.show_message("HEALTH RESTORED")
		"bullet":
			if player.add_reserve_ammo(item_value) and is_instance_valid(hud):
				hud.show_message("+%d AMMO" % item_value)
		"gold":
			cash += item_value
			if is_instance_valid(hud):
				hud.show_message("+%d CASH" % item_value)
		"crystal":
			crystals += item_value
			if is_instance_valid(hud):
				hud.show_message("+%d CRYSTAL" % item_value)

func _on_zombie_died(reward: int, counts_as_player_kill: bool, death_position: Vector3 = Vector3.ZERO) -> void:
	if counts_as_player_kill:
		kills += 1
		cash += reward
		_spawn_enemy_pickups(death_position)
		if side_quest_mode and int(active_side_quest.get("mode", 0)) == 2 and side_quest_started:
			side_quest_kills += 1
	alive_zombies = maxi(0, alive_zombies - 1)
	if not (side_quest_mode and int(active_side_quest.get("mode", 0)) == 3) and alive_zombies == 0 and spawn_group_index >= spawn_plan.size() and spawn_group_remaining <= 0:
		if side_quest_mode and int(active_side_quest.get("mode", 0)) in [1, 8]:
			_complete_side_quest()
		elif side_quest_mode and int(active_side_quest.get("mode", 0)) == 2:
			pass
		elif daily_challenge_mode:
			if daily_challenge_loops_remaining > 1:
				daily_challenge_loops_remaining -= 1
				spawn_plan = EnemyCatalog.get_daily_wave(daily_challenge_level, true)
				spawn_group_index = 0
				spawn_group_remaining = 0
				spawn_group_waiting = false
				_advance_spawn_plan()
				spawn_timer = EnemyCatalog.crazy_daily_wave_interval
				if is_instance_valid(hud):
					hud.update_objective("CRAZY DAILY — ROUND 2/2")
					hud.show_message("CRAZY DAILY SECOND ASSAULT")
			else:
				game_over = true
				_save_progress()
				if is_instance_valid(hud):
					hud.update_objective("DAILY CHALLENGE COMPLETE")
					hud.show_message("DAILY CHALLENGE CLEARED")
		elif campaign != null and campaign.is_rescue_mission():
			wave_cleared = true
			if campaign.rescue_person_found:
				campaign.on_wave_cleared()
			else:
				_on_campaign_updated("FIND THE SURVIVOR — PRESS E")
			intermission = 999999.0
		elif campaign != null and campaign.on_wave_cleared():
			intermission = 999999.0
		else:
			intermission = NpcResourceWaveCatalog.wave_interval if side_quest_mode and int(active_side_quest.get("mode", 0)) == 3 else 3.0
	if counts_as_player_kill and is_instance_valid(hud) and not ((daily_challenge_mode or side_quest_mode) and game_over):
		hud.show_message("+%d CASH" % reward)

func _equip_weapon(weapon_id: String) -> void:
	if not owned_weapons.has(weapon_id):
		return
	player.equip_weapon(WeaponCatalog.get_weapon(weapon_id))
	if is_instance_valid(hud):
		hud.show_message("EQUIPPED %s" % player.weapon_name)



func _upgrade_avatar_level() -> void:
	if not is_instance_valid(player) or player.avatar_config.is_empty():
		return
	var max_level := int(player.avatar_config.get("maxLevel", 60))
	if player.avatar_level >= max_level:
		if is_instance_valid(hud):
			hud.show_message("AVATAR MAX LEVEL")
		return
	var price := AvatarCatalogScript.get_avatar_level_upgrade_price(player.avatar_config, player.avatar_level)
	if price <= 0 or cash < price:
		if is_instance_valid(hud):
			hud.show_message("AVATAR LEVEL NEEDS $%d" % price)
		return
	cash -= price
	player.avatar_level += 1
	player.avatar_hp_level = mini(max_level, player.avatar_hp_level + 1)
	player.avatar_damage_level = mini(max_level, player.avatar_damage_level + 1)
	var levels := {
		"level": player.avatar_level,
		"hp": player.avatar_hp_level,
		"damage": player.avatar_damage_level,
		"armor": player.avatar_armor_level
	}
	saved_avatar_progress[selected_avatar_name] = levels
	player.apply_avatar_progression(levels)
	_save_progress()
	if is_instance_valid(hud):
		hud.show_message("AVATAR LEVEL %d — $%d" % [player.avatar_level, price])

func _upgrade_avatar_stat(stat: String) -> void:
	if not is_instance_valid(player) or player.avatar_config.is_empty():
		return
	var current_level := 1
	match stat:
		"hp":
			current_level = player.avatar_hp_level
		"damage":
			current_level = player.avatar_damage_level
		"armor":
			current_level = player.avatar_armor_level
	var max_level := int(player.avatar_config.get("maxLevel", 60))
	if current_level >= max_level:
		if is_instance_valid(hud):
			hud.show_message("%s MAX LEVEL" % stat.to_upper())
		return
	var price := AvatarCatalogScript.get_avatar_upgrade_price(player.avatar_config, stat, current_level)
	if price <= 0 or cash < price:
		if is_instance_valid(hud):
			hud.show_message("%s UPGRADE NEEDS $%d" % [stat.to_upper(), price])
		return
	cash -= price
	current_level += 1
	match stat:
		"hp":
			player.avatar_hp_level = current_level
		"damage":
			player.avatar_damage_level = current_level
		"armor":
			player.avatar_armor_level = current_level
	var levels := {
		"level": player.avatar_level,
		"hp": player.avatar_hp_level,
		"damage": player.avatar_damage_level,
		"armor": player.avatar_armor_level
	}
	saved_avatar_progress[selected_avatar_name] = levels
	player.apply_avatar_progression(levels)
	_save_progress()
	if is_instance_valid(hud):
		hud.show_message("%s LEVEL %d — $%d" % [stat.to_upper(), current_level, price])

func _upgrade_avatar_skill() -> void:
	if not is_instance_valid(player) or player.skill_config.is_empty():
		return
	var max_level := int(player.skill_config.get("maxLevel", 20))
	if player.skill_level >= max_level:
		if is_instance_valid(hud):
			hud.show_message("SKILL MAX LEVEL")
		return
	var price := AvatarCatalogScript.get_skill_upgrade_price(player.skill_config, player.skill_level)
	if cash < price:
		if is_instance_valid(hud):
			hud.show_message("SKILL UPGRADE NEEDS $%d" % price)
		return
	cash -= price
	player.skill_level += 1
	selected_skill_level = player.skill_level
	saved_skill_levels[selected_avatar_name] = selected_skill_level
	player.configure_skill(player.skill_config, selected_skill_level)
	_save_progress()
	if is_instance_valid(hud):
		hud.show_message("%s UPGRADED — LEVEL %d / %d ($%d)" % [
			str(player.skill_config.get("showName", player.avatar_skill_name)).to_upper(),
			player.skill_level, max_level, price
		])

func _buy_next_weapon() -> void:
	var chosen_id := ""
	var chosen_price := 2147483647
	var chosen_currency_type := 1
	var fallback_id := ""
	var fallback_price := 2147483647
	var fallback_currency_type := 1
	for weapon_id in WeaponCatalog.weapon_configs.keys():
		if owned_weapons.has(str(weapon_id)):
			continue
		var config: Dictionary = WeaponCatalog.get_weapon(str(weapon_id))
		var price := int(config.get("price", 0))
		var unlock_wave := int(config.get("unlock_day", 0))
		var currency_type := int(config.get("buy_currency_type", 1))
		if currency_type < 1 or currency_type > 3 or price <= 0 or unlock_wave < 0 or unlock_wave > wave:
			continue
		if price < fallback_price:
			fallback_id = str(weapon_id)
			fallback_price = price
			fallback_currency_type = currency_type
		var balance := cash if currency_type == 1 else (vouchers if currency_type == 2 else crystals)
		if balance >= price and price < chosen_price:
			chosen_id = str(weapon_id)
			chosen_price = price
			chosen_currency_type = currency_type
	if chosen_id.is_empty():
		if fallback_id.is_empty():
			if is_instance_valid(hud):
				hud.show_message("NO AVAILABLE WEAPON")
			return
		var needed_name := "CASH" if fallback_currency_type == 1 else ("VOUCHERS" if fallback_currency_type == 2 else "CRYSTALS")
		if is_instance_valid(hud):
			hud.show_message("NEXT WEAPON NEEDS %d %s" % [fallback_price, needed_name])
		return
	if chosen_currency_type == 1:
		cash -= chosen_price
	elif chosen_currency_type == 2:
		vouchers -= chosen_price
	else:
		crystals -= chosen_price
	owned_weapons.append(chosen_id)
	_equip_weapon(chosen_id)
	_save_progress()


func _upgrade_weapon(track: String) -> void:
	if not is_instance_valid(player):
		return
	var currency_type := int(player.weapon_config.get("upgrade_currency_type", 1))
	var price: int = player.get_weapon_upgrade_price(track)
	if price <= 0:
		if is_instance_valid(hud):
			hud.show_message("UPGRADE MAXED OR UNAVAILABLE")
		return
	if currency_type == 1:
		if cash < price:
			if is_instance_valid(hud):
				hud.show_message("NEED $%d TO UPGRADE" % price)
			return
	elif currency_type == 2:
		if vouchers < price:
			if is_instance_valid(hud):
				hud.show_message("NEED %d VOUCHERS TO UPGRADE" % price)
			return
	else:
		if is_instance_valid(hud):
			hud.show_message("THIS UPGRADE USES UNSUPPORTED CURRENCY")
		return
	if not player.apply_weapon_upgrade(track):
		return
	if currency_type == 1:
		cash -= price
	else:
		vouchers -= price
	_save_progress()
	if is_instance_valid(hud):
		hud.show_message("%s UPGRADED — %d %s" % [track.to_upper(), price, "CASH" if currency_type == 1 else "VOUCHERS"])

func _buy_ammo(battle_purchase: bool = false) -> void:
	if not is_instance_valid(player):
		return
	var config: Dictionary = player.weapon_config
	var price := int(config.get("bullet_battle_price", 450)) if battle_purchase else int(config.get("bullet_shop_price", 250))
	var amount := int(float(config.get("buy_bullets", 90)) * float(config.get("battle_bullet_count_ratio", 1.0))) if battle_purchase else int(config.get("buy_bullets", 90))
	var currency_type := int(config.get("bullet_battle_currency_type", 1)) if battle_purchase else int(config.get("bullet_shop_currency_type", 1))
	if amount <= 0:
		return
	if not battle_purchase and not player.can_add_reserve_ammo(amount):
		if is_instance_valid(hud):
			hud.show_message("AMMO INVENTORY FULL")
		return
	var currency_name := "CASH"
	var balance := cash
	if currency_type == 2:
		currency_name = "VOUCHERS"
		balance = vouchers
	elif currency_type == 3:
		currency_name = "CRYSTALS"
		balance = crystals
	elif currency_type != 1:
		if is_instance_valid(hud):
			hud.show_message("UNSUPPORTED AMMO CURRENCY")
		return
	if balance < price:
		if is_instance_valid(hud):
			hud.show_message("NEED %d %s FOR AMMO" % [price, currency_name])
		return
	if battle_purchase:
		player.add_battle_reserve_ammo(amount)
	else:
		player.add_reserve_ammo(amount)
	if currency_type == 1:
		cash -= price
	elif currency_type == 2:
		vouchers -= price
	else:
		crystals -= price
	_save_progress()
	if is_instance_valid(hud):
		hud.show_message("+%d AMMO" % amount)


func _on_player_died() -> void:
	game_over = true
	_save_progress()
	if is_instance_valid(hud):
		hud.show_message("YOU DIED — KILLS: %d" % kills)

func _on_shark_missile_requested(origin: Vector3, target: Node3D, damage: float, source_boss: Node3D) -> void:
	var projectile = SharkProjectileScript.new()
	add_child(projectile)
	projectile.call("setup", origin, target, 20.0, 5.0, damage, source_boss)

func _on_haoke_projectile_requested(origin: Vector3, target_position: Vector3, damage: float, source_boss: Node3D) -> void:
	var projectile = HaokeProjectileScript.new()
	add_child(projectile)
	projectile.call("setup", origin, target_position, 12.0, damage, 2.0, source_boss)

func _on_enemy_ballistic_projectile_requested(origin: Vector3, initial_velocity: Vector3, damage: float, blast_radius: float, source_enemy: Node3D) -> void:
	var projectile = EnemyBallisticProjectileScript.new()
	add_child(projectile)
	projectile.call("setup", origin, initial_velocity, damage, blast_radius, source_enemy)

func _on_halloween_projectiles_requested(origin: Vector3, directions: Array, speed: float, lifetime: float, damage: float, source_boss: Node3D) -> void:
	for direction in directions:
		var projectile = HalloweenProjectileScript.new()
		add_child(projectile)
		projectile.call("setup", origin, direction, speed, lifetime, damage, source_boss)

func _on_miantuan_projectiles_requested(source_boss: Node3D, origin: Vector3, directions: Array, speed: float, lifetime: float, freeze_duration: float) -> void:
	for direction in directions:
		var projectile = MiantuanProjectileScript.new()
		add_child(projectile)
		projectile.call("setup", origin, direction, speed, lifetime, freeze_duration, source_boss)

func _on_boss_summon_requested(minion_type: String, count: int, boss_origin: Vector3) -> void:
	if game_over:
		return
	var source_halloween_boss: ZombieEnemy
	if minion_type in ["HalloweenSub", "HalloweenSub_E"]:
		var nearest_boss_distance := INF
		for candidate in get_tree().get_nodes_in_group("zombies"):
			if candidate is ZombieEnemy and candidate.is_boss and candidate.enemy_type in ["Halloween", "Halloween_E"]:
				var candidate_distance: float = candidate.global_position.distance_to(boss_origin)
				if candidate_distance < nearest_boss_distance:
					nearest_boss_distance = candidate_distance
					source_halloween_boss = candidate
	var graves: Array = map_spawns.get("grave_spawns", [])
	var spawn_position := Vector3(8.0, 0.0, 8.0)
	var nearest_distance := INF
	for grave_data in graves:
		var candidate := _vector3_from_data(grave_data)
		var distance := candidate.distance_squared_to(boss_origin)
		if distance < nearest_distance:
			nearest_distance = distance
			spawn_position = candidate
	for index in range(count):
		var minion_name := minion_type
		_spawn_minion(minion_name, spawn_position, index, source_halloween_boss)
	if is_instance_valid(hud):
		hud.show_message("BOSS SUMMONED %d MINIONS" % count)

func _spawn_minion(type_name: String, origin: Vector3, index: int, source_halloween_boss: ZombieEnemy = null) -> void:
	var minion = ZombieScript.new()
	minion.name = "%s_Summoned_%d" % [type_name, index]
	var config := EnemyCatalog.get_enemy_config(type_name)
	minion.setup(type_name, config, STANDARD_ENEMY_HP, STANDARD_ENEMY_DPS, _get_standard_enemy_reward(), false)
	_apply_halloween_minion_scaling(minion, config, source_halloween_boss)
	minion.target = player
	minion.add_to_group("zombies")
	minion.died.connect(func(reward: int, counts_as_player_kill: bool): _on_zombie_died(reward, counts_as_player_kill, minion.global_position))
	minion.summon_minions_requested.connect(_on_boss_summon_requested)
	minion.halloween_projectiles_requested.connect(_on_halloween_projectiles_requested)
	add_child(minion)
	var angle := TAU * float(index) / 8.0
	minion.global_position = origin + Vector3(cos(angle) * 2.0, 0.0, sin(angle) * 2.0)
	alive_zombies += 1

func _apply_halloween_minion_scaling(minion: ZombieEnemy, config: Dictionary, source_halloween_boss: ZombieEnemy) -> void:
	if not is_instance_valid(source_halloween_boss):
		return
	if minion.enemy_type not in ["HalloweenSub", "HalloweenSub_E"]:
		return
	var replication_ratio := float(config.get("extra", {}).get("replicationHpRatio", 0.1))
	minion.max_health = maxf(1.0, source_halloween_boss.max_health * replication_ratio)
	minion.health = minion.max_health

func _on_campaign_started(quest: Dictionary) -> void:
	if is_instance_valid(hud):
		hud.show_message("CAMPAIGN: " + str(quest.get("comment", "MISSION")))
		if campaign.is_boss_mission():
			hud.update_objective("DEFEAT BOSS: " + campaign.get_boss_to_spawn().to_upper())
		elif campaign.is_rescue_mission():
			hud.update_objective("FIND AND RESCUE: " + str(quest.get("avatar", "SURVIVOR")).to_upper())
	if campaign.is_rescue_mission():
		_create_extraction_marker()
		_create_rescue_npc(str(quest.get("avatar", "Survivor")))

func _on_campaign_updated(message: String) -> void:
	if is_instance_valid(hud):
		hud.update_objective(message)
		hud.show_message(message)

func _on_campaign_completed(quest: Dictionary, _reward: int) -> void:
	var reward_weapon := _unlock_campaign_weapon(str(quest.get("weapon", "")))
	if is_instance_valid(hud):
		hud.update_objective("MISSION COMPLETE")
		var message := "MISSION COMPLETE"
		if not reward_weapon.is_empty():
			message += " — UNLOCKED " + reward_weapon
		hud.show_message(message)
	if is_instance_valid(extraction_marker):
		extraction_marker.queue_free()
		extraction_marker = null
	if is_instance_valid(rescue_npc):
		rescue_npc.queue_free()
		rescue_npc = null
	intermission = 3.0
	_save_progress()

func _unlock_campaign_weapon(source_name: String) -> String:
	if source_name.is_empty():
		return ""
	for weapon_id in WeaponCatalog.weapon_configs.keys():
		if str(weapon_id).to_lower() != source_name.to_lower():
			continue
		var resolved_id := str(weapon_id)
		if not owned_weapons.has(resolved_id):
			owned_weapons.append(resolved_id)
		return str(WeaponCatalog.get_weapon(resolved_id).get("name", resolved_id))
	return ""

func _create_extraction_marker() -> void:
	if is_instance_valid(extraction_marker):
		extraction_marker.queue_free()
	extraction_marker = MeshInstance3D.new()
	extraction_marker.name = "CampaignExtractionBeacon"
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.7
	mesh.bottom_radius = 0.7
	mesh.height = 2.8
	extraction_marker.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.1, 0.9, 0.35, 0.65)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.emission_enabled = true
	material.emission = Color(0.05, 0.8, 0.2)
	extraction_marker.material_override = material
	extraction_marker.position = _vector3_from_data(map_spawns.get("rescue_home", [-0.52, 0.16, 3.75])) + Vector3.UP * 1.4
	extraction_marker.visible = false
	add_child(extraction_marker)

func _create_rescue_npc(avatar_name: String) -> void:
	_ensure_runtime_navigation()
	if is_instance_valid(rescue_npc):
		rescue_npc.queue_free()
	rescue_npc = RescueFollowerScript.new()
	rescue_npc.name = "RescueSurvivor"
	rescue_npc.add_to_group("npcs")
	var follower_config: Dictionary = NpcCatalog.get_npc_config("follower")
	rescue_npc.call("setup", player.max_health * float(follower_config.get("hp_ratio", 2.0)), float(follower_config.get("move_speed", 1.8)))
	rescue_npc.connect("died", func():
		if is_instance_valid(hud):
			hud.show_message("SURVIVOR DOWN")
	)
	rescue_npc.position = _vector3_from_data(map_spawns.get("rescue_spawn", [-1.87, 0.16, -20.91]))
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.34
	capsule.height = 1.65
	body.mesh = capsule
	body.position.y = 0.85
	var material := StandardMaterial3D.new()
	var avatar_color := Color(0.18, 0.62, 0.72)
	match avatar_name.to_lower():
		"cowboy":
			avatar_color = Color(0.56, 0.36, 0.19)
		"swat":
			avatar_color = Color(0.28, 0.38, 0.26)
		"doctor":
			avatar_color = Color(0.78, 0.82, 0.76)
		"mike":
			avatar_color = Color(0.18, 0.62, 0.72)
	material.albedo_color = avatar_color
	body.material_override = material
	rescue_npc.add_child(body)
	var label := Label3D.new()
	label.text = "SURVIVOR: " + avatar_name.to_upper()
	label.position.y = 1.9
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 32
	rescue_npc.add_child(label)
	add_child(rescue_npc)



func _ensure_runtime_navigation() -> void:
	if not is_instance_valid(map_root):
		return
	RuntimeNavigationBuilder.build_for_map(map_root)

func _create_resource_worker() -> void:
	_ensure_runtime_navigation()
	if is_instance_valid(resource_worker):
		resource_worker.queue_free()
	if is_instance_valid(resource_pickup_marker):
		resource_pickup_marker.queue_free()
	if is_instance_valid(resource_home_marker):
		resource_home_marker.queue_free()
	var worker_config: Dictionary = NpcCatalog.get_npc_config("worker")
	var spawn_position := _vector3_from_data(map_spawns.get("resource_worker_spawn", [0.0, 0.0, 0.0]))
	var pickup_position := _vector3_from_data(map_spawns.get("resource_pickup", [0.0, 0.0, 0.0]))
	var home_position := _vector3_from_data(map_spawns.get("resource_home", [0.0, 0.0, 0.0]))
	resource_pickup_marker = _create_resource_marker("ResourcePickup", pickup_position, Color(0.82, 0.62, 0.18), "SUPPLIES")
	resource_home_marker = _create_resource_marker("ResourceDropOff", home_position, Color(0.2, 0.72, 0.36), "DROP-OFF")
	resource_worker = ResourceWorkerScript.new()
	resource_worker.name = "ResourceWorker"
	add_child(resource_worker)
	resource_worker.global_position = spawn_position
	resource_worker.call("configure_routes", resource_pickup_marker, resource_home_marker, resource_mission, player.max_health * float(worker_config.get("hp_ratio", 2.0)), float(worker_config.get("move_speed", 3.2)), 2)
	resource_worker.connect("died", _on_resource_worker_died)
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.34
	capsule.height = 1.65
	body.mesh = capsule
	body.position.y = 0.85
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.72, 0.48, 0.2)
	body.material_override = material
	resource_worker.add_child(body)
	var label := Label3D.new()
	label.text = "SUPPLY WORKER"
	label.position.y = 1.9
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 28
	resource_worker.add_child(label)

func _create_resource_marker(marker_name: String, marker_position: Vector3, marker_color: Color, marker_label: String) -> Node3D:
	var marker := Node3D.new()
	marker.name = marker_name
	var mesh_instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.55
	mesh.bottom_radius = 0.55
	mesh.height = 0.8
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = marker_color
	material.emission_enabled = true
	material.emission = marker_color * 0.35
	mesh_instance.material_override = material
	marker.add_child(mesh_instance)
	var label := Label3D.new()
	label.text = marker_label
	label.position.y = 1.1
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 26
	marker.add_child(label)
	add_child(marker)
	marker.global_position = marker_position
	return marker

func _on_resource_mission_progress(current: int, target: int) -> void:
	if is_instance_valid(hud):
		hud.update_objective("RECOVER SUPPLIES: %d / %d" % [current, target])

func _on_resource_worker_died() -> void:
	if game_over:
		return
	game_over = true
	resource_spawn_active = false
	_save_progress()
	if is_instance_valid(hud):
		hud.update_objective("SUPPLY WORKER LOST")
		hud.show_message("MISSION FAILED — WORKER DOWN")

func _create_supply_cache() -> void:
	if is_instance_valid(supply_cache):
		supply_cache.queue_free()
	supply_cache = MeshInstance3D.new()
	supply_cache.name = "SideQuestSupplyCache"
	var crate := BoxMesh.new()
	crate.size = Vector3(1.2, 0.9, 0.9)
	supply_cache.mesh = crate
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.72, 0.52, 0.18)
	material.metallic = 0.25
	supply_cache.material_override = material
	var spawn := _vector3_from_data(map_spawns.get("rescue_home", map_spawns.get("player_spawn", [0.0, 0.0, 0.0])))
	supply_cache.position = spawn + Vector3(2.5, 0.45, 1.5)
	var marker := Label3D.new()
	marker.text = "SUPPLIES — PRESS E"
	marker.position.y = 1.2
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	supply_cache.add_child(marker)
	add_child(supply_cache)

func _try_extract() -> void:
	if side_quest_mode and int(active_side_quest.get("mode", 0)) == 3:
		if is_instance_valid(hud):
			hud.show_message("KEEP THE WORKER ALIVE — RECOVER 2 SUPPLIES")
		return
	if campaign == null or not campaign.is_rescue_mission():
		return
	if not campaign.rescue_person_found:
		if not is_instance_valid(rescue_npc):
			if is_instance_valid(hud):
				hud.show_message("FIND THE SURVIVOR")
			return
		if bool(rescue_npc.get("is_dead")):
			if is_instance_valid(hud):
				hud.show_message("SURVIVOR DOWN")
			return
		if player.global_position.distance_to(rescue_npc.global_position) > 3.0:
			if is_instance_valid(hud):
				hud.show_message("FIND THE SURVIVOR")
			return
		campaign.rescue_person()
		if wave_cleared:
			campaign.on_wave_cleared()
		return
	if not campaign.rescue_ready or not is_instance_valid(extraction_marker):
		if is_instance_valid(hud):
			hud.show_message("CLEAR THE REMAINING ZOMBIES")
		return
	if player.global_position.distance_to(extraction_marker.global_position) > 3.5:
		if is_instance_valid(hud):
			hud.show_message("MOVE CLOSER TO EXTRACTION")
		return
	if side_quest_mode:
		_complete_side_quest()
	else:
		campaign.extract()

func _fail_side_quest() -> void:
	if game_over:
		return
	game_over = true
	_save_progress()
	if is_instance_valid(hud):
		hud.update_objective("MISSION FAILED — KILLS %d/%d" % [side_quest_kills, side_quest_target_kills])
		hud.show_message("SURVIVAL FAILED")

func _complete_side_quest() -> void:
	if game_over or active_side_quest.is_empty():
		return
	game_over = true
	resource_spawn_active = false
	if is_instance_valid(resource_worker):
		resource_worker.queue_free()
		resource_worker = null
	if is_instance_valid(resource_pickup_marker):
		resource_pickup_marker.queue_free()
		resource_pickup_marker = null
	if is_instance_valid(resource_home_marker):
		resource_home_marker.queue_free()
		resource_home_marker = null
	_save_progress()
	if is_instance_valid(hud):
		hud.update_objective("SIDE QUEST COMPLETE")
		hud.show_message("SIDE QUEST CLEARED")

func _save_progress() -> void:
	if not is_instance_valid(player):
		return
	if daily_challenge_mode or side_quest_mode:
		var existing_data := SaveManagerScript.load_progress()
		existing_data["cash"] = cash
		existing_data["vouchers"] = vouchers
		existing_data["crystals"] = crystals
		var currency_error := SaveManagerScript.save_progress(existing_data)
		if currency_error != OK:
			push_warning("Unable to save mission currency progress: %s" % currency_error)
		return
	player.weapon_inventory[player.current_weapon_id] = player._current_weapon_save_data()
	var data := {
		"wave": wave,
		"kills": kills,
		"cash": cash,
		"vouchers": vouchers,
		"crystals": crystals,
		"owned_weapons": owned_weapons.duplicate(),
		"current_weapon": player.current_weapon_id,
		"health": player.health,
		"ammo": player.ammo,
		"reserve_ammo": player.reserve_ammo,
		"weapon_inventory": player.weapon_inventory.duplicate(true),
		"completed_campaign_levels": campaign.completed_levels.duplicate() if campaign != null else [],
		"skill_levels": saved_skill_levels.duplicate(true),
		"avatar_progress": saved_avatar_progress.duplicate(true)
	}
	var error := SaveManagerScript.save_progress(data)
	if error != OK:
		push_warning("Unable to save game progress: %s" % error)

func _exit_tree() -> void:
	_save_progress()
