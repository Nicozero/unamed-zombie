extends SceneTree

const QuestCatalog = preload("res://scripts/quest_catalog.gd")
const CampaignDirectorScript = preload("res://scripts/campaign_director.gd")
const WeaponCatalog = preload("res://scripts/weapon_catalog.gd")

func _initialize() -> void:
	QuestCatalog.load_all()
	var failures: Array[String] = []
	if QuestCatalog.quests.size() != 10:
		failures.append("Expected 10 source campaign quests; got %d." % QuestCatalog.quests.size())
	var first := QuestCatalog.get_quest(2)
	if first.get("mode", 0) != 4 or first.get("avatar", "") != "Mike":
		failures.append("Level 2 rescue mission differs from source config.")
	var first_boss := QuestCatalog.get_quest(3)
	if first_boss.get("boss", "") != "FatCook" or first_boss.get("weapon", "") != "Winchester1200":
		failures.append("Level 3 FatCook boss mission differs from source config.")
	var next_quest := QuestCatalog.get_next_quest(3)
	if next_quest.get("level", 0) != 6 or next_quest.get("boss", "") != "Haoke_A":
		failures.append("Quest progression after level 3 should unlock Haoke_A at level 6.")
	WeaponCatalog.load_all()
	for level in QuestCatalog.quests.keys():
		var mission: Dictionary = QuestCatalog.get_quest(int(level))
		var reward_weapon := str(mission.get("weapon", ""))
		if not reward_weapon.is_empty() and not WeaponCatalog.weapon_configs.has(reward_weapon):
			failures.append("Campaign level %d references missing weapon reward %s." % [int(level), reward_weapon])
		if int(mission.get("mode", 0)) == 5 and str(mission.get("boss", "")).is_empty():
			failures.append("Campaign boss mission at level %d has no configured boss." % int(level))
		if int(mission.get("mode", 0)) == 4 and str(mission.get("avatar", "")).is_empty():
			failures.append("Campaign rescue mission at level %d has no rescue character." % int(level))
	var director: CampaignDirector = CampaignDirectorScript.new()
	var rescue_quest := director.begin_for_wave(2)
	if rescue_quest.is_empty() or not director.is_rescue_mission():
		failures.append("Campaign director did not activate the level 2 rescue objective.")
	if director.on_wave_cleared() or director.rescue_ready:
		failures.append("Rescue mission incorrectly unlocked extraction before the survivor was found.")
	if not director.rescue_person() or not director.rescue_person_found:
		failures.append("Campaign director did not accept the survivor rescue interaction.")
	if not director.on_wave_cleared() or not director.rescue_ready:
		failures.append("Rescue mission did not unlock extraction after the survivor and wave objectives were complete.")
	var completed: Array = []
	director.mission_completed.connect(func(quest: Dictionary, reward: int): completed.append([quest.get("level", 0), reward]))
	if not director.extract() or completed != [[2, 0]]:
		failures.append("Rescue extraction should complete the mission without paying the preview-only finish reward.")
	var boss_quest := director.begin_for_wave(3)
	if boss_quest.is_empty() or director.get_boss_to_spawn() != "FatCook":
		failures.append("Campaign director did not select the level 3 FatCook encounter.")
	if not director.on_boss_defeated("FatCook") or completed.size() != 2 or completed[1] != [3, 0]:
		failures.append("Defeating the campaign boss should complete the objective without paying the preview-only finish reward.")
	if director.on_boss_defeated("FatCook"):
		failures.append("Campaign director accepted a duplicate boss completion.")
	if failures.is_empty():
		print("QuestCatalog and CampaignDirector checks passed: %d source missions and rescue/boss objectives." % QuestCatalog.quests.size())
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)
