extends SceneTree

const EnemyCatalog = preload("res://scripts/enemy_catalog.gd")

func _initialize() -> void:
    call_deferred("_run_checks")

func _run_checks() -> void:
    EnemyCatalog.load_all()
    var failures: Array[String] = []
    if EnemyCatalog.enemy_configs.size() < 20:
        failures.append("Expected at least 20 enemy archetype configs; got %d." % EnemyCatalog.enemy_configs.size())
    if not EnemyCatalog.enemy_configs.has("Nurse"):
        failures.append("Nurse archetype missing from EnemyCfg.xml.")
    if not EnemyCatalog.enemy_configs.has("Boomer_E"):
        failures.append("Boomer_E archetype missing from EnemyCfg.xml.")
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
    if EnemyCatalog.campaign_boss_waves.size() != 28:
        failures.append("Expected 28 source campaign boss wave compositions; got %d." % EnemyCatalog.campaign_boss_waves.size())
    var campaign_boss_one: Array = EnemyCatalog.get_campaign_boss_wave(1)
    if campaign_boss_one.size() != 6 or campaign_boss_one[0].get("type", "") != "Zombie_Commis":
        failures.append("Campaign boss wave 1 composition differs from source config.")
    var selected_boss_wave: Array = EnemyCatalog.get_campaign_wave(3, true)
    if selected_boss_wave.is_empty() or selected_boss_wave[0].get("type", "") != "Zombie":
        failures.append("Boss missions should select their source campaign boss-wave composition.")
    var selected_normal_wave: Array = EnemyCatalog.get_campaign_wave(3, false)
    if selected_normal_wave.is_empty() or selected_normal_wave[0].get("type", "") != EnemyCatalog.get_wave(3)[0].get("type", ""):
        failures.append("Non-boss campaign missions should keep the normal wave composition.")
    if EnemyCatalog.endless_boss_waves.size() != 25:
        failures.append("Expected 25 source Endless boss milestones; got %d." % EnemyCatalog.endless_boss_waves.size())
    var first_boss_wave: Array = EnemyCatalog.get_endless_boss_wave(45)
    if first_boss_wave.size() != 1 or first_boss_wave[0].get("type", "") != "FatCook":
        failures.append("Endless day 45 should spawn the source FatCook boss.")
    var second_boss_wave: Array = EnemyCatalog.get_endless_boss_wave(60)
    if second_boss_wave.size() != 2 or second_boss_wave[0].get("type", "") != "Haoke_A" or second_boss_wave[1].get("type", "") != "Wrestler":
        failures.append("Endless day 60 boss composition differs from source config.")

    if failures.is_empty():
        print("EnemyCatalog checks passed: %d enemy configs, %d normal waves, %d endless patterns, %d boss milestones, %d campaign boss waves and %d daily waves." % [
            EnemyCatalog.enemy_configs.size(),
            EnemyCatalog.normal_waves.size(),
            EnemyCatalog.endless_waves.size(),
            EnemyCatalog.endless_boss_waves.size(),
            EnemyCatalog.campaign_boss_waves.size(),
            EnemyCatalog.daily_waves.size()
        ])
        quit(0)
    else:
        for failure in failures:
            push_error(failure)
        quit(1)
