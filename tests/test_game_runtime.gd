extends SceneTree

const MainScene = preload("res://scenes/main.tscn")
const ZombieScript = preload("res://scripts/zombie.gd")
const EnemyCatalog = preload("res://scripts/enemy_catalog.gd")
const SaveManagerScript = preload("res://scripts/save_manager.gd")
const RescueFollowerScript = preload("res://scripts/rescue_follower.gd")

func _initialize() -> void:
    call_deferred("_run_runtime_check")

func _run_runtime_check() -> void:
    var test_save_path := "user://com_zombies_test_progress.cfg"
    var save_sample := {"wave": 7, "cash": 420, "owned_weapons": ["MP5", "M16"], "weapon_inventory": {"MP5": {"ammo": 17, "reserve": 83}}}
    if SaveManagerScript.save_progress(save_sample, test_save_path) != OK:
        push_error("Save manager could not write progress data.")
        quit(1)
        return
    if SaveManagerScript.load_progress(test_save_path) != save_sample:
        push_error("Save manager did not restore progress data accurately.")
        quit(1)
        return
    DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save_path))
    var game = MainScene.instantiate()
    if not game.has_method("_ensure_runtime_navigation"):
        push_error("Main scene script did not load; gameplay runtime test cannot continue.")
        quit(1)
        return
    root.add_child(game)
    await process_frame
    await process_frame

    var map_landmarks := ["WallCluster_NorthEast", "SewageChannel_North", "PartitionDoor_West", "WoodBox_Source", "WaterPipe_Source_A"]
    for landmark in map_landmarks:
        var obstacle = game.map_root.get_node_or_null(landmark)
        if obstacle == null or obstacle.get_child_count() < 2 or obstacle.get_child(1) is not CollisionShape3D:
            push_error("COM2 map landmark is missing its collision geometry: " + landmark)
            quit(1)
            return
    if game.map_root.get_node_or_null("ZombieNest_01") == null or game.map_root.get_node_or_null("GraveBase") == null:
        push_error("COM2 map builder did not create the source nest and grave landmarks.")
        quit(1)
        return

    if not is_instance_valid(game.player):
        push_error("Main scene did not create a player.")
        quit(1)
        return
    if not is_instance_valid(game.player.weapon_root) or game.player.weapon_root.get_child_count() < 5:
        push_error("Player did not build a visible procedural firearm model.")
        quit(1)
        return
    if game.player.weapon_name != "MP5" or game.player.ammo != 150 or game.player.reserve_ammo != 50:
        push_error("Player did not initialize with source MP5 ammunition values.")
        quit(1)
        return
    if game.spawn_plan.is_empty():
        push_error("Main scene did not load the source wave plan.")
        quit(1)
        return

    await create_timer(1.2).timeout
    var enemies := get_nodes_in_group("zombies")
    if enemies.is_empty():
        push_error("Wave director did not spawn any enemies.")
        quit(1)
        return

    var initial_alive: int = game.alive_zombies
    enemies[0].take_damage(100000.0)
    await process_frame
    if game.kills != 1 or game.alive_zombies != initial_alive - 1:
        push_error("Enemy death signal did not update the wave director.")
        quit(1)
        return

    game.wave = 3
    game.cash = 2000
    game._buy_next_weapon()
    if game.player.weapon_type.to_lower() == "shotgun" and game.player.weapon_root.get_child_count() < 6:
        push_error("Shotgun equipment did not rebuild the double-barrel weapon model.")
        quit(1)
        return
    if not game.owned_weapons.has("Winchester1200") or game.player.weapon_name != "Winchester1200":
        push_error("Weapon shop did not unlock and equip the first eligible source weapon.")
        quit(1)
        return
    var cash_before_ammo: int = game.cash
    game._buy_ammo()
    if game.player.reserve_ammo <= 50 or game.cash >= cash_before_ammo:
        push_error("Ammo purchase did not add reserve ammunition and deduct cash.")
        quit(1)
        return

    var saved_shotgun_reserve: int = game.player.reserve_ammo
    game._equip_weapon("MP5")
    game._equip_weapon("Winchester1200")
    if game.player.reserve_ammo != saved_shotgun_reserve:
        push_error("Switching weapons did not preserve each weapon ammunition inventory.")
        quit(1)
        return

    game.owned_weapons.erase("M16")
    game._on_campaign_completed({"weapon": "M16"}, 0)
    if not game.owned_weapons.has("M16"):
        push_error("Campaign mission completion did not unlock its configured weapon reward.")
        quit(1)
        return

    var boss_probe = ZombieScript.new()
    boss_probe.setup("FatCook", EnemyCatalog.get_enemy_config("FatCook"), 55.0, 9.0, 10.0, true)
    var summon_events: Array = []
    boss_probe.summon_minions_requested.connect(func(minion_type: String, count: int, _origin: Vector3): summon_events.append([minion_type, count]))
    boss_probe.take_damage(boss_probe.max_health * 0.51)
    if not summon_events.is_empty():
        push_error("FatCook must enter its half-health phase before the summon animation event.")
        quit(1)
        return
    boss_probe.trigger_boss_summon()
    if summon_events.size() != 1 or summon_events[0] != ["BoomerTimer", 8]:
        push_error("FatCook summon animation event did not request the source eight BoomerTimer minions.")
        quit(1)
        return
    var halloween_probe = ZombieScript.new()
    halloween_probe.setup("Halloween_E", EnemyCatalog.get_enemy_config("Halloween_E"), 55.0, 9.0, 10.0, true)
    var halloween_events: Array = []
    halloween_probe.summon_minions_requested.connect(func(minion_type: String, count: int, _origin: Vector3): halloween_events.append([minion_type, count]))
    halloween_probe.take_damage(halloween_probe.max_health * 0.51)
    if not halloween_events.is_empty():
        push_error("Halloween must not summon merely from crossing half health.")
        quit(1)
        return
    halloween_probe.trigger_boss_summon()
    if halloween_events.size() != 1 or halloween_events[0] != ["HalloweenSub_E", 3]:
        push_error("Elite Halloween summon event did not request the source three HalloweenSub_E minions.")
        quit(1)
        return
    var elite_fatcook_probe = ZombieScript.new()
    elite_fatcook_probe.setup("FatCook_E", EnemyCatalog.get_enemy_config("FatCook_E"), 55.0, 9.0, 10.0, true)
    var elite_fatcook_events: Array = []
    elite_fatcook_probe.summon_minions_requested.connect(func(minion_type: String, count: int, _origin: Vector3): elite_fatcook_events.append([minion_type, count]))
    elite_fatcook_probe.trigger_boss_summon()
    if elite_fatcook_events.size() != 1 or elite_fatcook_events[0] != ["BoomerTimer_E", 12]:
        push_error("Elite FatCook summon event did not request the source twelve BoomerTimer_E minions.")
        quit(1)
        return

    var normal_halloween_probe = ZombieScript.new()
    normal_halloween_probe.setup("Halloween", EnemyCatalog.get_enemy_config("Halloween"), 55.0, 9.0, 10.0, true)
    var normal_halloween_events: Array = []
    normal_halloween_probe.summon_minions_requested.connect(func(minion_type: String, count: int, _origin: Vector3): normal_halloween_events.append([minion_type, count]))
    normal_halloween_probe.trigger_boss_summon()
    if normal_halloween_events.size() != 1 or normal_halloween_events[0] != ["HalloweenSub", 2]:
        push_error("Normal Halloween summon event did not request the source two HalloweenSub minions.")
        quit(1)
        return

    var haoke_probe = ZombieScript.new()
    haoke_probe.setup("Haoke_A", EnemyCatalog.get_enemy_config("Haoke_A"), 55.0, 9.0, 10.0, true)
    haoke_probe._start_boss_rush(Vector3.FORWARD)
    if not haoke_probe._boss_rushing:
        push_error("Haoke boss charge attack did not enter its rush state.")
        quit(1)
        return
    var ice_probe = ZombieScript.new()
    ice_probe.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    var unfrozen_speed: float = ice_probe.move_speed
    ice_probe.apply_freeze(2.5)
    if ice_probe.move_speed != 0.0 or ice_probe._freeze_timer != 2.5:
        push_error("IceGun freeze effect did not stop zombie movement for the source duration.")
        quit(1)
        return
    if ice_probe._update_freeze(3.0) or not is_equal_approx(ice_probe.move_speed, unfrozen_speed):
        push_error("Frozen zombie did not recover its original movement speed.")
        quit(1)
        return
    var wrestler_probe = ZombieScript.new()
    wrestler_probe.setup("Wrestler", EnemyCatalog.get_enemy_config("Wrestler"), 55.0, 9.0, 10.0, true)
    var wrestler_target := Node3D.new()
    root.add_child(wrestler_target)
    root.add_child(wrestler_probe)
    wrestler_target.global_position = Vector3(504.0, 0.0, 500.0)
    wrestler_probe.global_position = Vector3(500.0, 0.0, 500.0)
    wrestler_probe.target = wrestler_target
    wrestler_probe.set("_wrestler_bellow_cooldown", 5.0)
    wrestler_probe.set("_wrestler_rush_cooldown", 5.0)
    if not wrestler_probe.call("_update_wrestler_special", 0.01) or not is_equal_approx(float(wrestler_probe.get("_wrestler_wind_cooldown")), 14.0):
        push_error("Wrestler Wind state did not load its source cooldown through the new skill state machine.")
        quit(1)
        return
    wrestler_target.queue_free()
    var rescue_follower = RescueFollowerScript.new()
    rescue_follower.setup(200.0, 1.8)
    root.add_child(rescue_follower)
    rescue_follower.add_to_group("npcs")
    rescue_follower.global_position = Vector3(101.5, 0.0, 100.0)
    var follower_health_before: float = rescue_follower.health
    var hostage_priority_probe = ZombieScript.new()
    hostage_priority_probe.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    root.add_child(hostage_priority_probe)
    hostage_priority_probe.global_position = Vector3(100.0, 0.0, 100.0)
    hostage_priority_probe.target = game.player
    hostage_priority_probe._select_target()
    if hostage_priority_probe.target != rescue_follower:
        push_error("Source Hostage attack priority did not select the nearest living NPC before the player.")
        quit(1)
        return
    hostage_priority_probe._ray_distance(hostage_priority_probe.global_position + Vector3.UP, Vector3.FORWARD, 1.0)
    hostage_priority_probe.queue_free()

    var player_priority_probe = ZombieScript.new()
    player_priority_probe.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    player_priority_probe.attack_priority = "Player"
    root.add_child(player_priority_probe)
    player_priority_probe.global_position = Vector3(100.0, 0.0, 100.0)
    player_priority_probe._select_target()
    if player_priority_probe.target != game.player:
        push_error("Source Player attack priority must select a living player before nearby NPC hostages.")
        quit(1)
        return
    player_priority_probe.queue_free()

    var enchanted_target = ZombieScript.new()
    enchanted_target.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    enchanted_target.is_charmed = true
    enchanted_target.add_to_group("zombies")
    root.add_child(enchanted_target)
    enchanted_target.global_position = Vector3(101.5, 0.0, 100.0)
    var enchanted_health_before: float = enchanted_target.health
    var normal_boomer = ZombieScript.new()
    normal_boomer.setup("Boomer", EnemyCatalog.get_enemy_config("Boomer"), 55.0, 9.0, 10.0, false)
    root.add_child(normal_boomer)
    normal_boomer.global_position = Vector3(100.0, 0.0, 100.0)
    normal_boomer._explode()
    if not (enchanted_target.health < enchanted_health_before):
        push_error("Normal Boomer must damage enchanted enemies in the source Enemy_Enchant_Set.")
        quit(1)
        return
    if not (rescue_follower.health < follower_health_before):
        push_error("Normal Boomer must damage the source NPC_Set through FollowerController.OnHit.")
        quit(1)
        return
    enchanted_target.queue_free()
    rescue_follower.queue_free()

    boss_probe.free()
    halloween_probe.free()
    elite_fatcook_probe.free()
    normal_halloween_probe.free()
    haoke_probe.free()
    wrestler_probe.free()
    ice_probe.free()

    var alive_before_summon: int = game.alive_zombies
    game._on_boss_summon_requested("BoomerTimer", 2, game.player.global_position)
    var summoned_minions: Array = get_nodes_in_group("zombies").filter(func(enemy): return str(enemy.name).begins_with("BoomerTimer_Summoned_"))
    if summoned_minions.size() != 2 or game.alive_zombies != alive_before_summon + 2:
        push_error("Boss summon signal did not spawn and register the requested BoomerTimer minions.")
        quit(1)
        return
    for summoned_minion in summoned_minions:
        summoned_minion.queue_free()
    game.alive_zombies = alive_before_summon

    game.wave = 1
    game._start_next_wave()
    if game.wave != 2 or not game.campaign.is_rescue_mission() or not is_instance_valid(game.extraction_marker) or not is_instance_valid(game.rescue_npc):
        push_error("Campaign rescue mission did not create its survivor and extraction markers.")
        quit(1)
        return
    if not game.active_map_scene.ends_with("/COM2_ZERO_1.unity") or game.map_root.get_node_or_null("Com2Zero1Nest_06") == null or game.map_root.get_node_or_null("ZeroUpperPlatform") == null:
        push_error("Level 2 rescue mission did not load the extracted COM2 ZERO 1 map and its source landmarks.")
        quit(1)
        return
    if absf(game.player.global_position.y - (-12.668945)) > 0.01:
        push_error("COM2 ZERO 1 player spawn did not preserve the source lower-floor elevation.")
        quit(1)
        return
    if game.rescue_npc.position.distance_to(Vector3(-1.8678164, 0.15625, -20.907072)) > 0.01 or game.extraction_marker.position.distance_to(Vector3(-0.5183904, 1.55625, 3.750616)) > 0.01:
        push_error("COM2 ZERO 1 survivor or extraction marker did not use its source transform.")
        quit(1)
        return
    if game.hud.objective_label.text != "FIND AND RESCUE: MIKE":
        push_error("Campaign objective was not displayed persistently in the HUD.")
        quit(1)
        return
    game.player.global_position = game.rescue_npc.global_position
    game.rescue_npc.take_damage(100000.0)
    game._try_extract()
    if game.campaign.rescue_person_found or game.hud.message_label.text != "SURVIVOR DOWN":
        push_error("A dead follower must not be accepted as a rescued campaign survivor.")
        quit(1)
        return
    game._create_rescue_npc("Mike")
    game.player.global_position = game.rescue_npc.global_position
    game._try_extract()
    if not game.campaign.rescue_person_found:
        push_error("Player interaction did not rescue the living campaign survivor.")
        quit(1)
        return
    game.wave_cleared = true
    game.campaign.on_wave_cleared()
    game.player.global_position = game.extraction_marker.global_position
    game._try_extract()
    if not game.campaign.completed_levels.has(2) or is_instance_valid(game.rescue_npc):
        push_error("Survivor extraction did not complete and clean up the campaign mission.")
        quit(1)
        return

    game.wave = 2
    game._start_next_wave()
    if game.wave != 3 or not game.active_map_scene.ends_with("/Junkyard.unity"):
        push_error("Campaign level 3 did not switch to its imported Junkyard scene.")
        quit(1)
        return
    if game.map_root.get_node_or_null("JunkyardNest_17") == null or game.map_root.get_node_or_null("car_18") == null:
        push_error("Junkyard map blockout did not create the extracted nest and vehicle anchors.")
        quit(1)
        return

    game.wave = 5
    game._start_next_wave()
    if game.wave != 6 or not game.active_map_scene.ends_with("/Depot.unity"):
        push_error("Campaign level 6 did not switch to its imported Depot scene.")
        quit(1)
        return
    if game.map_root.get_node_or_null("DepotNest_16") == null or game.map_root.get_node_or_null("container_07") == null:
        push_error("Depot map blockout did not create the extracted nest and container anchors.")
        quit(1)
        return

    game.wave = 8
    game._start_next_wave()
    if game.wave != 9 or not game.campaign.is_rescue_mission() or not is_instance_valid(game.rescue_npc) or not is_instance_valid(game.extraction_marker) or not game.active_map_scene.ends_with("/COM2_NORMAL_1.unity") or game.map_root.get_node_or_null("Com2Normal1Nest_06") == null or game.map_root.get_node_or_null("Normal1SewerRamp") == null:
        push_error("Campaign level 9 did not load the extracted COM2 NORMAL 1 rescue map.")
        quit(1)
        return
    if absf(game.player.global_position.y - 0.11328125) > 0.01 or game.rescue_npc.position.distance_to(Vector3(-1.8678164, 0.15625, -20.907072)) > 0.01:
        push_error("COM2 NORMAL 1 player or survivor did not use its source transform.")
        quit(1)
        return
    var normal1_nests: Array = game.map_spawns["nest_spawns"]
    game.map_spawns["nest_spawns"] = [[31.184433, -2.8935547, -20.074247]]
    game._spawn_zombie("Zombie", "nest")
    var spawn_probe: Node3D = game.get_child(game.get_child_count() - 1) as Node3D
    if absf(spawn_probe.global_position.y - (-2.8935547)) > 0.01:
        push_error("COM2 NORMAL 1 sewer nest spawn did not preserve its lower channel elevation.")
        quit(1)
        return
    spawn_probe.queue_free()
    game.alive_zombies = maxi(0, game.alive_zombies - 1)
    game.map_spawns["nest_spawns"] = normal1_nests
    game.player.global_position = game.rescue_npc.global_position
    game._try_extract()
    if not game.campaign.rescue_person_found:
        push_error("COM2 NORMAL 1 survivor interaction did not complete.")
        quit(1)
        return
    game.wave_cleared = true
    game.campaign.on_wave_cleared()
    game.player.global_position = game.extraction_marker.global_position
    game._try_extract()
    if not game.campaign.completed_levels.has(9):
        push_error("COM2 NORMAL 1 extraction did not complete campaign level 9.")
        quit(1)
        return

    game.wave = 11
    game._start_next_wave()
    if game.wave != 12 or not game.active_map_scene.ends_with("/Church.unity"):
        push_error("Campaign level 12 did not switch to its imported Church scene.")
        quit(1)
        return
    if game.map_root.get_node_or_null("ChurchNest_22") == null or game.map_root.get_node_or_null("tombstone_23") == null:
        push_error("Church map blockout did not create the extracted nest and graveyard anchors.")
        quit(1)
        return

    game.wave = 13
    game._start_next_wave()
    if game.wave != 14 or not game.campaign.is_rescue_mission() or not is_instance_valid(game.rescue_npc) or not is_instance_valid(game.extraction_marker) or not game.active_map_scene.ends_with("/COM2_NORMAL_2.unity") or game.map_root.get_node_or_null("Com2Normal2Nest_06") == null:
        push_error("Campaign level 14 did not load the extracted COM2 NORMAL 2 rescue map.")
        quit(1)
        return
    if absf(game.player.global_position.y - 0.081) > 0.01 or game.rescue_npc.position.distance_to(Vector3(-1.8678164, 0.15625, -20.907072)) > 0.01:
        push_error("COM2 NORMAL 2 player or survivor did not use its source transform.")
        quit(1)
        return
    game.player.global_position = game.rescue_npc.global_position
    game._try_extract()
    game.wave_cleared = true
    game.campaign.on_wave_cleared()
    game.player.global_position = game.extraction_marker.global_position
    game._try_extract()
    if not game.campaign.completed_levels.has(14):
        push_error("COM2 NORMAL 2 extraction did not complete campaign level 14.")
        quit(1)
        return

    game.wave = 18
    game._start_next_wave()
    if game.wave != 19 or not game.campaign.is_rescue_mission() or not is_instance_valid(game.rescue_npc) or not is_instance_valid(game.extraction_marker) or not game.active_map_scene.ends_with("/COM2_NORMAL_3.unity") or game.map_root.get_node_or_null("Com2Normal3Nest_08") == null or game.map_root.get_node_or_null("Normal3NorthPlatform") == null:
        push_error("Campaign level 19 did not load the extracted COM2 NORMAL 3 elevated rescue map.")
        quit(1)
        return
    if absf(game.player.global_position.y - 0.095) > 0.01 or game.rescue_npc.position.distance_to(Vector3(-1.8678164, 0.15625, -20.907072)) > 0.01:
        push_error("COM2 NORMAL 3 player or survivor did not use its source transform.")
        quit(1)
        return
    game.player.global_position = game.rescue_npc.global_position
    game._try_extract()
    game.wave_cleared = true
    game.campaign.on_wave_cleared()
    game.player.global_position = game.extraction_marker.global_position
    game._try_extract()
    if not game.campaign.completed_levels.has(19):
        push_error("COM2 NORMAL 3 extraction did not complete campaign level 19.")
        quit(1)
        return

    game.wave = 19
    game._start_next_wave()
    if game.wave != 20 or not game.campaign.is_boss_mission() or game.campaign.get_boss_to_spawn() != "Halloween" or not game.active_map_scene.ends_with("/Junkyard.unity") or game.map_root.get_node_or_null("JunkyardNest_17") == null:
        push_error("Campaign level 20 did not reuse the Junkyard map for its Halloween boss encounter.")
        quit(1)
        return

    var campaign_boss = game._get_active_boss()
    if not is_instance_valid(campaign_boss):
        game._spawn_zombie("Halloween", "grave", true)
        campaign_boss = game._get_active_boss()
    if not is_instance_valid(campaign_boss):
        push_error("Campaign level 20 did not create its Halloween boss for the death-state test.")
        quit(1)
        return
    campaign_boss.take_damage(float(campaign_boss.health) + 1.0)
    if game.campaign.completed_levels.has(20):
        push_error("Campaign boss mission must not complete immediately on lethal damage.")
        quit(1)
        return
    campaign_boss._physics_process(0.29)
    campaign_boss._physics_process(0.02)
    if game.campaign.completed_levels.has(20):
        push_error("Campaign boss mission must wait for the full source Death01 animation.")
        quit(1)
        return
    campaign_boss._physics_process(0.68)
    if game.campaign.completed_levels.has(20):
        push_error("Campaign boss mission completed before the source Death01 end callback.")
        quit(1)
        return
    campaign_boss._physics_process(0.02)
    if not game.campaign.completed_levels.has(20):
        push_error("Campaign boss mission did not complete on the source Death01 end callback.")
        quit(1)
        return

    game.wave = 24
    game._start_next_wave()
    if game.wave != 25 or not game.campaign.is_boss_mission() or not game.active_map_scene.ends_with("/Lab_Boss_02.unity") or game.map_root.get_node_or_null("LabBossNest_10") == null or game.map_root.get_node_or_null("LabBossSpawnAnchor") == null:
        push_error("Campaign level 25 did not load the Lab Boss 02 arena and source boss anchor.")
        quit(1)
        return
    if game.campaign.get_boss_to_spawn() != "Shark" or absf(game.player.global_position.y - (-4.7773438)) > 0.01:
        push_error("Lab Boss 02 campaign boss or player spawn did not match the source configuration.")
        quit(1)
        return
    game._spawn_zombie("Shark", "grave", true)
    var shark_probe: Node3D = game.get_child(game.get_child_count() - 1) as Node3D
    if shark_probe.global_position.distance_to(Vector3(40.937197, -4.77539075, -9.21096797)) > 3.1:
        push_error("Shark boss did not spawn near the extracted Lab Boss 02 boss anchor.")
        quit(1)
        return
    shark_probe.queue_free()
    game.alive_zombies = maxi(0, game.alive_zombies - 1)

    game.wave = 34
    game._start_next_wave()
    if game.wave != 35 or not game.campaign.is_boss_mission() or not game.active_map_scene.ends_with("/Lab_Boss_01.unity") or game.map_root.get_node_or_null("LabBossNest_11") == null:
        push_error("Campaign level 35 did not load the Lab Boss 01 arena.")
        quit(1)
        return
    if game.campaign.get_boss_to_spawn() != "Haoke_B" or absf(game.player.global_position.y - (-4.817383)) > 0.01:
        push_error("Lab Boss 01 campaign boss or player spawn did not match the source configuration.")
        quit(1)
        return
    game._spawn_zombie("Haoke_B", "grave", true)
    var haoke_spawn_probe: Node3D = game.get_child(game.get_child_count() - 1) as Node3D
    if haoke_spawn_probe.global_position.distance_to(Vector3(27.866288, -4.77539075, -39.83679197)) > 3.1:
        push_error("Haoke_B did not spawn near the extracted Lab Boss 01 boss anchor.")
        quit(1)
        return
    haoke_spawn_probe.queue_free()
    game.alive_zombies = maxi(0, game.alive_zombies - 1)

    game.wave = 44
    game._start_next_wave()
    var boss_groups: Array = game.spawn_plan.filter(func(group): return bool(group.get("boss", false)))
    if game.wave != 45 or boss_groups.size() != 1 or boss_groups[0].get("type", "") != "FatCook":
        push_error("Wave director did not append the source day-45 FatCook boss encounter.")
        quit(1)
        return
    if not game._select_standalone_map("easy2") or not game.active_map_scene.ends_with("/COM2_EASY_2.unity") or game.map_root.get_node_or_null("EasyVariantNest_10") == null:
        push_error("Standalone COM2 EASY 2 selection did not build all ten source nest anchors.")
        quit(1)
        return
    if game.player.global_position.distance_to(Vector3(21.68729, 0.13769531, 2.396586)) > 0.02:
        push_error("COM2 EASY 2 player spawn did not use the extracted Unity transform.")
        quit(1)
        return
    var easy2_wall = game.map_root.get_node_or_null("Wall_NorthEast")
    if easy2_wall == null or easy2_wall.get_child_count() < 2 or easy2_wall.get_child(1) is not CollisionShape3D:
        push_error("COM2 EASY 2 imported wall anchor is missing collision geometry.")
        quit(1)
        return
    if not game._select_standalone_map("easy3") or not game.active_map_scene.ends_with("/COM2_EASY_3.unity") or game.map_root.get_node_or_null("EasyVariantNest_09") == null:
        push_error("Standalone COM2 EASY 3 selection did not build all nine source nest anchors.")
        quit(1)
        return
    if game.player.global_position.distance_to(Vector3(19.38311, 0.08105469, 21.752228)) > 0.02:
        push_error("COM2 EASY 3 player spawn did not use the extracted Unity transform.")
        quit(1)
        return

    if not game._select_standalone_map("hard1") or not game.active_map_scene.ends_with("/COM2_HARD_1.unity") or game.map_root.get_node_or_null("EasyVariantNest_12") == null:
        push_error("Standalone COM2 HARD 1 selection did not build all twelve source nest anchors.")
        quit(1)
        return
    if game.player.global_position.distance_to(Vector3(-39.826435, 0.12109375, -6.1866913)) > 0.02:
        push_error("COM2 HARD 1 player spawn did not use the extracted Unity transform.")
        quit(1)
        return
    var elevated_hard_nest = game.map_root.get_node_or_null("EasyVariantNest_05")
    if elevated_hard_nest == null or absf(elevated_hard_nest.position.y - 3.0419922) > 0.01:
        push_error("COM2 HARD 1 elevated nest did not preserve its source height.")
        quit(1)
        return

    var kill_map_checks := [
        ["kill1", 10, "COM2_KILL_1"],
        ["kill2", 10, "COM2_KILL_2"],
        ["kill3", 12, "COM2_KILL_3"],
        ["kill4", 6, "COM2_KILL_4"],
        ["kill5", 16, "COM2_KILL_5"],
        ["kill6", 16, "COM2_KILL_6"]
    ]
    for check in kill_map_checks:
        var kill_map_name: String = check[0]
        var expected_nests: int = check[1]
        var expected_scene: String = check[2]
        if not game._select_standalone_map(kill_map_name):
            push_error("Standalone " + expected_scene + " selection failed.")
            quit(1)
            return
        if not game.active_map_scene.ends_with("/" + expected_scene + ".unity") or game.map_spawns.get("nest_spawns", []).size() != expected_nests:
            push_error(expected_scene + " did not load its extracted source scene and nest count.")
            quit(1)
            return
        if game.map_root.get_node_or_null("EasyVariantNest_%02d" % expected_nests) == null:
            push_error(expected_scene + " blockout is missing its final extracted nest.")
            quit(1)
            return
        if not is_finite(game.player.global_position.x) or not is_finite(game.player.global_position.z):
            push_error(expected_scene + " player spawn is not finite.")
            quit(1)
            return
        var expected_player_spawn := Vector3(game.map_spawns["player_spawn"][0], game.map_spawns["player_spawn"][1], game.map_spawns["player_spawn"][2])
        if game.player.global_position.distance_to(expected_player_spawn) > 0.02:
            push_error(expected_scene + " player did not use its extracted spawn transform.")
            quit(1)
            return
        if absf(game.map_spawns["arena_center"][1] - expected_player_spawn.y) > 0.02:
            push_error(expected_scene + " floor elevation does not align with the source player spawn.")
            quit(1)
            return

    var lab_map_checks := [
        ["labdefend1", 10, "Lab_Defend_01"],
        ["labdefend2", 9, "Lab_Defend_02"],
        ["labkill1", 5, "Lab_Kill_01"],
        ["labkill2", 8, "Lab_Kill_02"],
        ["labkill3", 9, "Lab_Kill_03"]
    ]
    for check in lab_map_checks:
        var lab_map_name: String = check[0]
        var expected_nests: int = check[1]
        var expected_scene: String = check[2]
        if not game._select_standalone_map(lab_map_name):
            push_error("Standalone " + expected_scene + " selection failed.")
            quit(1)
            return
        if not game.active_map_scene.ends_with("/" + expected_scene + ".unity") or game.map_spawns.get("nest_spawns", []).size() != expected_nests:
            push_error(expected_scene + " did not load its source spawn layout.")
            quit(1)
            return
        if game.map_root.get_node_or_null("LabArenaNest_%02d" % expected_nests) == null:
            push_error(expected_scene + " blockout is missing a zombie nest.")
            quit(1)
            return
        if not is_finite(game.player.global_position.x) or not is_finite(game.player.global_position.z):
            push_error(expected_scene + " player spawn is not finite.")
            quit(1)
            return
        var expected_lab_spawn := Vector3(game.map_spawns["player_spawn"][0], game.map_spawns["player_spawn"][1], game.map_spawns["player_spawn"][2])
        if game.player.global_position.distance_to(expected_lab_spawn) > 0.02:
            push_error(expected_scene + " player did not use its extracted spawn transform.")
            quit(1)
            return
        if absf(game.map_spawns["arena_center"][1] - expected_lab_spawn.y) > 0.02:
            push_error(expected_scene + " floor elevation does not align with the source player spawn.")
            quit(1)
            return

    if not game._select_standalone_map("street"):
        push_error("Standalone Street selection failed.")
        quit(1)
        return
    if not game.active_map_scene.ends_with("/Street.unity") or game.map_spawns.get("nest_spawns", []).size() != 27:
        push_error("Street did not load its extracted source spawn layout.")
        quit(1)
        return
    if game.map_root.get_node_or_null("StreetNest_27") == null:
        push_error("Street blockout is missing its final extracted nest.")
        quit(1)
        return
    var street_spawn := Vector3(game.map_spawns["player_spawn"][0], game.map_spawns["player_spawn"][1], game.map_spawns["player_spawn"][2])
    if game.player.global_position.distance_to(street_spawn) > 0.02:
        push_error("Street player did not use its extracted spawn transform.")
        quit(1)
        return

    if not game._select_standalone_map("tutorial"):
        push_error("Standalone GameTutorial selection failed.")
        quit(1)
        return
    if not game.active_map_scene.ends_with("/GameTutorial.unity") or game.map_spawns.get("nest_spawns", []).size() != 6:
        push_error("GameTutorial did not load its extracted source spawn layout.")
        quit(1)
        return
    if game.map_root.get_node_or_null("StreetNest_06") == null:
        push_error("GameTutorial blockout is missing a zombie nest.")
        quit(1)
        return
    var tutorial_spawn := Vector3(game.map_spawns["player_spawn"][0], game.map_spawns["player_spawn"][1], game.map_spawns["player_spawn"][2])
    if game.player.global_position.distance_to(tutorial_spawn) > 0.02:
        push_error("GameTutorial player did not use its extracted spawn transform.")
        quit(1)
        return
    if not game.map_spawns.has("boss_spawn") or not game.map_spawns.has("convoy_spawn") or not game.map_spawns.has("rescue_spawn"):
        push_error("GameTutorial source boss and NPC spawn anchors are missing.")
        quit(1)
        return

    game.standalone_map_name = ""
    game.side_quest_mode = true
    game.side_quest_level = 4
    game.active_side_quest = {"mode": 3, "scene": "Church", "description": "Recover Supplies"}
    game.wave = 3
    game._start_next_wave()
    if not game.active_map_scene.ends_with("/Church.unity") or not is_instance_valid(game.resource_worker) or not is_instance_valid(game.resource_mission):
        push_error("Resource side quest did not load its source map, worker, and mission controller.")
        quit(1)
        return
    if game.resource_worker.global_position.distance_to(Vector3(-20.570702, 0.15625, -19.949703)) > 0.01 or game.resource_worker.get("move_speed") != 3.2:
        push_error("Resource worker did not use the extracted Church spawn or source walk speed.")
        quit(1)
        return
    var resource_navigation = game.map_root.get_node_or_null("RuntimeNavigationRegion")
    if resource_navigation == null or resource_navigation.navigation_mesh == null or resource_navigation.navigation_mesh.get_polygon_count() <= 0:
        push_error("Church resource mission did not bake a usable navigation mesh from the imported collision blockout.")
        quit(1)
        return
    await physics_frame
    await physics_frame
    var church_nav_map: RID = resource_navigation.get_navigation_map()
    var initial_navigation_iteration := NavigationServer3D.map_get_iteration_id(church_nav_map)
    var navigation_sync_wait := 0
    while NavigationServer3D.map_get_iteration_id(church_nav_map) < initial_navigation_iteration + 2 and navigation_sync_wait < 120:
        await process_frame
        navigation_sync_wait += 1
    var closest_worker_start := NavigationServer3D.map_get_closest_point(church_nav_map, game.resource_worker.global_position)
    var closest_worker_target := NavigationServer3D.map_get_closest_point(church_nav_map, game.resource_pickup_marker.global_position)
    var church_worker_path: PackedVector3Array = NavigationServer3D.map_get_path(church_nav_map, closest_worker_start, closest_worker_target, true)
    if church_worker_path.size() < 2:
        push_error("Church worker path query failed. polygons=%d map_iteration=%d waited_frames=%d start_error=%s target_error=%s start=%s target=%s" % [resource_navigation.navigation_mesh.get_polygon_count(), NavigationServer3D.map_get_iteration_id(church_nav_map), navigation_sync_wait, closest_worker_start.distance_to(game.resource_worker.global_position), closest_worker_target.distance_to(game.resource_pickup_marker.global_position), closest_worker_start, closest_worker_target])
        quit(1)
        return
    var worker_distance_before: float = game.resource_worker.global_position.distance_to(game.resource_pickup_marker.global_position)
    for movement_frame in range(75):
        await physics_frame
    var worker_distance_after: float = game.resource_worker.global_position.distance_to(game.resource_pickup_marker.global_position)
    if worker_distance_after >= worker_distance_before - 1.0:
        push_error("Resource worker did not advance along its baked NavigationAgent path. before=%s after=%s" % [worker_distance_before, worker_distance_after])
        quit(1)
        return
    if game.alive_zombies <= 0:
        push_error("Resource mission did not begin spawning its first source wave after the one-second start delay.")
        quit(1)
        return
    var resource_spawn_started: bool = game.resource_spawn_active
    game.resource_spawn_active = false
    for spawned_enemy in get_nodes_in_group("zombies"):
        spawned_enemy.queue_free()
    game.alive_zombies = 0
    var nav_zombie = ZombieScript.new()
    nav_zombie.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    nav_zombie.is_charmed = true
    nav_zombie.target = game.resource_pickup_marker
    game.add_child(nav_zombie)
    nav_zombie.global_position = game.resource_worker.global_position + Vector3(2.0, 0.0, 0.0)
    await physics_frame
    await physics_frame
    var zombie_navigation_path: PackedVector3Array = nav_zombie.get_node("NavigationAgent").get_current_navigation_path()
    if zombie_navigation_path.size() < 2:
        push_error("Enemy ControllerNavPath port did not produce a NavigationAgent path on the baked Church map.")
        quit(1)
        return
    nav_zombie.queue_free()
    print("Church worker and enemy navigation checks passed; validating remaining resource maps.")
    for resource_scene in ["Depot", "Junkyard", "COM2_KILL_3"]:
        print("Baking resource navigation for %s." % resource_scene)
        var previous_iteration := NavigationServer3D.map_get_iteration_id(church_nav_map)
        game.standalone_map_name = ""
        game._ensure_map_for_quest({"scene": resource_scene})
        game._ensure_runtime_navigation()
        print("Baked resource navigation for %s." % resource_scene)
        var route_region = game.map_root.get_node_or_null("RuntimeNavigationRegion")
        if route_region == null or route_region.navigation_mesh == null or route_region.navigation_mesh.get_polygon_count() <= 0:
            push_error("%s did not produce a usable runtime navigation mesh for its resource mission." % resource_scene)
            quit(1)
            return
        var route_map: RID = route_region.get_navigation_map()
        var sync_frames := 0
        while NavigationServer3D.map_get_iteration_id(route_map) < previous_iteration + 2 and sync_frames < 120:
            await process_frame
            sync_frames += 1
        var route_start: Vector3 = game._vector3_from_data(game.map_spawns.get("resource_worker_spawn", [0.0, 0.0, 0.0]))
        var route_pickup: Vector3 = game._vector3_from_data(game.map_spawns.get("resource_pickup", [0.0, 0.0, 0.0]))
        var route_home: Vector3 = game._vector3_from_data(game.map_spawns.get("resource_home", [0.0, 0.0, 0.0]))
        var pickup_start := NavigationServer3D.map_get_closest_point(route_map, route_start)
        var pickup_end := NavigationServer3D.map_get_closest_point(route_map, route_pickup)
        var home_end := NavigationServer3D.map_get_closest_point(route_map, route_home)
        var pickup_path: PackedVector3Array = NavigationServer3D.map_get_path(route_map, pickup_start, pickup_end, true)
        var home_path: PackedVector3Array = NavigationServer3D.map_get_path(route_map, pickup_end, home_end, true)
        var start_snap_error := pickup_start.distance_to(route_start)
        var pickup_snap_error := pickup_end.distance_to(route_pickup)
        var home_snap_error := home_end.distance_to(route_home)
        if pickup_path.size() < 2 or home_path.size() < 2 or start_snap_error > 1.0 or pickup_snap_error > 1.0 or home_snap_error > 1.0:
            push_error("%s resource route is not connected to its actual anchors. pickup=%d home=%d start_delta=%s pickup_delta=%s home_delta=%s" % [resource_scene, pickup_path.size(), home_path.size(), start_snap_error, pickup_snap_error, home_snap_error])
            quit(1)
            return
        print("%s worker routes validated." % resource_scene)
    if game.resource_pickup_marker.global_position.distance_to(Vector3(-26.68949, 0.15625, -6.6668034)) > 0.01 or game.resource_home_marker.global_position.distance_to(Vector3(29.786257, 0.10644531, 14.589769)) > 0.01:
        push_error("Resource worker pickup or delivery marker did not preserve source scene transforms.")
        quit(1)
        return
    var selected_resource_wave: Dictionary = game.resource_mission.get("selected_wave")
    var first_resource_entry: Dictionary = selected_resource_wave.get("spawn_info_list", [])[0]
    if game.supply_cache != null or not game.spawn_plan.is_empty() or not resource_spawn_started or str(first_resource_entry.get("type", "")) != "Zombie_Commis":
        push_error("Resource side quest did not start the continuous source NPC mission wave loop.")
        quit(1)
        return
    if game.resource_mission.call("get_progress_text") != "0 / 2":
        push_error("Resource mission did not initialize its two-delivery objective.")
        quit(1)
        return
    game.resource_mission.call("add_resources", 1)
    if game.resource_mission.call("get_progress_text") != "1 / 2" or game.game_over:
        push_error("First resource delivery did not update progress without completing the mission.")
        quit(1)
        return
    game.resource_mission.call("add_resources", 1)
    if not game.game_over or game.hud.objective_label.text != "SIDE QUEST COMPLETE":
        push_error("Second resource delivery did not complete the resource side quest.")
        quit(1)
        return
    game.game_over = false

    game.player.take_damage(100000.0)
    if not game.game_over:
        push_error("Player death did not end the game.")
        quit(1)
        return

    print("Gameplay runtime checks passed: scene, player, source wave spawn, enemy death, and game-over.")
    game.queue_free()
    quit(0)
