extends SceneTree

const WeaponCatalog = preload("res://scripts/weapon_catalog.gd")

func _initialize() -> void:
    call_deferred("_run_checks")

func _run_checks() -> void:
    WeaponCatalog.load_all()
    var failures: Array[String] = []
    var mp5 := WeaponCatalog.get_weapon("MP5")
    var m16 := WeaponCatalog.get_weapon("M16")
    var shotgun := WeaponCatalog.get_weapon("Winchester1200")
    var laser := WeaponCatalog.get_weapon("Laser")
    var rpg := WeaponCatalog.get_weapon("RPG")
    var m32 := WeaponCatalog.get_weapon("M32")
    var ion := WeaponCatalog.get_weapon("IonCannon")
    var pgm := WeaponCatalog.get_weapon("PGM")
    var ice := WeaponCatalog.get_weapon("IceGun")
    if mp5.is_empty():
        failures.append("MP5 weapon config missing.")
    else:
        if int(mp5.get("magazine_size", 0)) != 150:
            failures.append("MP5 magazine capacity does not match source config.")
        if int(mp5.get("price", -1)) != 0 or int(mp5.get("bullet_shop_price", 0)) != 250:
            failures.append("MP5 weapon and ammo shop prices do not match source config.")
        if mp5.get("display_name", "") != "MP5":
            failures.append("MP5 display name was not imported.")
        if not is_equal_approx(float(mp5.get("combo_base", 0.0)), 0.6):
            failures.append("MP5 combo gain does not match source WeaponCfg.")
        if int(mp5.get("initial_bullets", 0)) != 200:
            failures.append("MP5 starting ammunition does not match source config.")
        if int(mp5.get("bullet_battle_price", 0)) != 450:
            failures.append("MP5 battle ammo price did not read the source bulletBalletPrice attribute.")
        if int(mp5.get("bullet_battle_currency_type", 0)) != 1 or not is_equal_approx(float(mp5.get("battle_bullet_count_ratio", 0.0)), 1.0):
            failures.append("MP5 battle ammo currency or quantity ratio does not match source config.")
        var expected_damage_price := int(WeaponCatalog.get_standard_weapon_price(2) * float(mp5.get("upgrade_price_ratio", 1.0)) * float(mp5.get("damage_price_ratio", 1.0)))
        if WeaponCatalog.get_weapon_upgrade_price(mp5, "damage", 1) != expected_damage_price:
            failures.append("MP5 damage upgrade price does not match source cash price curve.")
        var expected_range_price := int(WeaponCatalog.get_standard_weapon_price(2) * float(shotgun.get("upgrade_price_ratio", 1.0)) * float(shotgun.get("range_price_ratio", 1.0)))
        if WeaponCatalog.get_weapon_upgrade_price(shotgun, "range", 1) != expected_range_price:
            failures.append("Shotgun range upgrade price does not match source range price ratio.")
        var expected_stretch_price := int(WeaponCatalog.get_standard_weapon_price(2) * float(mp5.get("upgrade_price_ratio", 1.0)) * float(mp5.get("stretch_price_ratio", 1.0)))
        if WeaponCatalog.get_weapon_upgrade_price(mp5, "stretch", 1) != expected_stretch_price:
            failures.append("MP5 accuracy upgrade price does not match source stretch price ratio.")
        if not is_equal_approx(float(mp5.get("stretch_max", 0.0)), 20.0) or not is_equal_approx(float(mp5.get("stretch_max_max", 0.0)), 10.0):
            failures.append("MP5 stretch maximum base/max values were not imported.")
        if not is_equal_approx(float(mp5.get("recoil", 0.0)), 10.0):
            failures.append("MP5 recoil was not imported from source WeaponCfg.")
        if not is_equal_approx(float(mp5.get("move_speed_drag", 0.0)), 0.5) or not is_equal_approx(float(WeaponCatalog.get_weapon("Gatlin").get("move_speed_drag", 0.0)), 2.0):
            failures.append("MP5/Gatlin weapon movement drag does not match source WeaponCfg.")
        if not is_equal_approx(float(mp5.get("after_fire_time", 0.0)), 1.0) or bool(mp5.get("auto_lock", true)) or bool(mp5.get("infinite_ammo", true)):
            failures.append("Weapon after-fire, auto-lock, or infinite-ammo flags were not imported from source WeaponCfg.")
        if not is_equal_approx(float(mp5.get("fire_interval", 0.0)), 0.13):
            failures.append("MP5 fire interval does not match source config.")
    if not is_equal_approx(float(shotgun.get("buy_currency_type", 0.0)), 1.0):
        failures.append("Winchester1200 cash currency type was not imported.")
    if laser.is_empty() or not is_equal_approx(float(laser.get("buy_currency_type", 0.0)), 3.0):
        failures.append("Laser premium currency type was not imported.")
    if shotgun.is_empty() or int(shotgun.get("magazine_size", 0)) != 12 or not is_equal_approx(float(shotgun.get("range", 0.0)), 8.0):
        failures.append("Winchester1200 shotgun range and clip do not match source config.")
    if m16.is_empty() or not is_equal_approx(float(m16.get("damage_ratio", 0.0)), 5.2):
        failures.append("M16 damage ratio does not match source config.")
    if not is_equal_approx(float(rpg.get("explode_range", 0.0)), 6.0) or not is_equal_approx(float(m32.get("explode_range", 0.0)), 5.0):
        failures.append("RPG/M32 blast radii do not match source weapon configuration.")
    if not is_equal_approx(float(rpg.get("combo_base", 0.0)), 2.0):
        failures.append("RPG combo gain does not match source WeaponCfg.")
    if not is_equal_approx(float(ion.get("explode_range", 0.0)), 4.0):
        failures.append("IonCannon blast radius does not match source weapon configuration.")
    if not is_equal_approx(float(pgm.get("explode_range", 0.0)), 4.0):
        failures.append("PGM blast radius does not match source weapon configuration.")
    if not is_equal_approx(float(ice.get("frozen_time", 0.0)), 2.5):
        failures.append("IceGun freeze duration does not match source weapon configuration.")

    if failures.is_empty():
        print("WeaponCatalog checks passed: %d weapon definitions; MP5 and M16 match source tuning." % WeaponCatalog.weapon_configs.size())
        quit(0)
    else:
        for failure in failures:
            push_error(failure)
        quit(1)
