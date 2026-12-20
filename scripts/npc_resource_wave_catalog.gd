extends RefCounted
class_name NpcResourceWaveCatalog

const CONFIG_PATH := "res://data/EnemyWaveNpcCfg.xml"
static var wave_sets: Array[Dictionary] = []
static var line_interval := 3.0
static var wave_interval := 4.0

static func load_all() -> void:
	wave_sets.clear()
	line_interval = 3.0
	wave_interval = 4.0
	var parser := XMLParser.new()
	if parser.open(CONFIG_PATH) != OK:
		push_error("Unable to open NPC resource mission wave config: " + CONFIG_PATH)
		return
	var current_wave: Dictionary = {}
	while parser.read() == OK:
		if parser.get_node_type() != XMLParser.NODE_ELEMENT:
			continue
		match parser.get_node_name():
			"IntervalCfg":
				line_interval = parser.get_named_attribute_value_safe("line").to_float()
				wave_interval = parser.get_named_attribute_value_safe("wave").to_float()
			"WaveNpc":
				current_wave = {"level": parser.get_named_attribute_value_safe("level").to_int(), "spawn_info_list": []}
			"enemy":
				if current_wave.is_empty():
					continue
				var entries: Array = current_wave["spawn_info_list"]
				entries.append({
					"type": parser.get_named_attribute_value_safe("type"),
					"count": maxi(0, parser.get_named_attribute_value_safe("count").to_int()),
					"spawn": parser.get_named_attribute_value_safe("spawn")
				})
				current_wave["spawn_info_list"] = entries
		if parser.get_node_type() == XMLParser.NODE_ELEMENT_END and parser.get_node_name() == "WaveNpc":
			if not current_wave.is_empty():
				wave_sets.append(current_wave.duplicate(true))
			current_wave.clear()

static func get_wave_for_day(day_level: int) -> Dictionary:
	for wave in wave_sets:
		if day_level <= int(wave.get("level", 0)):
			return wave.duplicate(true)
	return {}

static func get_random_wave_for_day(day_level: int, rng: RandomNumberGenerator = null) -> Dictionary:
	var eligible: Array[Dictionary] = []
	for wave in wave_sets:
		if day_level <= int(wave.get("level", 0)):
			eligible.append(wave)
	if eligible.is_empty():
		return {}
	var index := randi_range(0, eligible.size() - 1) if rng == null else rng.randi_range(0, eligible.size() - 1)
	return eligible[index].duplicate(true)

static func get_enemy_types_for_day(day_level: int) -> Array[String]:
	var wave := get_wave_for_day(day_level)
	var result: Array[String] = []
	for entry in wave.get("spawn_info_list", []):
		var enemy_type := str(entry.get("type", ""))
		if not enemy_type.is_empty() and not result.has(enemy_type):
			result.append(enemy_type)
	return result
