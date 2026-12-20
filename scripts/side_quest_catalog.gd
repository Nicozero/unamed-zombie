extends RefCounted
class_name SideQuestCatalog

const ORDER_CONFIG_PATH := "res://data/SideQuestCfg.xml"
const SPARE_CONFIG_PATH := "res://data/SideQuestSpareCfg.xml"
const DIFFICULTY_CONFIG_PATH := "res://data/SideQuestDifficultyCfg.xml"

const MODE_DESCRIPTIONS := {
	1: "Clear the area of infected.",
	2: "Survive the timed enemy assault.",
	3: "Recover supplies from the area.",
	4: "Rescue and escort the survivor.",
	5: "Defeat the configured boss.",
	8: "Complete the main campaign mission."
}

static var orders: Dictionary = {}
static var spare_orders: Dictionary = {}
static var hp_difficulty: Array[Dictionary] = []
static var damage_difficulty: Array[Dictionary] = []

static func load_all() -> void:
	orders = _read_orders(ORDER_CONFIG_PATH)
	spare_orders = _read_orders(SPARE_CONFIG_PATH)
	hp_difficulty = _read_difficulty("SideQuestHpDifficulty")
	damage_difficulty = _read_difficulty("SideQuestDmgDifficulty")

static func _read_orders(path: String) -> Dictionary:
	var result: Dictionary = {}
	var parser := XMLParser.new()
	if parser.open(path) != OK:
		push_error("Unable to open side quest config: " + path)
		return result
	while parser.read() == OK:
		if parser.get_node_type() != XMLParser.NODE_ELEMENT or parser.get_node_name() != "SideQuestOrder":
			continue
		var level := int(parser.get_named_attribute_value_safe("level"))
		if level <= 0:
			continue
		var mode := int(parser.get_named_attribute_value_safe("mode"))
		result[level] = {
			"level": level,
			"scene": parser.get_named_attribute_value_safe("scene"),
			"mode": mode,
			"boss": parser.get_named_attribute_value_safe("boss"),
			"description": MODE_DESCRIPTIONS.get(mode, "Complete the side quest.")
		}
	return result

static func _read_difficulty(node_name: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var parser := XMLParser.new()
	if parser.open(DIFFICULTY_CONFIG_PATH) != OK:
		push_error("Unable to open side quest difficulty config.")
		return result
	while parser.read() == OK:
		if parser.get_node_type() != XMLParser.NODE_ELEMENT or parser.get_node_name() != node_name:
			continue
		var entry: Dictionary = {}
		for attribute in ["levelRange", "hpN", "hpParaA", "hpParaB", "dmgN", "dmgParaA", "dmgParaB"]:
			var value := parser.get_named_attribute_value_safe(attribute)
			if not value.is_empty():
				entry[attribute] = float(value)
		if entry.has("levelRange"):
			result.append(entry)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["levelRange"] < b["levelRange"])
	return result

static func get_time_mission_parameters(level: int) -> Dictionary:
	var day := maxi(1, level)
	return {
		"duration": 60.0 + float(int(day / 15)) * 10.0,
		"target_kills": 20 + int(day / 2),
		"spawn_delay": maxf(0.3, 1.0 - float(day) / 50.0)
	}

static func get_order(level: int, use_spare: bool = false) -> Dictionary:
	var source: Dictionary = spare_orders if use_spare else orders
	return source.get(level, {}).duplicate(true)

static func get_difficulty(level: int, for_damage: bool = false) -> Dictionary:
	var curve: Array[Dictionary] = damage_difficulty if for_damage else hp_difficulty
	var selected: Dictionary = {}
	for entry in curve:
		if float(entry.get("levelRange", 0.0)) > float(level):
			break
		selected = entry
	return selected.duplicate(true)
