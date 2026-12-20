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

    for enemy in created:
        enemy.queue_free()
    print("Enemy audio checks passed: imported zombie and boss voice clips.")
    quit(0)
