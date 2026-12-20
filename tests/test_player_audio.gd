extends SceneTree

const PlayerScript = preload("res://scripts/player.gd")

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var player = PlayerScript.new()
    root.add_child(player)

    if player._weapon_audio_players.size() != 4:
        push_error("Player must create a four-channel 3D weapon audio pool.")
        quit(1)
        return

    var fire_sounds := {
        "Rifle": "ShotRifle01_a.wav",
        "ShotGun": "ShotShotGun01_a.wav",
        "Pistol": "ShotPistol01_a.wav",
        "Gatlin": "ShotGatlin02.wav",
        "RPG": "ShotRPG01_a.wav",
        "IonCannon": "ShotIonGun01_a.wav",
        "IceGun": "ShotCryoGun01_a.wav",
        "Laser": "ShotLaserGun01.wav",
        "Grenade": "ShotGrenade01_a.wav",
    }
    for weapon_kind in fire_sounds:
        player.weapon_type = weapon_kind
        var sound_file: String = player.call("_get_weapon_fire_sound")
        if sound_file != fire_sounds[weapon_kind]:
            push_error("Weapon fire sound mapping is incorrect for %s." % weapon_kind)
            quit(1)
            return
        if not ResourceLoader.exists("res://assets/unity_import/Assets/AudioClip/%s" % sound_file):
            push_error("Imported weapon sound is missing: %s." % sound_file)
            quit(1)
            return

    var reload_sounds := {
        "Rifle": "ReloadRifle01.wav",
        "ShotGun": "ReloadShotGun01.wav",
        "RPG": "ReloadRPG01.wav",
        "Laser": "ReloadLaserGun01.wav",
        "Grenade": "ReloadGrenade01.wav",
    }
    for weapon_kind in reload_sounds:
        player.weapon_type = weapon_kind
        var sound_file: String = player.call("_get_weapon_reload_sound")
        if sound_file != reload_sounds[weapon_kind]:
            push_error("Weapon reload sound mapping is incorrect for %s." % weapon_kind)
            quit(1)
            return
        if not ResourceLoader.exists("res://assets/unity_import/Assets/AudioClip/%s" % sound_file):
            push_error("Imported reload sound is missing: %s." % sound_file)
            quit(1)
            return

    var health_before_lock: float = float(player.health)
    player.rpg_shoot_lock_remaining = 0.5
    player.take_damage(10.0)
    if not is_equal_approx(player.health, health_before_lock):
        push_error("Unity IDLE_SHOOT_LOCK must reject incoming player damage while the RPG firing lock is active.")
        quit(1)
        return
    player.rpg_shoot_lock_remaining = 0.0
    player.call("_play_weapon_sound", "ShotShotGun01_a.wav")
    if not player._weapon_audio_players.any(func(channel): return channel.playing):
        push_error("Weapon audio test must have an active channel before death cleanup.")
        quit(1)
        return
    player.health = 1.0
    player.take_damage(5.0)
    if not player.is_dead:
        push_error("Lethal player damage must enter the dead state before stop-fire cleanup.")
        quit(1)
        return
    for channel in player._weapon_audio_players:
        if channel.playing:
            push_error("StopFire/death cleanup must stop every pooled weapon audio channel.")
            quit(1)
            return
    player.call("_play_weapon_sound", "ShotRifle01_a.wav")
    if player._weapon_audio_players[0].stream == null:
        push_error("Player audio pool must load and assign the imported weapon sound.")
        quit(1)
        return

    var wood_surface := Node3D.new()
    wood_surface.add_to_group("wood")
    var metal_surface := Node3D.new()
    metal_surface.add_to_group("metal")
    var dirt_surface := Node3D.new()
    var impact_sounds := [
        player.call("_get_weapon_impact_sound", player),
        player.call("_get_weapon_impact_sound", wood_surface),
        player.call("_get_weapon_impact_sound", metal_surface),
        player.call("_get_weapon_impact_sound", dirt_surface),
    ]
    if not str(impact_sounds[0]).begins_with("BulletHitBody01_") or impact_sounds[1] != "BulletHitWood01_a.wav" or impact_sounds[2] != "BulletHitMetal01_a.wav" or not str(impact_sounds[3]).begins_with("BulletHitDirt01_"):
        push_error("Bullet impact sound mapping must distinguish body, wood, metal, and dirt surfaces.")
        quit(1)
        return
    for impact_sound in impact_sounds:
        if not ResourceLoader.exists("res://assets/unity_import/Assets/AudioClip/%s" % impact_sound):
            push_error("Imported bullet impact sound is missing: %s." % impact_sound)
            quit(1)
            return
    wood_surface.free()
    metal_surface.free()
    dirt_surface.free()

    print("Player audio checks passed: imported weapon/reload sounds and death stop-fire cleanup.")
    player.queue_free()
    quit(0)
