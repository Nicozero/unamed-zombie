extends SceneTree

const SideQuestCatalogScript = preload("res://scripts/side_quest_catalog.gd")

func _initialize() -> void:
	SideQuestCatalogScript.load_all()
	var failures: Array[String] = []
	if SideQuestCatalogScript.orders.size() != 35:
		failures.append("Expected 35 scheduled side quests; got %d." % SideQuestCatalogScript.orders.size())
	if SideQuestCatalogScript.spare_orders.size() != 50:
		failures.append("Expected 50 spare side quests; got %d." % SideQuestCatalogScript.spare_orders.size())
	var first := SideQuestCatalogScript.get_order(1)
	if first.get("scene", "") != "COM2_KILL_1" or first.get("mode", 0) != 1:
		failures.append("First scheduled side quest does not match source config.")
	var boss := SideQuestCatalogScript.get_order(30)
	if boss.get("boss", "") != "FatCook_E" or boss.get("mode", 0) != 5:
		failures.append("Scheduled boss side quest 30 does not preserve FatCook_E.")
	var timed := SideQuestCatalogScript.get_order(5)
	var supplies := SideQuestCatalogScript.get_order(4)
	var rescue := SideQuestCatalogScript.get_order(33)
	if timed.get("mode", 0) != 2 or supplies.get("mode", 0) != 3 or rescue.get("mode", 0) != 4:
		failures.append("Scheduled survival, supply and rescue quest modes do not match source data.")
	var time_level_1 := SideQuestCatalogScript.get_time_mission_parameters(1)
	var time_level_15 := SideQuestCatalogScript.get_time_mission_parameters(15)
	var time_level_50 := SideQuestCatalogScript.get_time_mission_parameters(50)
	if time_level_1.get("duration", 0.0) != 60.0 or time_level_1.get("target_kills", 0) != 20 or not is_equal_approx(float(time_level_1.get("spawn_delay", 0.0)), 0.98):
		failures.append("Time Alive level-1 duration, kill target, or spawn delay differs from source.")
	if time_level_15.get("duration", 0.0) != 70.0 or time_level_15.get("target_kills", 0) != 27:
		failures.append("Time Alive level-15 progression differs from source.")
	if time_level_50.get("duration", 0.0) != 90.0 or time_level_50.get("target_kills", 0) != 45 or not is_equal_approx(float(time_level_50.get("spawn_delay", 0.0)), 0.3):
		failures.append("Time Alive level-50 scaling differs from source.")
	var spare_boss := SideQuestCatalogScript.get_order(50, true)
	if spare_boss.get("boss", "") != "Shark_E" or spare_boss.get("scene", "") != "Lab_Boss_02":
		failures.append("Spare side quest 50 does not preserve the elite Shark encounter.")
	var hp_low := SideQuestCatalogScript.get_difficulty(1)
	var hp_high := SideQuestCatalogScript.get_difficulty(200)
	var damage_high := SideQuestCatalogScript.get_difficulty(200, true)
	if hp_low.get("hpN", 0.0) != 1.0 or hp_high.get("hpN", 0.0) != 7.0:
		failures.append("Side quest HP difficulty tiers do not match source boundaries.")
	if damage_high.get("dmgN", 0.0) != 7.0:
		failures.append("Side quest damage difficulty tiers do not match source boundaries.")
	if failures.is_empty():
		print("SideQuestCatalog checks passed: 35 scheduled, 50 spare orders, and HP/damage curves.")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)
