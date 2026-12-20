extends SceneTree

const ZombieScript = preload("res://scripts/zombie.gd")
const EnemyCatalog = preload("res://scripts/enemy_catalog.gd")

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    EnemyCatalog.load_all()
    var cases := [
        ["Zombie", "attack"],
        ["Zombie_Hook_Demon", "attack"],
        ["Wrestler", "bellow"],
        ["Haoke_A", "damage"],
        ["FatCook", "attack"],
        ["Clown", "attack"],
        ["Nurse", "attack"],
        ["Crow", "attack"],
    ]
    var created: Array[Node] = []
    for entry in cases:
        var enemy_type: String = entry[0]
        var event_name: String = entry[1]
        var enemy = ZombieScript.new()
        enemy.setup(enemy_type, EnemyCatalog.get_enemy_config(enemy_type), 100.0, 10.0, 1.0, true)
        root.add_child(enemy)
        created.append(enemy)
        enemy.call("_play_enemy_voice", event_name)
        var voice_player := enemy.get_node_or_null("EnemyVoice") as AudioStreamPlayer3D
        if voice_player == null or voice_player.stream == null:
            push_error("Missing imported voice clip for %s event %s." % [enemy_type, event_name])
            quit(1)
            return

    var impact_enemy = ZombieScript.new()
    impact_enemy.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 100.0, 10.0, 1.0, false)
    root.add_child(impact_enemy)
    impact_enemy.take_weapon_damage(1.0, "rifle", 0.0, true, null)
    var hit_player := impact_enemy.get_node_or_null("EnemyHitAudio") as AudioStreamPlayer3D
    if hit_player == null or hit_player.stream == null or not str(hit_player.stream.resource_path).contains("BulletHitBody01_"):
        push_error("Unity rifle hits must play the imported body-impact sound from the enemy position.")
        quit(1)
        return
    if not is_equal_approx(hit_player.unit_size, 3.0) or not is_equal_approx(hit_player.max_distance, 15.0):
        push_error("BulletHitBody01 must preserve Unity's 3-to-15 metre audio falloff.")
        quit(1)
        return
    impact_enemy.take_weapon_damage(1.0, "baseball", 0.0, true, null)
    if hit_player.stream == null or not str(hit_player.stream.resource_path).contains("BluntHitBody01_"):
        push_error("Unity Baseball hits must play the imported blunt body-impact sound.")
        quit(1)
        return
    if not is_equal_approx(hit_player.unit_size, 8.0) or not is_equal_approx(hit_player.max_distance, 30.0):
        push_error("BluntHitBody01 must preserve Unity's 8-to-30 metre audio falloff.")
        quit(1)
        return
    impact_enemy.queue_free()
    for enemy in created:
        enemy.queue_free()
    print("Enemy audio checks passed: imported zombie and boss voice clips.")
    quit(0)
