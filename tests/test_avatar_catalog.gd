extends SceneTree

const AvatarCatalogScript = preload("res://scripts/avatar_catalog.gd")
const PlayerScript = preload("res://scripts/player.gd")
const WeaponCatalogScript = preload("res://scripts/weapon_catalog.gd")
const ZombieScript = preload("res://scripts/zombie.gd")
const EnemyCatalogScript = preload("res://scripts/enemy_catalog.gd")

func _initialize() -> void:
	call_deferred("_run_checks")

func _run_checks() -> void:
	AvatarCatalogScript.load_all()
	var failures: Array[String] = []
	if AvatarCatalogScript.avatar_configs.size() != 5:
		failures.append("Expected all five source playable avatar definitions.")
	if AvatarCatalogScript.skill_configs.size() != 5:
		failures.append("Expected all five source avatar skill definitions.")
	var human := AvatarCatalogScript.get_avatar("Human")
	var mike := AvatarCatalogScript.get_avatar("Mike")
	var swat := AvatarCatalogScript.get_avatar("Swat")
	var doctor := AvatarCatalogScript.get_avatar("Doctor")
	if human.is_empty() or human.get("firstSkill", "") != "Whirlwind" or human.get("showName", "") != "Joe Blo":
		failures.append("Human starter skill mapping was not imported.")
	if human.get("showName", "") != "Joe Blo" or int(human.get("maxLevel", 0)) != 60:
		failures.append("Human display name or level cap differs from source.")
	if float(human.get("stats", {}).get("hp", {}).get("base", 0.0)) != 500.0:
		failures.append("Human base HP differs from source.")
	if mike.get("firstSkill", "") != "BaseballRobot" or swat.get("firstSkill", "") != "Grenade":
		failures.append("Mike or Swat starter skill mapping was not imported.")
	if doctor.get("firstSkill", "") != "Enchant":
		failures.append("Doctor starter skill mapping was not imported.")
	var grenade := AvatarCatalogScript.get_skill("Grenade")
	var level_1_enchant_types := AvatarCatalogScript.get_enchantable_enemy_types(1)
	var level_20_enchant_types := AvatarCatalogScript.get_enchantable_enemy_types(20)
	if level_1_enchant_types != ["Zombie_Commis", "BoomerTimer"]:
		failures.append("Enchant level 1 must unlock only the first two source enemy types.")
	if level_20_enchant_types.size() != 12 or level_20_enchant_types.back() != "Clown_E":
		failures.append("Enchant max-level whitelist differs from the source ordered enemy list.")
	var whirlwind := AvatarCatalogScript.get_skill("Whirlwind")
	var whirlwind_player := PlayerScript.new()
	root.add_child(whirlwind_player)
	var pulse_times := whirlwind_player._get_whirlwind_pulse_times(4.0, 0.5)
	var grenade_state := whirlwind_player._get_avatar_skill_state_profile("Grenade")
	var enchant_state := whirlwind_player._get_avatar_skill_state_profile("Enchant")
	var scarecrow_state := whirlwind_player._get_avatar_skill_state_profile("Scarecrow")
	var baseball_state := whirlwind_player._get_avatar_skill_state_profile("BaseballRobot")
	if not is_equal_approx(float(grenade_state.get("event_delay", 0.0)), 0.533333) or not is_equal_approx(float(grenade_state.get("duration", 0.0)), 0.85):
		failures.append("Swat grenade spawn timing/state exit must match the Unity animation event and 85% exit.")
	if not is_equal_approx(float(enchant_state.get("event_delay", 0.0)), 0.033333) or not is_equal_approx(float(enchant_state.get("duration", 0.0)), 0.95):
		failures.append("Doctor enchant event/state exit must match the Unity animation event and 95% exit.")
	if not bool(scarecrow_state.get("limit_move", false)) or not bool(baseball_state.get("limit_move", false)) or not is_equal_approx(float(scarecrow_state.get("duration", 0.0)), 0.85) or not is_equal_approx(float(baseball_state.get("duration", 0.0)), 0.85):
		failures.append("Cowboy/Mike skill states must hold movement until the source 85% animation exit.")
	if pulse_times.size() != 8 or not is_equal_approx(pulse_times[0], 0.5) or not is_equal_approx(pulse_times[7], 4.0):
		failures.append("Whirlwind must tick every configured interval starting after the first interval and include the final tick at its lifetime boundary.")
	whirlwind_player.setup_weapon(WeaponCatalogScript.get_weapon("MP5"))
	whirlwind_player.active_whirlwind = true
	var whirlwind_ammo_before: int = whirlwind_player.ammo
	var whirlwind_weapon_before := whirlwind_player.current_weapon_id
	whirlwind_player.fire()
	whirlwind_player.reload()
	whirlwind_player.equip_weapon(WeaponCatalogScript.get_weapon("Gatlin"))
	whirlwind_player.skill_config = {"name": "Grenade", "stats": {"cdtime": {"base": 10.0}}}
	whirlwind_player.use_skill()
	if whirlwind_player.ammo != whirlwind_ammo_before or whirlwind_player.can_start_reload() or whirlwind_player.current_weapon_id != whirlwind_weapon_before or not is_zero_approx(whirlwind_player.skill_cooldown):
		failures.append("Whirlwind state must block firing, reloading, skill activation, and weapon switching until its non-interruptible state ends.")
	whirlwind_player.active_whirlwind = false
	whirlwind_player.active_skill_state = true
	whirlwind_player.active_skill_limit_move = true
	var locked_movement := whirlwind_player._get_directional_movement_velocity(Vector2(0.0, -1.0))
	if locked_movement != Vector3.ZERO:
		failures.append("Scarecrow and Baseball Robot skill states must stop player movement until their animation exit.")
	var active_skill_ammo_before: int = whirlwind_player.ammo
	var active_skill_weapon_before := whirlwind_player.current_weapon_id
	whirlwind_player.fire()
	whirlwind_player.reload()
	whirlwind_player.equip_weapon(WeaponCatalogScript.get_weapon("Gatlin"))
	whirlwind_player.use_skill()
	if whirlwind_player.ammo != active_skill_ammo_before or whirlwind_player.current_weapon_id != active_skill_weapon_before or not is_zero_approx(whirlwind_player.skill_cooldown):
		failures.append("Timed avatar skill states must block firing, reloading, weapon switching, and other skills until their animation exits.")
	whirlwind_player.active_skill_state = false
	whirlwind_player.active_skill_limit_move = false
	EnemyCatalogScript.load_all()
	var charmed_whirlwind_target := ZombieScript.new()
	charmed_whirlwind_target.setup("Zombie", EnemyCatalogScript.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
	charmed_whirlwind_target.is_charmed = true
	charmed_whirlwind_target.add_to_group("zombies")
	root.add_child(charmed_whirlwind_target)
	charmed_whirlwind_target.global_position = Vector3(1.5, 0.0, 0.0)
	var charmed_health_before: float = charmed_whirlwind_target.health
	whirlwind_player._damage_enemies_in_radius(Vector3.ZERO, 5.0, 10.0)
	if not is_equal_approx(charmed_whirlwind_target.health, charmed_health_before - 10.0):
		failures.append("Unity Whirlwind must hit charmed enemies as well as normal enemies in its radius.")
	whirlwind_player.skill_level = 3
	whirlwind_player.camera.global_position = Vector3(0.0, 0.85, 0.0)
	whirlwind_player.camera.global_rotation = Vector3.ZERO
	var enchant_near := ZombieScript.new()
	enchant_near.setup("Zombie", EnemyCatalogScript.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
	enchant_near.add_to_group("zombies")
	root.add_child(enchant_near)
	enchant_near.global_position = Vector3(0.0, 0.0, -3.0)
	var enchant_far := ZombieScript.new()
	enchant_far.setup("Zombie", EnemyCatalogScript.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
	enchant_far.add_to_group("zombies")
	root.add_child(enchant_far)
	enchant_far.global_position = Vector3(0.0, 0.0, -5.0)
	var enchant_wall := StaticBody3D.new()
	enchant_wall.collision_layer = 1
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(2.0, 2.0, 0.2)
	wall_shape.shape = wall_box
	enchant_wall.add_child(wall_shape)
	root.add_child(enchant_wall)
	enchant_wall.global_position = Vector3(0.0, 0.85, -4.0)
	whirlwind_player._charm_aimed_zombies()
	if not enchant_near.is_charmed or not enchant_far.is_charmed:
		failures.append("Doctor Enchant must process the first two eligible enemy hits from RaycastAll, including enemies behind world geometry.")
	enchant_near.queue_free()
	enchant_far.queue_free()
	enchant_wall.queue_free()
	charmed_whirlwind_target.queue_free()
	whirlwind_player.queue_free()
	if not is_equal_approx(AvatarCatalogScript.get_skill_stat_value(whirlwind, "damage", 1), 90.0):
		failures.append("Whirlwind level-1 damage differs from source SkillData.")
	var expected_whirlwind_level_20 := 90.0 * pow(float(whirlwind.get("damagePara", 1.0)), 19.0)
	if not is_equal_approx(AvatarCatalogScript.get_skill_stat_value(whirlwind, "damage", 20), expected_whirlwind_level_20):
		failures.append("Whirlwind damage must use the source exponential damagePara progression.")
	var expected_grenade_level_20 := 21.0 * pow(float(grenade.get("damagePara", 1.0)), 19.0)
	if not is_equal_approx(AvatarCatalogScript.get_skill_stat_value(grenade, "damage", 20), expected_grenade_level_20):
		failures.append("Grenade damage must use the source exponential damagePara progression.")
	var player = PlayerScript.new()
	player.configure_skill(whirlwind, 1)
	var expected_whirlwind_tick := 90.0 / 4.0 * 0.5
	if not is_equal_approx(player.call("_get_whirlwind_tick_damage", whirlwind.get("stats", {})), expected_whirlwind_tick):
		failures.append("Whirlwind pulse damage must be total skill damage / lifetime * frequency.")
	player.free()
	if grenade.get("owner", "") != "Swat" or grenade.get("showName", "") != "Grenade" or int(grenade.get("maxLevel", 0)) != 20:
		failures.append("Grenade ownership or skill level cap differs from source.")
	if not is_equal_approx(float(grenade.get("stats", {}).get("range", {}).get("max", 0.0)), 8.0):
		failures.append("Grenade maximum range differs from source.")
	var cowboy_skill := AvatarCatalogScript.get_skill_for_avatar("Cowboy")
	if cowboy_skill.get("name", "") != "Scarecrow":
		failures.append("Cowboy skill lookup did not resolve Scarecrow.")
	if AvatarCatalogScript.combo_configs.size() != 3 or AvatarCatalogScript.exp_configs.size() != 4:
		failures.append("Avatar combo or battle-count progression curves are incomplete.")
	if not is_equal_approx(float(AvatarCatalogScript.combo_configs[0].get("DmgRatio", 0.0)), 1.1) or not is_equal_approx(float(AvatarCatalogScript.combo_configs[2].get("RateRatio", 0.0)), 1.10):
		failures.append("Combo damage/fire-rate multipliers differ from source AvatarCombo values.")
	if not AvatarCatalogScript.global_configs.has("SkillUpPriceCfg"):
		failures.append("Skill upgrade pricing parameters were not imported.")
	elif not is_equal_approx(float(AvatarCatalogScript.global_configs.SkillUpPriceCfg.get("ParaA", 0.0)), 3.43069):
		failures.append("Skill upgrade pricing parameter A differs from source.")
	var price_1 := AvatarCatalogScript.get_skill_upgrade_price(grenade, 1)
	var price_2 := AvatarCatalogScript.get_skill_upgrade_price(grenade, 2)
	if price_1 <= 0 or price_2 <= price_1:
		failures.append("Skill upgrade price progression is not increasing.")
	if AvatarCatalogScript.get_skill_upgrade_price(grenade, int(grenade.get("maxLevel", 20))) != 0:
		failures.append("Maximum-level skill should not have an upgrade price.")
	var human_level_price := AvatarCatalogScript.get_avatar_level_upgrade_price(human, 1)
	var human_hp_price := AvatarCatalogScript.get_avatar_upgrade_price(human, "hp", 1)
	var human_damage_price := AvatarCatalogScript.get_avatar_upgrade_price(human, "damage", 1)
	if human_level_price != 2 or human_hp_price != 1 or human_damage_price != 1:
		failures.append("Avatar HP/damage upgrade prices do not match source parameter ratios.")
	if not is_equal_approx(AvatarCatalogScript.get_avatar_stat_value(human, "damage", 60), float(human.get("stats", {}).get("damage", {}).get("max", 0.0))):
		failures.append("Avatar damage quadratic progression does not reach source maximum.")
	if not is_equal_approx(AvatarCatalogScript.get_avatar_speed_value(human, 60), float(human.get("stats", {}).get("speed", {}).get("max", 0.0))):
		failures.append("Avatar movement speed progression does not reach source maximum.")
	if AvatarCatalogScript.get_avatar_upgrade_price(human, "armor", 60) != 0 or AvatarCatalogScript.get_avatar_level_upgrade_price(human, 60) != 0:
		failures.append("Maximum-level avatar armor should not have an upgrade price.")
	if failures.is_empty():
		print("AvatarCatalog checks passed: %d avatars, %d skills, combo and battle-count curves." % [AvatarCatalogScript.avatar_configs.size(), AvatarCatalogScript.skill_configs.size()])
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)
