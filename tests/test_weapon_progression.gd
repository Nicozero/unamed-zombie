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
	var initial_range := player.weapon_range
	var upgrade_price := player.get_weapon_upgrade_price("range")
	if upgrade_price <= 0:
		failures.append("Shotgun range upgrade price should be positive.")
	if not player.apply_weapon_upgrade("range"):
		failures.append("Shotgun range upgrade should apply.")
	var expected_range := float(shotgun.get("range", 0.0)) + (float(shotgun.get("range_max", 0.0)) - float(shotgun.get("range", 0.0))) / float(maxi(1, int(shotgun.get("max_level", 1)) - 1))
	if not is_equal_approx(player.weapon_range, expected_range):
		failures.append("Range upgrade did not interpolate to source level 2 range.")
	if player.weapon_range <= initial_range:
		failures.append("Range upgrade did not increase shotgun targeting distance.")
	var saved := player._current_weapon_save_data()
	if int(saved.get("range_level", 0)) != 2:
		failures.append("Range upgrade level was not included in the weapon save record.")
	player.setup_weapon(WeaponCatalog.get_weapon("MP5"))
	player.setup_weapon(shotgun)
	if player.weapon_range_level != 2 or not is_equal_approx(player.weapon_range, expected_range):
		failures.append("Range upgrade did not persist when switching weapons.")
	player.free()
	if failures.is_empty():
		print("Weapon progression checks passed: range upgrade, price, and per-weapon persistence.")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)
