extends SceneTree

const PlayerScript = preload("res://scripts/player.gd")
const WeaponCatalog = preload("res://scripts/weapon_catalog.gd")

func _initialize() -> void:
	call_deferred("_run_checks")

func _run_checks() -> void:
	WeaponCatalog.load_all()
	var failures: Array[String] = []
	var player = PlayerScript.new()
	var shotgun := WeaponCatalog.get_weapon("Winchester1200")
	player.setup_weapon(shotgun)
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
