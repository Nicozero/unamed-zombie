extends SceneTree

const QuestCatalog = preload("res://scripts/quest_catalog.gd")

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
	if failures.is_empty():
		print("QuestCatalog checks passed: %d source campaign missions." % QuestCatalog.quests.size())
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)
