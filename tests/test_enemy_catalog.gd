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

    if failures.is_empty():
        print("EnemyCatalog checks passed: %d enemy configs, %d normal waves, %d endless patterns." % [
            EnemyCatalog.enemy_configs.size(),
            EnemyCatalog.normal_waves.size(),
            EnemyCatalog.endless_waves.size()
        ])
        quit(0)
    else:
        for failure in failures:
            push_error(failure)
        quit(1)
