extends SceneTree

const AvatarCatalogScript = preload("res://scripts/avatar_catalog.gd")

func _initialize() -> void:
	call_deferred("_run_checks")

func _run_checks() -> void:
	AvatarCatalogScript.load_all()
	var failures: Array[String] = []
	if AvatarCatalogScript.avatar_configs.size() != 5:
		failures.append("Expected all five source playable avatar definitions.")
	if AvatarCatalogScript.skill_configs.size() != 5:
		failures.append("Expected all five source avatar skill definitions.")
	var human := AvatarCatalogScript.get_avatar("Human")
	var mike := AvatarCatalogScript.get_avatar("Mike")
	var swat := AvatarCatalogScript.get_avatar("Swat")
	var doctor := AvatarCatalogScript.get_avatar("Doctor")
	if human.is_empty() or human.get("firstSkill", "") != "Whirlwind":
		failures.append("Human starter skill mapping was not imported.")
	if human.get("showName", "") != "Joe Blo" or int(human.get("maxLevel", 0)) != 60:
		failures.append("Human display name or level cap differs from source.")
	if float(human.get("stats", {}).get("hp", {}).get("base", 0.0)) != 500.0:
		failures.append("Human base HP differs from source.")
	if mike.get("firstSkill", "") != "BaseballRobot" or swat.get("firstSkill", "") != "Grenade":
		failures.append("Mike or Swat starter skill mapping was not imported.")
	if doctor.get("firstSkill", "") != "Enchant":
		failures.append("Doctor starter skill mapping was not imported.")
	var grenade := AvatarCatalogScript.get_skill("Grenade")
	if grenade.get("owner", "") != "Swat" or int(grenade.get("maxLevel", 0)) != 20:
		failures.append("Grenade ownership or skill level cap differs from source.")
	if not is_equal_approx(float(grenade.get("stats", {}).get("range", {}).get("max", 0.0)), 8.0):
		failures.append("Grenade maximum range differs from source.")
	var cowboy_skill := AvatarCatalogScript.get_skill_for_avatar("Cowboy")
	if cowboy_skill.get("name", "") != "Scarecrow":
		failures.append("Cowboy skill lookup did not resolve Scarecrow.")
	if AvatarCatalogScript.combo_configs.size() != 3 or AvatarCatalogScript.exp_configs.size() != 4:
		failures.append("Avatar combo or experience progression curves are incomplete.")
	if not AvatarCatalogScript.global_configs.has("SkillUpPriceCfg"):
		failures.append("Skill upgrade pricing parameters were not imported.")
	elif not is_equal_approx(float(AvatarCatalogScript.global_configs.SkillUpPriceCfg.get("ParaA", 0.0)), 3.43069):
		failures.append("Skill upgrade pricing parameter A differs from source.")
	var price_1 := AvatarCatalogScript.get_skill_upgrade_price(grenade, 1)
	var price_2 := AvatarCatalogScript.get_skill_upgrade_price(grenade, 2)
	if price_1 <= 0 or price_2 <= price_1:
		failures.append("Skill upgrade price progression is not increasing.")
	if AvatarCatalogScript.get_skill_upgrade_price(grenade, int(grenade.get("maxLevel", 20))) != 0:
		failures.append("Maximum-level skill should not have an upgrade price.")
	if failures.is_empty():
		print("AvatarCatalog checks passed: %d avatars, %d skills, combo and XP curves." % [AvatarCatalogScript.avatar_configs.size(), AvatarCatalogScript.skill_configs.size()])
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)
