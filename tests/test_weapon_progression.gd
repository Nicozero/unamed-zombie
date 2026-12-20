extends SceneTree

const PlayerScript = preload("res://scripts/player.gd")
const WeaponCatalog = preload("res://scripts/weapon_catalog.gd")
const ZombieScript = preload("res://scripts/zombie.gd")
const EnemyCatalog = preload("res://scripts/enemy_catalog.gd")

func _initialize() -> void:
	call_deferred("_run_checks")

func _run_checks() -> void:
	WeaponCatalog.load_all()
	var failures: Array[String] = []
	var player = PlayerScript.new()
	root.add_child(player)
	var shotgun := WeaponCatalog.get_weapon("Winchester1200")
	player.setup_weapon(shotgun)
	if not is_equal_approx(player.reload_seconds, 1.0):
		failures.append("Reload base duration must match the one-second Unity weapon reload clips.")
	if not is_equal_approx(player.move_speed, player.avatar_base_move_speed - 0.5):
		failures.append("Shotgun movement drag was not subtracted from avatar forward speed.")
	var initial_range: float = player.weapon_range
	var upgrade_price: int = player.get_weapon_upgrade_price("range")
	if upgrade_price <= 0:
		failures.append("Shotgun range upgrade price should be positive.")
	if not player.apply_weapon_upgrade("range"):
		failures.append("Shotgun range upgrade should apply.")
	var expected_range := float(shotgun.get("range", 0.0)) + (float(shotgun.get("range_max", 0.0)) - float(shotgun.get("range", 0.0))) / float(maxi(1, int(shotgun.get("max_level", 1)) - 1))
	if not is_equal_approx(player.weapon_range, expected_range):
		failures.append("Range upgrade did not interpolate to source level 2 range.")
	if player.weapon_range <= initial_range:
		failures.append("Range upgrade did not increase shotgun targeting distance.")
	var saved: Dictionary = player._current_weapon_save_data()
	if int(saved.get("range_level", 0)) != 2:
		failures.append("Range upgrade level was not included in the weapon save record.")
	player.setup_weapon(WeaponCatalog.get_weapon("MP5"))
	player.setup_weapon(shotgun)
	if player.weapon_range_level != 2 or not is_equal_approx(player.weapon_range, expected_range):
		failures.append("Range upgrade did not persist when switching weapons.")
	var mp5 := WeaponCatalog.get_weapon("MP5")
	player.setup_weapon(mp5)
	if not is_equal_approx(player.move_speed, player.avatar_base_move_speed - 0.5):
		failures.append("MP5 movement drag was not applied when switching weapons.")
	var gatlin := WeaponCatalog.get_weapon("Gatlin")
	player.setup_weapon(gatlin)
	if not is_equal_approx(player.move_speed, player.avatar_base_move_speed - 2.0):
		failures.append("Gatlin movement drag does not match Unity's larger weapon slowdown.")
	player.setup_weapon(mp5)
	var forward_velocity := player._get_directional_movement_velocity(Vector2(0.0, -1.0))
	var side_velocity := player._get_directional_movement_velocity(Vector2(1.0, 0.0))
	var backward_velocity := player._get_directional_movement_velocity(Vector2(0.0, 1.0))
	if not is_equal_approx(-forward_velocity.z, player.move_speed) or not is_equal_approx(side_velocity.x, player.move_speed * 0.8) or not is_equal_approx(backward_velocity.z, player.move_speed * 0.5):
		failures.append("Player forward/side/back movement speeds do not match Unity's directional motor ratios.")
	var initial_stretch_max: float = player.weapon_stretch_max
	var stretch_price: int = player.get_weapon_upgrade_price("stretch")
	player.weapon_sight_position = 20.0
	if stretch_price <= 0:
		failures.append("MP5 accuracy upgrade price should be positive.")
	if not player.apply_weapon_upgrade("stretch"):
		failures.append("MP5 accuracy upgrade should apply.")
	var expected_stretch_max := float(mp5.get("stretch_max", 0.0)) + (float(mp5.get("stretch_max_max", 0.0)) - float(mp5.get("stretch_max", 0.0))) / float(maxi(1, int(mp5.get("max_level", 1)) - 1))
	if not is_equal_approx(player.weapon_stretch_max, expected_stretch_max):
		failures.append("Accuracy upgrade did not interpolate stretchMaxRange to level 2.")
	if is_equal_approx(player.weapon_stretch_max, initial_stretch_max):
		failures.append("Accuracy upgrade did not change the source stretch maximum.")
	if not is_equal_approx(player.weapon_sight_stretch_limit, expected_stretch_max):
		failures.append("Accuracy upgrade did not update the recoil stretch cap.")
	if not is_equal_approx(player.weapon_sight_position, expected_stretch_max):
		failures.append("Accuracy upgrade did not clamp an existing recoil offset to its new maximum.")
	player._update_weapon_sight_origin(false, true)
	if not is_equal_approx(player.weapon_sight_origin, minf(float(mp5.get("stretch_range_run", 0.0)), expected_stretch_max)):
		failures.append("Running sight origin did not use source stretchRangeRun.")
	player._update_weapon_sight_origin(false, false)
	if not is_equal_approx(player.weapon_sight_origin, minf(float(mp5.get("stretch_range", 0.0)), expected_stretch_max)):
		failures.append("Standing sight origin did not use source stretchRange.")
	player._apply_weapon_recoil()
	player._apply_weapon_recoil()
	if not is_equal_approx(player.weapon_sight_position, expected_stretch_max):
		failures.append("Weapon recoil did not clamp to the upgraded stretch maximum.")
	var stretch_saved: Dictionary = player._current_weapon_save_data()
	if int(stretch_saved.get("stretch_level", 0)) != 2:
		failures.append("Accuracy upgrade level was not included in the weapon save record.")
	player.setup_weapon(shotgun)
	player.setup_weapon(mp5)
	if player.weapon_stretch_level != 2 or not is_equal_approx(player.weapon_stretch_max, expected_stretch_max):
		failures.append("Accuracy upgrade did not persist when switching weapons.")
	player.magazine_size = 12
	player.ammo = 4
	player.reserve_ammo = 30
	var loaded: int = player._transfer_reload_ammo()
	if loaded != 8 or player.ammo != 12 or player.reserve_ammo != 22:
		failures.append("Reload did not transfer the full magazine immediately from reserve ammo.")
	player.ammo = 3
	player.reserve_ammo = 2
	loaded = player._transfer_reload_ammo()
	if loaded != 2 or player.ammo != 5 or player.reserve_ammo != 0:
		failures.append("Reload did not transfer only the remaining reserve when ammunition was low.")
	player.avatar_reload_ratio = 1.4
	if not is_equal_approx(player.get_reload_animation_duration(), player.reload_seconds / 1.4):
		failures.append("Avatar reloadRatio did not scale the reload animation duration.")
	EnemyCatalog.load_all()
	player.setup_weapon(shotgun)
	player.global_position = Vector3.ZERO
	player.rotation = Vector3.ZERO
	var inside_cone := ZombieScript.new()
	inside_cone.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
	inside_cone.add_to_group("zombies")
	root.add_child(inside_cone)
	inside_cone.global_position = Vector3(3.0, 0.0, -6.0)
	var outside_cone := ZombieScript.new()
	outside_cone.setup("Zombie", EnemyCatalog.get_enemy_config("Zombie"), 55.0, 9.0, 10.0, false)
	outside_cone.add_to_group("zombies")
	root.add_child(outside_cone)
	outside_cone.global_position = Vector3(4.0, 0.0, -6.0)
	var inside_health_before: float = inside_cone.health
	var outside_health_before: float = outside_cone.health
	var shotgun_damage: float = player.weapon_damage
	player._fire_shotgun_cone()
	if not is_equal_approx(inside_cone.health, inside_health_before - shotgun_damage):
		failures.append("Shotgun cone must apply one full source damage value to each enemy inside its 60-degree arc.")
	if not is_equal_approx(outside_cone.health, outside_health_before):
		failures.append("Shotgun cone must not hit an enemy outside the source 60-degree arc.")
	inside_cone.queue_free()
	outside_cone.queue_free()
	player.weapon_type = "RocketLauncher"
	player.weapon_type = "RocketLauncher"
	player.current_weapon_id = "RPG"
	player.ammo = 0
	player.reserve_ammo = 5
	player.rpg_shoot_lock_remaining = 0.5
	if player.can_start_reload():
		failures.append("RPG reload should be blocked while the source one-second shooting lock is active.")
	player.rpg_shoot_lock_remaining = 0.0
	if not player.can_start_reload():
		failures.append("RPG reload should become available after its shooting lock expires.")
	player.is_reloading = true
	if player.can_start_reload():
		failures.append("A second reload should be blocked before the 85% reload-animation threshold.")
	player.is_reloading = false
	player.free()
	if failures.is_empty():
		print("Weapon progression checks passed: range and accuracy upgrades, pricing, and per-weapon persistence.")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)
