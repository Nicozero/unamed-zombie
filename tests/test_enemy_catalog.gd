extends SceneTree

const EnemyCatalog = preload("res://scripts/enemy_catalog.gd")

class MeleeDummy:
    extends CharacterBody3D
    var health := 100.0
    func take_damage(amount: float) -> void:
        health = maxf(0.0, health - amount)

class TargetDummy:
    extends CharacterBody3D
    var health := 100.0
    var is_dead := false
    func take_damage(amount: float) -> void:
        health = maxf(0.0, health - amount)
        is_dead = health <= 0.0

func _initialize() -> void:
    call_deferred("_run_checks")

func _run_checks() -> void:
    EnemyCatalog.load_all()
    var failures: Array[String] = []
    const ZombieScript = preload("res://scripts/zombie.gd")
    const DecoyScript = preload("res://scripts/skill_decoy.gd")
    var melee_attacker = ZombieScript.new()
    melee_attacker.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    root.add_child(melee_attacker)
    var melee_player = MeleeDummy.new()
    melee_player.add_to_group("player")
    root.add_child(melee_player)
    melee_player.global_position = Vector3(0.0, 0.0, -0.9)
    var melee_npc = MeleeDummy.new()
    melee_npc.add_to_group("npcs")
    root.add_child(melee_npc)
    melee_npc.global_position = Vector3(0.8, 0.0, 0.1)
    var melee_guardian = DecoyScript.new()
    melee_guardian.setup(100.0, 10.0, 5.0, 30.0, 5.0)
    root.add_child(melee_guardian)
    melee_guardian.global_position = Vector3(-0.8, 0.0, 0.1)
    melee_attacker.call("_damage_zombie_melee_targets")
    if melee_player.health >= 100.0 or melee_npc.health >= 100.0 or melee_guardian.health >= 100.0:
        failures.append("Normal Zombie melee must hit every overlapping player, NPC, and GuardianForce target.")
    melee_player.remove_from_group("player")
    melee_npc.remove_from_group("npcs")
    melee_player.queue_free()
    melee_npc.queue_free()
    melee_guardian.queue_free()
    melee_attacker.queue_free()

    var melee_charmed_attacker = ZombieScript.new()
    melee_charmed_attacker.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    melee_charmed_attacker.is_charmed = true
    melee_charmed_attacker.add_to_group("zombies")
    root.add_child(melee_charmed_attacker)
    var melee_uncharmed_target = ZombieScript.new()
    melee_uncharmed_target.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    melee_uncharmed_target.add_to_group("zombies")
    root.add_child(melee_uncharmed_target)
    melee_uncharmed_target.global_position = Vector3(0.0, 0.0, -0.9)
    var melee_charmed_target = ZombieScript.new()
    melee_charmed_target.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    melee_charmed_target.is_charmed = true
    melee_charmed_target.add_to_group("zombies")
    root.add_child(melee_charmed_target)
    melee_charmed_target.global_position = Vector3(0.0, 0.0, 0.9)
    var uncharmed_health_before: float = melee_uncharmed_target.health
    var charmed_health_before: float = melee_charmed_target.health
    melee_charmed_attacker.call("_damage_zombie_melee_targets")
    if melee_uncharmed_target.health >= uncharmed_health_before or not is_equal_approx(melee_charmed_target.health, charmed_health_before):
        failures.append("Charmed Zombie melee must damage uncharmed enemies only, matching Enemy_Set targeting.")
    melee_charmed_attacker.remove_from_group("zombies")
    melee_uncharmed_target.remove_from_group("zombies")
    melee_charmed_target.remove_from_group("zombies")
    melee_charmed_attacker.queue_free()
    melee_uncharmed_target.queue_free()
    melee_charmed_target.queue_free()
    # EnemyController retains a valid target between its two-second checks.
    var target_probe = ZombieScript.new()
    target_probe.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    target_probe.attack_priority = "Hostage"
    root.add_child(target_probe)
    var first_hostage = TargetDummy.new()
    first_hostage.add_to_group("npcs")
    root.add_child(first_hostage)
    first_hostage.global_position = Vector3(4.0, 0.0, 0.0)
    var second_hostage = TargetDummy.new()
    second_hostage.add_to_group("npcs")
    root.add_child(second_hostage)
    second_hostage.global_position = Vector3(8.0, 0.0, 0.0)
    target_probe._refresh_target_if_needed(0.0)
    if target_probe.target != first_hostage:
        failures.append("Hostage-priority enemies should initially select the nearest live NPC.")
    second_hostage.global_position = Vector3(1.0, 0.0, 0.0)
    target_probe._refresh_target_if_needed(1.0)
    if target_probe.target != first_hostage:
        failures.append("EnemyController should retain its valid target instead of switching to a newly nearer NPC.")
    first_hostage.free()
    target_probe._refresh_target_if_needed(1.0)
    if target_probe.target != second_hostage:
        failures.append("EnemyController should reacquire a replacement target after its current target is lost.")
    var threat_player = TargetDummy.new()
    threat_player.add_to_group("player")
    root.add_child(threat_player)
    target_probe.take_weapon_damage(5.0, "rifle", 0.0, true, threat_player)
    target_probe._target_refresh_timer = 0.0
    target_probe._refresh_target_if_needed(0.0)
    if target_probe.target != threat_player or not is_equal_approx(float(target_probe._hatred_set.get(threat_player, 0.0)), 6.0):
        failures.append("EnemyController must switch to the highest-hatred attacker at its two-second check, using initial hate 1 plus hit damage.")
    var skill_attacker := TargetDummy.new()
    root.add_child(skill_attacker)
    target_probe.take_damage(3.0, true, skill_attacker)
    if not is_equal_approx(float(target_probe._hatred_set.get(skill_attacker, 0.0)), 4.0) or not is_equal_approx(target_probe._injured_timer, 0.9):
        failures.append("Player skill damage must contribute to the hate table and enter the source injured state.")
    var enemy_attacker := TargetDummy.new()
    root.add_child(enemy_attacker)
    target_probe.take_damage(2.0, false, enemy_attacker)
    if not is_equal_approx(float(target_probe._hatred_set.get(enemy_attacker, 0.0)), 3.0) or not is_equal_approx(target_probe._injured_timer, 0.9):
        failures.append("Non-player enemy hits must register their attacker and enter the source injured state.")
    skill_attacker.queue_free()
    enemy_attacker.queue_free()
    threat_player.remove_from_group("player")
    target_probe.free()
    second_hostage.free()
    threat_player.free()

    # Charmed enemies reacquire another uncharmed zombie after their target dies.
    var taunt_hate_probe = ZombieScript.new()
    taunt_hate_probe.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    root.add_child(taunt_hate_probe)
    var taunt_original_target = TargetDummy.new()
    taunt_original_target.add_to_group("npcs")
    root.add_child(taunt_original_target)
    taunt_hate_probe.target = taunt_original_target
    taunt_hate_probe._remember_hate_target(taunt_original_target)
    var taunt_decoy := Node3D.new()
    root.add_child(taunt_decoy)
    taunt_hate_probe.apply_permanent_taunt(taunt_decoy)
    if taunt_hate_probe.target != taunt_decoy or not is_equal_approx(float(taunt_hate_probe._hatred_set.get(taunt_decoy, 0.0)), 1000.0):
        failures.append("Scarecrow taunt must add the source 1000 hate to the decoy target.")
    taunt_decoy.free()
    taunt_hate_probe._physics_process(0.1)
    if taunt_hate_probe.permanent_taunt_active or taunt_hate_probe.target != taunt_original_target or taunt_hate_probe._hatred_set.has(taunt_decoy):
        failures.append("Destroying the Scarecrow decoy must remove its hate entry and restore a valid prior target.")

    var charmed_attacker := ZombieScript.new()
    charmed_attacker.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    charmed_attacker.is_charmed = true
    root.add_child(charmed_attacker)
    var enemy_victim := ZombieScript.new()
    enemy_victim.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    root.add_child(enemy_victim)
    charmed_attacker.target = enemy_victim
    var victim_health_before := enemy_victim.health
    charmed_attacker._damage_target(4.0)
    if not is_equal_approx(enemy_victim.health, victim_health_before - 4.0):
        failures.append("A charmed enemy must still deal its configured damage to another enemy.")
    if not is_equal_approx(float(enemy_victim._hatred_set.get(charmed_attacker, 0.0)), 5.0):
        failures.append("Enemy-on-enemy hits must attribute hate to the attacking enemy, not discard attacker identity.")
    if not is_equal_approx(enemy_victim._injured_timer, 0.9):
        failures.append("Enemy-on-enemy hits must enter the victim's source injured state.")
    charmed_attacker.queue_free()
    enemy_victim.queue_free()

    var charmed_probe = ZombieScript.new()
    charmed_probe.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    charmed_probe.is_charmed = true
    root.add_child(charmed_probe)
    var charmed_target_a = ZombieScript.new()
    charmed_target_a.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    charmed_target_a.add_to_group("zombies")
    root.add_child(charmed_target_a)
    var charmed_target_b = ZombieScript.new()
    charmed_target_b.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    charmed_target_b.add_to_group("zombies")
    root.add_child(charmed_target_b)
    charmed_probe.target = charmed_target_a
    charmed_target_a.free()
    charmed_probe._refresh_target_if_needed(0.0)
    if charmed_probe.target != charmed_target_b:
        failures.append("Charmed enemies should reacquire another uncharmed zombie when their current enemy target disappears.")
    charmed_probe.free()
    charmed_target_b.free()
    taunt_hate_probe.queue_free()
    taunt_original_target.queue_free()

    if str(EnemyCatalog.get_enemy_config("Zombie").get("attack_priority", "")) != "Hostage":
        failures.append("Zombie attack priority should import the source Hostage target priority.")
    if EnemyCatalog.enemy_configs.size() < 20:
        failures.append("Expected at least 20 enemy archetype configs; got %d." % EnemyCatalog.enemy_configs.size())
    if not EnemyCatalog.enemy_configs.has("Nurse"):
        failures.append("Nurse archetype missing from EnemyCfg.xml.")
    if not EnemyCatalog.enemy_configs.has("Boomer_E"):
        failures.append("Boomer_E archetype missing from EnemyCfg.xml.")
    var speed_variant_probe = load("res://scripts/zombie.gd").new()
    speed_variant_probe.enemy_type = "Zombie"
    speed_variant_probe.move_speed = 2.8
    speed_variant_probe.set("_boss_config_extra", {"speedUpRatio": 1.7})
    speed_variant_probe.call("_apply_random_run_speed_variant", 3)
    if not is_equal_approx(speed_variant_probe.move_speed, 4.76):
        failures.append("ZombieController speed-up run variant must apply its source 1.7x multiplier on two of five animation rolls.")
    speed_variant_probe.move_speed = 2.8
    speed_variant_probe.call("_apply_random_run_speed_variant", 2)
    if not is_equal_approx(speed_variant_probe.move_speed, 2.8):
        failures.append("ZombieController normal run animation must preserve its base movement speed.")
    speed_variant_probe.free()
    var boss_config: Dictionary = EnemyCatalog.get_enemy_config("FatCook")
    var boss = load("res://scripts/zombie.gd").new()
    boss.setup("FatCook", boss_config, 55.0, 9.0, 10.0, true)
    if not is_equal_approx(boss.max_health, 55.0 * float(boss_config.get("hp_ratio", 1.0))):
        failures.append("Boss HP must use the source hpRatio without an extra generic boss multiplier.")
    if not is_equal_approx(boss.attack_damage, 9.0 * float(boss_config.get("damage_ratio", 1.0))):
        failures.append("Boss damage must use the source damRatio without an extra generic boss multiplier.")
    if not is_equal_approx(boss.move_speed, float(boss_config.get("move_speed", 0.0))):
        failures.append("Boss movement speed must retain its source walkSpeed.")
    if boss.reward_value != int(10.0 * float(boss_config.get("reward_ratio", 1.0))):
        failures.append("Boss cash reward must use the source rewardRatio.")
    boss.free()
    var boomer = load("res://scripts/zombie.gd").new()
    boomer.setup("Boomer", EnemyCatalog.get_enemy_config("Boomer"), 55.0, 9.0, 17.0, false)
    root.add_child(boomer)
    if not (is_equal_approx(boomer.move_speed, 4.0) or is_equal_approx(boomer.move_speed, 5.2)):
        failures.append("Boomer movement must use its configured walkSpeed and optional 1.3x run variant.")
    var charmed_boomer = load("res://scripts/zombie.gd").new()
    charmed_boomer.setup("Boomer", EnemyCatalog.get_enemy_config("Boomer"), 55.0, 9.0, 17.0, false)
    charmed_boomer.is_charmed = true
    root.add_child(charmed_boomer)
    charmed_boomer.global_position = Vector3.ZERO
    var nearby_enemy = load("res://scripts/zombie.gd").new()
    nearby_enemy.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 12.0, false)
    nearby_enemy.add_to_group("zombies")
    root.add_child(nearby_enemy)
    nearby_enemy.global_position = Vector3(1.0, 0.0, 0.0)
    var distant_enemy = load("res://scripts/zombie.gd").new()
    distant_enemy.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 12.0, false)
    distant_enemy.add_to_group("zombies")
    root.add_child(distant_enemy)
    distant_enemy.global_position = Vector3(10.0, 0.0, 0.0)
    var nearby_health_before: float = nearby_enemy.health
    var distant_health_before: float = distant_enemy.health
    charmed_boomer._explode()
    if nearby_enemy.health >= nearby_health_before:
        failures.append("A charmed Boomer explosion must damage nearby enemy zombies.")
    if not is_equal_approx(distant_enemy.health, distant_health_before):
        failures.append("A charmed Boomer explosion must not damage enemies outside its configured radius.")
    var nearby_melee_charmed_target = load("res://scripts/zombie.gd").new()
    nearby_melee_charmed_target.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 12.0, false)
    nearby_melee_charmed_target.is_charmed = true
    nearby_melee_charmed_target.add_to_group("zombies")
    root.add_child(nearby_melee_charmed_target)
    nearby_melee_charmed_target.global_position = Vector3(1.5, 0.0, 0.0)
    var nearby_charmed_health_before: float = nearby_melee_charmed_target.health
    var charmed_boomer_attacker = load("res://scripts/zombie.gd").new()
    charmed_boomer_attacker.setup("Boomer", EnemyCatalog.get_enemy_config("Boomer"), 55.0, 9.0, 17.0, false)
    charmed_boomer_attacker.is_charmed = true
    root.add_child(charmed_boomer_attacker)
    charmed_boomer_attacker.global_position = Vector3.ZERO
    charmed_boomer_attacker._explode()
    if not is_equal_approx(nearby_melee_charmed_target.health, nearby_charmed_health_before):
        failures.append("A charmed Boomer must not damage enchanted zombies because the source targets Enemy_Set only.")
    nearby_melee_charmed_target.queue_free()
    nearby_enemy.queue_free()
    distant_enemy.queue_free()

    var boomer_death_events: Array = []
    boomer.died.connect(func(reward: int, counts_as_player_kill: bool): boomer_death_events.append([reward, counts_as_player_kill]))
    boomer._explode()
    if boomer_death_events.size() != 1 or int(boomer_death_events[0][0]) != 0 or bool(boomer_death_events[0][1]):
        failures.append("Boomer self-destruction must not grant a player-kill reward.")
    var charmed_target = load("res://scripts/zombie.gd").new()
    charmed_target.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 12.0, false)
    root.add_child(charmed_target)
    var charmed_death_events: Array = []
    charmed_target.died.connect(func(reward: int, counts_as_player_kill: bool): charmed_death_events.append([reward, counts_as_player_kill]))
    charmed_target.take_damage(100.0, false)
    if charmed_death_events.size() != 1 or int(charmed_death_events[0][0]) != int(12.0 * float(EnemyCatalog.get_enemy_config("Zombie").get("reward_ratio", 1.0))) or bool(charmed_death_events[0][1]):
        failures.append("A zombie killed by another zombie must not award player cash or kill credit.")
    for phase_boss_type in ["FatCook", "Halloween"]:
        var phase_boss = load("res://scripts/zombie.gd").new()
        phase_boss.setup(phase_boss_type, EnemyCatalog.get_enemy_config(phase_boss_type), 55.0, 9.0, 10.0, true)
        root.add_child(phase_boss)
        var phase_summons: Array = []
        phase_boss.summon_minions_requested.connect(func(minion_type: String, count: int, origin: Vector3): phase_summons.append([minion_type, count, origin]))
        phase_boss.take_damage(phase_boss.max_health * 0.6)
        if not phase_summons.is_empty():
            failures.append("%s must not summon minions directly from the half-HP phase transition." % phase_boss_type)
        phase_boss.queue_free()

    if not EnemyCatalog.normal_waves.has(1):
        failures.append("Normal mission wave 1 missing.")
    else:
        var wave_one: Array = EnemyCatalog.get_wave(1)
        if wave_one.is_empty():
            failures.append("Normal mission wave 1 has no spawn groups.")
        elif wave_one[0].get("type", "") != "Zombie_Commis":
            failures.append("Wave 1 first enemy differs from source config.")
    if EnemyCatalog.get_wave(27).is_empty():
        failures.append("Endless wave fallback is empty.")
    if EnemyCatalog.daily_waves.size() != 26:
        failures.append("Expected 26 source daily challenge waves; got %d." % EnemyCatalog.daily_waves.size())
    var daily_wave_one: Array = EnemyCatalog.get_daily_wave(1)
    if daily_wave_one.size() != 5 or daily_wave_one[0].get("type", "") != "Zombie_Commis":
        failures.append("Daily challenge wave 1 composition differs from source config.")
    if EnemyCatalog.crazy_daily_waves.size() != 26:
        failures.append("Expected 26 source Crazy Daily challenge waves; got %d." % EnemyCatalog.crazy_daily_waves.size())
    if not is_equal_approx(EnemyCatalog.normal_wave_interval, 6.0) or not is_equal_approx(EnemyCatalog.normal_line_interval, 1.0):
        failures.append("Normal mission IntervalCfg differs from the source.")
    var cleaner_wave_one: Array = EnemyCatalog.get_cleaner_wave(1)
    if cleaner_wave_one.size() != EnemyCatalog.get_wave(1).size() or int(cleaner_wave_one[1].get("count", 0)) != 1:
        failures.append("Cleaner mode must apply the source per-entry ceil(0.3x) spawn scaling at level 1.")
    if not is_equal_approx(EnemyCatalog.daily_wave_interval, 6.0) or not is_equal_approx(EnemyCatalog.daily_line_interval, 1.0):
        failures.append("Normal Daily spawn intervals differ from the source IntervalCfg.")
    if not is_equal_approx(EnemyCatalog.crazy_daily_wave_interval, 1.0) or not is_equal_approx(EnemyCatalog.crazy_daily_line_interval, 3.0):
        failures.append("Crazy Daily spawn intervals differ from the source IntervalCfg.")
    var crazy_daily_wave_one: Array = EnemyCatalog.get_daily_wave(1, true)
    if crazy_daily_wave_one.size() != 5 or crazy_daily_wave_one[0].get("type", "") != "Zombie_Commis_E":
        failures.append("Crazy Daily wave 1 composition differs from its separate source config.")
    var crazy_daily_total := 0
    for spawn_group in crazy_daily_wave_one:
        crazy_daily_total += int(spawn_group.get("count", 0))
    if crazy_daily_total != 18:
        failures.append("Crazy Daily wave 1 expected 18 source enemies, got %d." % crazy_daily_total)
    if EnemyCatalog.campaign_boss_waves.size() != 27:
        failures.append("Expected 26 numbered source campaign boss waves plus the shared 9999 fallback; got %d." % EnemyCatalog.campaign_boss_waves.size())
    var campaign_boss_one: Array = EnemyCatalog.get_campaign_boss_wave(1)
    if campaign_boss_one.size() != 6 or campaign_boss_one[0].get("type", "") != "Zombie_Commis":
        failures.append("Campaign boss wave 1 composition differs from source config.")
    if not is_equal_approx(EnemyCatalog.boss_wave_interval, 3.0) or not is_equal_approx(EnemyCatalog.boss_line_interval, 8.0):
        failures.append("Boss mission wave and line intervals differ from the source IntervalCfg.")
    var selected_boss_wave: Array = EnemyCatalog.get_campaign_wave(3, true)
    if selected_boss_wave.is_empty() or selected_boss_wave[0].get("type", "") != "Zombie":
        failures.append("Boss missions should select their source campaign boss-wave composition.")
    var selected_normal_wave: Array = EnemyCatalog.get_campaign_wave(3, false)
    if selected_normal_wave.is_empty() or selected_normal_wave[0].get("type", "") != EnemyCatalog.get_wave(3)[0].get("type", ""):
        failures.append("Non-boss campaign missions should keep the normal wave composition.")
    var endless_spawn_30: Dictionary = EnemyCatalog.get_endless_spawn_parameters(30)
    var endless_spawn_35: Dictionary = EnemyCatalog.get_endless_spawn_parameters(35)
    if endless_spawn_30.get("max_enemies", 0) != 12 or not is_equal_approx(float(endless_spawn_30.get("spawn_rate", 0.0)), 0.75):
        failures.append("Endless day-30 spawn cap/rate differs from source.")
    if endless_spawn_35.get("max_enemies", 0) != 16 or not is_equal_approx(float(endless_spawn_35.get("spawn_rate", 0.0)), 0.675):
        failures.append("Endless day-35 spawn scaling differs from source.")
    if EnemyCatalog.endless_wave_sets.size() != 15:
        failures.append("Expected 15 source Endless enemy wave tiers; got %d." % EnemyCatalog.endless_wave_sets.size())
    var endless_day_30: Array = EnemyCatalog.get_endless_wave(30)
    if endless_day_30.size() != 3 or endless_day_30[0].get("type", "") != "Zombie_E" or int(endless_day_30[0].get("count", 0)) != 5:
        failures.append("Endless day 30 enemy wave differs from source config.")
    var endless_day_31: Array = EnemyCatalog.get_endless_wave(31)
    if endless_day_31.is_empty() or endless_day_31[0].get("type", "") != "Zombie" or int(endless_day_31[0].get("count", 0)) != 6:
        failures.append("Endless wave selection must use the next configured level tier.")
    if not is_equal_approx(EnemyCatalog.endless_wave_interval, 6.0) or not is_equal_approx(EnemyCatalog.endless_line_interval, 1.0):
        failures.append("Endless wave/line intervals differ from source config.")
    var shark_config: Dictionary = EnemyCatalog.get_enemy_config("Shark")
    var shark_extra: Dictionary = shark_config.get("extra", {})
    var shark_elite_config: Dictionary = EnemyCatalog.get_enemy_config("Shark_E")
    var shark_elite_extra: Dictionary = shark_elite_config.get("extra", {})
    if not is_equal_approx(float(shark_extra.get("missileRange", 0.0)), 20.0) or not is_equal_approx(float(shark_extra.get("diveCDTime", 0.0)), 25.0) or not is_equal_approx(float(shark_extra.get("diveTime", 0.0)), 3.0):
        failures.append("Shark missile/dive tuning differs from source EnemyCfg.")
    if not is_equal_approx(float(shark_elite_extra.get("missileCDTime", 0.0)), 8.0) or not is_equal_approx(float(shark_elite_extra.get("diveDmgRatio", 0.0)), 2.0):
        failures.append("Shark_E missile/dive tuning differs from source EnemyCfg.")
    var haoke_config: Dictionary = EnemyCatalog.get_enemy_config("Haoke_A")
    var haoke_extra: Dictionary = haoke_config.get("extra", {})
    if not is_equal_approx(float(haoke_extra.get("summonRange", 0.0)), 12.0) or not is_equal_approx(float(haoke_extra.get("summonCDTime", 0.0)), 10.0):
        failures.append("Haoke_A summon range/cooldown differs from source EnemyCfg.")
    if not is_equal_approx(float(haoke_extra.get("rushSpeedRatio", 0.0)), 5.0) or not is_equal_approx(float(haoke_extra.get("rushRange", 0.0)), 15.0) or not is_equal_approx(float(haoke_extra.get("tankRange", 0.0)), 10.0):
        failures.append("Haoke_A rush/tank tuning differs from source EnemyCfg.")
    var haoke_b_config: Dictionary = EnemyCatalog.get_enemy_config("Haoke_B")
    var haoke_b_extra: Dictionary = haoke_b_config.get("extra", {})
    if not is_equal_approx(float(haoke_b_extra.get("summonRange", 0.0)), 10.0) or not is_equal_approx(float(haoke_b_extra.get("summonCDTime", 0.0)), 6.0) or not is_equal_approx(float(haoke_b_extra.get("tankRange", 0.0)), 20.0):
        failures.append("Haoke_B summon/tank tuning differs from source EnemyCfg.")
    if EnemyCatalog.endless_boss_waves.size() != 25:
        failures.append("Expected 25 source Endless boss milestones; got %d." % EnemyCatalog.endless_boss_waves.size())
    var first_boss_wave: Array = EnemyCatalog.get_endless_boss_wave(45)
    if first_boss_wave.size() != 1 or first_boss_wave[0].get("type", "") != "FatCook":
        failures.append("Endless day 45 should spawn the source FatCook boss.")
    var second_boss_wave: Array = EnemyCatalog.get_endless_boss_wave(60)
    if second_boss_wave.size() != 2 or second_boss_wave[0].get("type", "") != "Haoke_A" or second_boss_wave[1].get("type", "") != "Wrestler":
        failures.append("Endless day 60 boss composition differs from source config.")
    if not is_equal_approx(float(EnemyCatalog.mission_finish_reward_ratios.get("side", 0.0)), 3.5):
        failures.append("MissionFinishReward side ratio was not imported.")
    if not is_equal_approx(float(EnemyCatalog.mission_finish_reward_ratios.get("daily_a", 0.0)), 2.0) or not is_equal_approx(float(EnemyCatalog.mission_finish_reward_ratios.get("daily_b", 0.0)), 10.0):
        failures.append("MissionFinishReward daily ratios were not imported.")
    var side_total := EnemyCatalog.get_side_standard_reward_total(1)
    if EnemyCatalog.get_side_finish_reward(1) != int(3.5 * side_total / 1.5):
        failures.append("Side mission completion cash does not match source base formula.")
    if EnemyCatalog.get_side_finish_reward(36) != int(EnemyCatalog.get_side_standard_reward_total(36)) * 2:
        failures.append("Side mission completion cash day-36 multiplier differs from source.")
    if EnemyCatalog.get_side_finish_reward(56) != int(EnemyCatalog.get_side_standard_reward_total(56)) * 3:
        failures.append("Side mission completion cash day-56 multiplier differs from source.")
    if EnemyCatalog.get_side_finish_reward(86) != int(EnemyCatalog.get_side_standard_reward_total(86)) * 4:
        failures.append("Side mission completion cash day-86 multiplier differs from source.")
    if EnemyCatalog.get_daily_finish_reward(1, false) != int(10.0 * side_total):
        failures.append("Ordinary daily completion cash does not match the source results-panel ratioDailyB selector.")
    if EnemyCatalog.get_daily_finish_reward(1, true) != int(2.0 * side_total):
        failures.append("Crazy daily completion cash does not match the source results-panel ratioDailyA selector.")

    var freeze_probe = ZombieScript.new()
    freeze_probe.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    root.add_child(freeze_probe)
    var freeze_probe_speed: float = freeze_probe.move_speed
    freeze_probe.apply_freeze(1.0)
    freeze_probe.target = null
    freeze_probe._target_refresh_timer = 3.0
    freeze_probe._physics_process(0.4)
    if not is_equal_approx(freeze_probe._freeze_timer, 0.6) or not is_zero_approx(freeze_probe.move_speed):
        failures.append("Frozen state must continue ticking and suppress movement when the enemy has no target.")
    freeze_probe._physics_process(0.7)
    if not is_zero_approx(freeze_probe._freeze_timer) or not is_equal_approx(freeze_probe.move_speed, freeze_probe_speed):
        failures.append("Frozen state must exit on its timer and restore the pre-freeze movement speed.")
    if is_instance_valid(freeze_probe._freeze_shell) and freeze_probe._freeze_shell.visible:
        failures.append("The ice shell must be hidden after the frozen state exits.")

    var icegun_probe = ZombieScript.new()
    icegun_probe.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    root.add_child(icegun_probe)
    var icegun_attacker := TargetDummy.new()
    root.add_child(icegun_attacker)
    var icegun_health_before: float = icegun_probe.health
    icegun_probe.take_weapon_damage(5.0, "icegun", 2.5, true, icegun_attacker)
    if not is_equal_approx(icegun_probe.health, icegun_health_before - 5.0) or not is_equal_approx(icegun_probe._freeze_timer, 2.5):
        failures.append("A non-lethal Ice Gun hit must apply damage and enter the configured frozen state.")
    if not is_instance_valid(icegun_probe._status_audio_player) or icegun_probe._status_audio_player.stream == null or not str(icegun_probe._status_audio_player.stream.resource_path).ends_with("Weap_freeze_hit01.wav"):
        failures.append("Entering the frozen state must play the imported Unity freeze-hit sound.")
    var freeze_time_before_repeat: float = icegun_probe._freeze_timer
    icegun_probe.take_weapon_damage(1.0, "icegun", 3.0, true, icegun_attacker)
    if not is_equal_approx(icegun_probe._freeze_timer, freeze_time_before_repeat) or not icegun_probe._freeze_shell.visible or not is_zero_approx(icegun_probe._injured_timer):
        failures.append("A follow-up Ice Gun hit must not restart the active frozen state; Unity SetState ignores an already-active state type.")
    var health_before_invalid_damage: float = icegun_probe.health
    icegun_probe.take_damage(-10.0)
    if not is_equal_approx(icegun_probe.health, health_before_invalid_damage):
        failures.append("Non-positive damage must not heal or otherwise change enemy health.")

    var frozen_hit_probe = ZombieScript.new()
    frozen_hit_probe.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    root.add_child(frozen_hit_probe)
    frozen_hit_probe.apply_freeze(3.0)
    frozen_hit_probe.take_damage(2.0, true, icegun_attacker)
    if not is_zero_approx(frozen_hit_probe._freeze_timer) or frozen_hit_probe._freeze_shell.visible or not is_equal_approx(frozen_hit_probe._injured_timer, 0.9) or not frozen_hit_probe._freeze_break_particles.emitting:
        failures.append("A normal hit must interrupt the frozen state, break the ice shell, and enter the injured state.")

    var injured_probe = ZombieScript.new()
    injured_probe.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    root.add_child(injured_probe)
    var injury_attacker := TargetDummy.new()
    root.add_child(injury_attacker)
    injured_probe.take_weapon_damage(3.0, "rifle", 0.0, true, injury_attacker)
    if not is_equal_approx(injured_probe._injured_timer, 0.9):
        failures.append("A non-lethal firearm hit must enter the 90%-of-one-second Unity Damage01 reaction.")
    injured_probe.target = null
    injured_probe._target_refresh_timer = 3.0
    injured_probe._physics_process(0.4)
    injured_probe.take_weapon_damage(1.0, "rifle", 0.0, true, injury_attacker)
    if not is_equal_approx(injured_probe._injured_timer, 0.5):
        failures.append("A follow-up hit during INJURED_STATE must not restart Unity's active Damage01 animation.")
    if not is_equal_approx(injured_probe._injured_timer, 0.5):
        failures.append("The injured state must continue its source-timed recovery without a target.")
    injured_probe._physics_process(0.5)
    if not is_zero_approx(injured_probe._injured_timer):
        failures.append("The injured state must release movement after its 0.9-second source animation window.")

    var death_lifecycle_probe = ZombieScript.new()
    death_lifecycle_probe.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    death_lifecycle_probe.add_to_group("zombies")
    root.add_child(death_lifecycle_probe)
    var death_lifecycle_events: Array = []
    death_lifecycle_probe.died.connect(func(_reward: int, _player_kill: bool): death_lifecycle_events.append(true))
    death_lifecycle_probe.take_damage(death_lifecycle_probe.max_health)
    if not death_lifecycle_probe.is_dead or not is_equal_approx(death_lifecycle_probe._death_cleanup_timer, 3.0):
        failures.append("A defeated enemy must enter the source death lifecycle instead of being freed immediately.")
    if death_lifecycle_probe.collision_layer != 0 or death_lifecycle_probe.is_in_group("zombies"):
        failures.append("A defeated enemy must leave target groups and stop colliding while its death presentation remains.")
    if death_lifecycle_events.size() != 1:
        failures.append("Enemy death must emit its reward/kill event exactly once.")
    death_lifecycle_probe._physics_process(2.99)
    if death_lifecycle_probe.is_queued_for_deletion():
        failures.append("The enemy corpse must remain for the source three-second cleanup interval.")
    death_lifecycle_probe._physics_process(0.02)
    if not death_lifecycle_probe.is_queued_for_deletion():
        failures.append("The enemy corpse must be removed after the three-second cleanup interval.")

    var frozen_death_probe = ZombieScript.new()
    frozen_death_probe.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    root.add_child(frozen_death_probe)
    frozen_death_probe.apply_freeze(3.0)
    frozen_death_probe.take_damage(frozen_death_probe.max_health)
    if frozen_death_probe._freeze_timer > 0.0 or frozen_death_probe._freeze_shell.visible or not frozen_death_probe._freeze_break_particles.emitting:
        failures.append("Death during the frozen state must run the source frozen-state exit and break the ice shell.")

    var lethal_icegun_probe = ZombieScript.new()
    lethal_icegun_probe.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
    root.add_child(lethal_icegun_probe)
    lethal_icegun_probe.take_weapon_damage(lethal_icegun_probe.max_health + 1.0, "icegun", 2.5)
    if not lethal_icegun_probe.is_dead or lethal_icegun_probe._freeze_timer > 0.0:
        failures.append("A lethal Ice Gun hit must kill without entering the frozen state.")
    if not is_instance_valid(lethal_icegun_probe._status_audio_player) or lethal_icegun_probe._status_audio_player.stream == null or not str(lethal_icegun_probe._status_audio_player.stream.resource_path).ends_with("Weap_freeze_burst01.wav"):
        failures.append("A lethal Ice Gun hit must play the imported Unity freeze-burst sound.")
    if not lethal_icegun_probe._freeze_break_particles.emitting:
        failures.append("A lethal Ice Gun hit must trigger the Unity ice-body-break presentation.")

    freeze_probe.queue_free()
    frozen_hit_probe.queue_free()
    icegun_attacker.queue_free()
    frozen_death_probe.queue_free()
    injured_probe.queue_free()
    injury_attacker.queue_free()
    death_lifecycle_probe.queue_free()
    icegun_probe.queue_free()
    lethal_icegun_probe.queue_free()

    if failures.is_empty():
        print("EnemyCatalog checks passed: %d enemy configs, %d normal waves, %d endless patterns, %d boss milestones, %d campaign boss waves and %d daily waves and %d crazy daily waves." % [
            EnemyCatalog.enemy_configs.size(),
            EnemyCatalog.normal_waves.size(),
            EnemyCatalog.endless_waves.size(),
            EnemyCatalog.endless_boss_waves.size(),
            EnemyCatalog.campaign_boss_waves.size(),
            EnemyCatalog.daily_waves.size(),
            EnemyCatalog.crazy_daily_waves.size()
        ])
        quit(0)
    else:
        for failure in failures:
            push_error(failure)
        quit(1)
