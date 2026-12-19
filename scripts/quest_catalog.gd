extends RefCounted
class_name QuestCatalog

const QUEST_CONFIG_PATH := "res://data/MainQuestCfg.xml"
static var quests: Dictionary = {}

static func load_all() -> void:
	quests.clear()
	var parser := XMLParser.new()
	if parser.open(QUEST_CONFIG_PATH) != OK:
		push_error("Unable to open source main quest config: " + QUEST_CONFIG_PATH)
		return
	while parser.read() == OK:
		if parser.get_node_type() == XMLParser.NODE_ELEMENT and parser.get_node_name() == "MainQuest":
			var level := int(parser.get_named_attribute_value_safe("level"))
			if level <= 0:
				continue
			quests[level] = {
				"level": level,
				"scene": parser.get_named_attribute_value_safe("scene"),
				"mode": int(parser.get_named_attribute_value_safe("mode")),
				"boss": parser.get_named_attribute_value_safe("boss"),
				"comment": parser.get_named_attribute_value_safe("comment"),
				"avatar": parser.get_named_attribute_value_safe("avatar"),
				"weapon": parser.get_named_attribute_value_safe("weapon")
			}

static func get_quest(level: int) -> Dictionary:
	return quests.get(level, {}).duplicate(true)

static func get_next_quest(current_level: int) -> Dictionary:
	var levels: Array = quests.keys()
	levels.sort()
	for level in levels:
		if int(level) > current_level:
			return get_quest(int(level))
	return {}
