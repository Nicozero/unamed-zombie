extends RefCounted
class_name EnemyCatalog

const ENEMY_CONFIG_PATH := "res://data/EnemyCfg.xml"
const NORMAL_WAVE_PATH := "res://data/EnemyWaveNormalCfg.xml"
const ENDLESS_BOSS_WAVE_PATH := "res://data/EnemyWaveEndlessBossCfg.xml"
const ENDLESS_WAVE_PATH := "res://data/EnemyWaveEndlessCfg.xml"
const CAMPAIGN_BOSS_WAVE_PATH := "res://data/EnemyWaveBossCfg.xml"
const DAILY_WAVE_PATH := "res://data/EnemyWaveDailyCfg.xml"
const CRAZY_DAILY_WAVE_PATH := "res://data/EnemyWaveCrazyDailyCfg.xml"
const MAIN_DIFFICULTY_PATH := "res://data/MainQuestDifficultyCfg.xml"

static var enemy_configs: Dictionary = {}
static var normal_waves: Dictionary = {}
static var endless_waves: Array = []
static var endless_wave_sets: Dictionary = {}
static var endless_wave_interval := 6.0
static var endless_line_interval := 1.0
static var endless_boss_waves: Dictionary = {}
static var campaign_boss_waves: Dictionary = {}
static var daily_waves: Dictionary = {}
static var crazy_daily_waves: Dictionary = {}
static var daily_wave_interval := 6.0
static var daily_line_interval := 1.0
static var crazy_daily_wave_interval := 1.0
static var crazy_daily_line_interval := 3.0
static var normal_wave_interval := 6.0
static var normal_line_interval := 1.0
static var boss_wave_interval := 3.0
static var boss_line_interval := 8.0
static var standard_reward_parameters: Dictionary = {"para_a": -13875.70021, "para_b": -48.37001713, "para_c": 50.0, "para_k": -1.5}
static var mission_reward_ratios: Dictionary = {"main": 0.0, "side": 1.0, "daily_a": 0.7, "daily_b": 2.0}
static var mission_finish_reward_ratios: Dictionary = {"side": 3.5, "daily_a": 2.0, "daily_b": 10.0}
static var standard_enemy_counts: Array[Dictionary] = []
static var main_difficulty: Dictionary = {}

static func load_all() -> void:
	enemy_configs.clear()
	normal_waves.clear()
	endless_waves.clear()
	endless_wave_sets.clear()
	endless_wave_interval = 6.0
	endless_line_interval = 1.0
	endless_boss_waves.clear()
	campaign_boss_waves.clear()
	daily_waves.clear()
	crazy_daily_waves.clear()
	daily_wave_interval = 6.0
	daily_line_interval = 1.0
	crazy_daily_wave_interval = 1.0
	crazy_daily_line_interval = 3.0
	normal_wave_interval = 6.0
	normal_line_interval = 1.0
	boss_wave_interval = 3.0
	boss_line_interval = 8.0
	standard_reward_parameters = {"para_a": -13875.70021, "para_b": -48.37001713, "para_c": 50.0, "para_k": -1.5}
	mission_reward_ratios = {"main": 0.0, "side": 1.0, "daily_a": 0.7, "daily_b": 2.0}
	mission_finish_reward_ratios = {"side": 3.5, "daily_a": 2.0, "daily_b": 10.0}
	standard_enemy_counts.clear()
	main_difficulty.clear()
	_load_enemy_configs()
	_load_main_difficulty()
	_load_normal_waves()
	_load_endless_waves()
	_load_endless_boss_waves()
	_load_campaign_boss_waves()
	_load_daily_waves()
	_load_crazy_daily_waves()

static func _load_enemy_configs() -> void:
	var parser := XMLParser.new()
	if parser.open(ENEMY_CONFIG_PATH) != OK:
		push_error("Unable to open source enemy config: " + ENEMY_CONFIG_PATH)
		return
	var active_name := ""
	while parser.read() == OK:
		if parser.get_node_type() == XMLParser.NODE_ELEMENT:
			var node_name := parser.get_node_name()
			if node_name == "StandardMonster":
				standard_reward_parameters = {
					"para_a": _number(parser, "paraA", -13875.70021),
					"para_b": _number(parser, "paraB", -48.37001713),
					"para_c": _number(parser, "paraC", 50.0),
					"para_k": _number(parser, "paraK", -1.5)
				}
			elif node_name == "MissionMonsterReward":
				mission_reward_ratios = {
					"main": _number(parser, "ratioMain", 0.0),
					"side": _number(parser, "ratioSide", 1.0),
					"daily_a": _number(parser, "ratioDailyA", 0.7),
					"daily_b": _number(parser, "ratioDailyB", 2.0)
				}
			elif node_name == "MissionFinishReward":
				mission_finish_reward_ratios = {
					"side": _number(parser, "ratioSide", 3.5),
					"daily_a": _number(parser, "ratioDailyA", 2.0),
					"daily_b": _number(parser, "ratioDailyB", 10.0)
				}
			elif node_name == "StandardMonsterCount":
				standard_enemy_counts.append({
					"level": int(parser.get_named_attribute_value_safe("levelRange")),
					"base": _number(parser, "base", 30.0),
					"para": _number(parser, "para", 0.0)
				})
			elif node_name == "Monster":
				active_name = parser.get_named_attribute_value_safe("name")
				enemy_configs[active_name] = {
					"name": active_name,
					"view_range": _number(parser, "viewRange", 20.0),
					"attack_range": _number(parser, "attackRange", 1.5),
					"move_speed": _number(parser, "walkSpeed", 2.8),
					"attack_frequency": _number(parser, "attackFrequency", 1.5),
					"attack_priority": parser.get_named_attribute_value_safe("priority"),
					"mission_weight": _number(parser, "missionWeight", 1.0),
					"hp_ratio": _number(parser, "hpRatio", 1.0),
					"damage_ratio": _number(parser, "damRatio", 1.0),
					"reward_ratio": _number(parser, "rewardRatio", 1.0),
					"extra": {}
				}
			elif node_name == "Ex" and not active_name.is_empty():
				var extra: Dictionary = enemy_configs[active_name]["extra"]
				for index in range(parser.get_attribute_count()):
					var key := parser.get_attribute_name(index)
					extra[key] = parser.get_attribute_value(index).to_float()
				enemy_configs[active_name]["extra"] = extra
		elif parser.get_node_type() == XMLParser.NODE_ELEMENT_END and parser.get_node_name() == "Monster":
			active_name = ""

static func _load_normal_waves() -> void:
	var parser := XMLParser.new()
	if parser.open(NORMAL_WAVE_PATH) != OK:
		push_error("Unable to open source wave config: " + NORMAL_WAVE_PATH)
		return
	var current_level := 0
	var current_groups: Array = []
	while parser.read() == OK:
		if parser.get_node_type() == XMLParser.NODE_ELEMENT:
			var node_name := parser.get_node_name()
			if node_name == "IntervalCfg":
				normal_wave_interval = _number(parser, "wave", 6.0)
				normal_line_interval = _number(parser, "line", 1.0)
			elif node_name == "WaveNormal":
				current_level = int(parser.get_named_attribute_value_safe("level"))
				current_groups = []
			elif node_name == "enemy" and current_level > 0:
				current_groups.append({
					"type": parser.get_named_attribute_value_safe("type"),
					"count": maxi(1, int(parser.get_named_attribute_value_safe("count"))),
					"spawn": parser.get_named_attribute_value_safe("spawn")
				})
		elif parser.get_node_type() == XMLParser.NODE_ELEMENT_END and parser.get_node_name() == "WaveNormal":
			if current_level == 9999:
				endless_waves.append(current_groups.duplicate(true))
			elif current_level > 0:
				normal_waves[current_level] = current_groups.duplicate(true)
			current_level = 0
			current_groups = []


static func _load_endless_waves() -> void:
	var parser := XMLParser.new()
	if parser.open(ENDLESS_WAVE_PATH) != OK:
		push_error("Unable to open source endless wave config: " + ENDLESS_WAVE_PATH)
		return
	var current_level := 0
	var current_groups: Array = []
	while parser.read() == OK:
		if parser.get_node_type() == XMLParser.NODE_ELEMENT:
			var node_name := parser.get_node_name()
			if node_name == "IntervalCfg":
				endless_wave_interval = _number(parser, "wave", 6.0)
				endless_line_interval = _number(parser, "line", 1.0)
			elif node_name == "WaveEndless":
				current_level = int(parser.get_named_attribute_value_safe("level"))
				current_groups = []
			elif node_name == "enemy" and current_level > 0:
				current_groups.append({
					"type": parser.get_named_attribute_value_safe("type"),
					"count": maxi(1, int(parser.get_named_attribute_value_safe("count"))),
					"spawn": parser.get_named_attribute_value_safe("spawntype")
				})
		elif parser.get_node_type() == XMLParser.NODE_ELEMENT_END and parser.get_node_name() == "WaveEndless":
			if current_level > 0:
				endless_wave_sets[current_level] = current_groups.duplicate(true)
			current_level = 0
			current_groups = []

static func _load_endless_boss_waves() -> void:
	var parser := XMLParser.new()
	if parser.open(ENDLESS_BOSS_WAVE_PATH) != OK:
		push_error("Unable to open source Endless boss wave config: " + ENDLESS_BOSS_WAVE_PATH)
		return
	var current_level := 0
	var current_groups: Array = []
	while parser.read() == OK:
		if parser.get_node_type() == XMLParser.NODE_ELEMENT:
			var node_name := parser.get_node_name()
			if node_name == "WaveEndlessBoss":
				current_level = int(parser.get_named_attribute_value_safe("level"))
				current_groups = []
			elif node_name == "enemy" and current_level > 0:
				current_groups.append({
					"type": parser.get_named_attribute_value_safe("type"),
					"count": maxi(1, int(parser.get_named_attribute_value_safe("count"))),
					"spawn": parser.get_named_attribute_value_safe("spawntype")
				})
		elif parser.get_node_type() == XMLParser.NODE_ELEMENT_END and parser.get_node_name() == "WaveEndlessBoss":
			if current_level > 0:
				endless_boss_waves[current_level] = current_groups.duplicate(true)
			current_level = 0
			current_groups = []


static func _load_campaign_boss_waves() -> void:
	var parser := XMLParser.new()
	if parser.open(CAMPAIGN_BOSS_WAVE_PATH) != OK:
		push_error("Unable to open source campaign boss wave config: " + CAMPAIGN_BOSS_WAVE_PATH)
		return
	var current_level := 0
	var current_groups: Array = []
	while parser.read() == OK:
		if parser.get_node_type() == XMLParser.NODE_ELEMENT:
			var node_name := parser.get_node_name()
			if node_name == "IntervalCfg":
				boss_wave_interval = _number(parser, "wave", 3.0)
				boss_line_interval = _number(parser, "line", 8.0)
			elif node_name == "WaveBoss":
				current_level = int(parser.get_named_attribute_value_safe("level"))
				current_groups = []
			elif node_name == "enemy" and current_level > 0:
				current_groups.append({
					"type": parser.get_named_attribute_value_safe("type"),
					"count": maxi(1, int(parser.get_named_attribute_value_safe("count"))),
					"spawn": parser.get_named_attribute_value_safe("spawn")
				})
		elif parser.get_node_type() == XMLParser.NODE_ELEMENT_END and parser.get_node_name() == "WaveBoss":
			if current_level > 0:
				campaign_boss_waves[current_level] = current_groups.duplicate(true)
			current_level = 0
			current_groups = []


static func _load_daily_waves() -> void:
	var parser := XMLParser.new()
	if parser.open(DAILY_WAVE_PATH) != OK:
		push_error("Unable to open source daily wave config: " + DAILY_WAVE_PATH)
		return
	var current_level := 0
	var current_groups: Array = []
	while parser.read() == OK:
		if parser.get_node_type() == XMLParser.NODE_ELEMENT:
			var node_name := parser.get_node_name()
			if node_name == "IntervalCfg":
				daily_wave_interval = _number(parser, "wave", 6.0)
				daily_line_interval = _number(parser, "line", 1.0)
			elif node_name == "DailyWave":
				current_level = int(parser.get_named_attribute_value_safe("level"))
				current_groups = []
			elif node_name == "enemy" and current_level > 0:
				current_groups.append({
					"type": parser.get_named_attribute_value_safe("type"),
					"count": maxi(1, int(parser.get_named_attribute_value_safe("count"))),
					"spawn": parser.get_named_attribute_value_safe("spawn")
				})
		elif parser.get_node_type() == XMLParser.NODE_ELEMENT_END and parser.get_node_name() == "DailyWave":
			if current_level > 0:
				daily_waves[current_level] = current_groups.duplicate(true)
			current_level = 0
			current_groups = []

static func _load_crazy_daily_waves() -> void:
	var parser := XMLParser.new()
	if parser.open(CRAZY_DAILY_WAVE_PATH) != OK:
		push_error("Unable to open source crazy daily wave config: " + CRAZY_DAILY_WAVE_PATH)
		return
	var current_level := 0
	var current_groups: Array = []
	while parser.read() == OK:
		if parser.get_node_type() == XMLParser.NODE_ELEMENT:
			var node_name := parser.get_node_name()
			if node_name == "IntervalCfg":
				crazy_daily_wave_interval = _number(parser, "wave", 1.0)
				crazy_daily_line_interval = _number(parser, "line", 3.0)
			elif node_name == "DailyWave":
				current_level = int(parser.get_named_attribute_value_safe("level"))
				current_groups = []
			elif node_name == "enemy" and current_level > 0:
				current_groups.append({
					"type": parser.get_named_attribute_value_safe("type"),
					"count": maxi(1, int(parser.get_named_attribute_value_safe("count"))),
					"spawn": parser.get_named_attribute_value_safe("spawn")
				})
		elif parser.get_node_type() == XMLParser.NODE_ELEMENT_END and parser.get_node_name() == "DailyWave":
			if current_level > 0:
				crazy_daily_waves[current_level] = current_groups.duplicate(true)
			current_level = 0
			current_groups = []

static func get_daily_wave(level: int, crazy_daily: bool = false) -> Array:
	var source: Dictionary = crazy_daily_waves if crazy_daily else daily_waves
	return source.get(level, []).duplicate(true)

static func get_cleaner_wave(level: int) -> Array:
	var groups := get_wave(level)
	var scale_factor := clampf(0.2 + float(level) / 300.0, 0.3, 0.4)
	for group in groups:
		group["count"] = maxi(1, int(ceil(float(group.get("count", 1)) * scale_factor)))
	return groups

static func get_campaign_boss_wave(level: int) -> Array:
	return campaign_boss_waves.get(level, []).duplicate(true)

static func get_campaign_wave(level: int, boss_mission: bool = false) -> Array:
	if boss_mission:
		var boss_wave := get_campaign_boss_wave(level)
		if not boss_wave.is_empty():
			return boss_wave
	return get_wave(level)

static func get_endless_spawn_parameters(day_level: int) -> Dictionary:
	var level_index := maxi(0, int((day_level - 30) / 5))
	return {
		"max_enemies": 12 + 4 * level_index,
		"spawn_rate": maxf(0.02, 0.75 * pow(0.9, float(level_index)))
	}

static func get_endless_wave(level: int) -> Array:
	var selected_level := -1
	for key in endless_wave_sets.keys():
		var candidate := int(key)
		if candidate >= level and (selected_level == -1 or candidate < selected_level):
			selected_level = candidate
	if selected_level == -1:
		for key in endless_wave_sets.keys():
			var candidate := int(key)
			if candidate <= level and candidate > selected_level:
				selected_level = candidate
	return endless_wave_sets.get(selected_level, []).duplicate(true)

static func get_endless_boss_wave(level: int) -> Array:
	return endless_boss_waves.get(level, []).duplicate(true)

static func _load_main_difficulty() -> void:
	var parser := XMLParser.new()
	if parser.open(MAIN_DIFFICULTY_PATH) != OK:
		push_error("Unable to open main quest difficulty config: " + MAIN_DIFFICULTY_PATH)
		return
	while parser.read() == OK:
		if parser.get_node_type() == XMLParser.NODE_ELEMENT and parser.get_node_name() == "MainQuestDifficulty":
			var level := int(parser.get_named_attribute_value_safe("level"))
			if level > 0:
				main_difficulty[level] = {
					"reward": _number(parser, "reward", 0.0),
					"finish_reward": _number(parser, "finishReward", 0.0),
					"player_hp": _number(parser, "playerHp", 0.0),
					"player_dps": _number(parser, "playerDps", 0.0),
					"weapon_dps": _number(parser, "weaponDps", 0.0),
					"kill_time": _number(parser, "killTime", 0.0),
					"death_time": _number(parser, "deathTime", 0.0),
					"combo_value": _number(parser, "comboVal", 1.0)
				}

static func get_standard_enemy_count(day_level: int) -> float:
	var selected: Dictionary = {}
	for entry in standard_enemy_counts:
		if day_level >= int(entry.get("level", 0)) and (selected.is_empty() or int(entry.level) > int(selected.level)):
			selected = entry
	if selected.is_empty():
		return 0.0
	return float(selected.base) + float(selected.para) * float(day_level - int(selected.level))

static func get_main_finish_reward(day_level: int) -> int:
	var difficulty: Dictionary = main_difficulty.get(day_level, {})
	return int(difficulty.get("finish_reward", 0.0))

static func get_main_standard_reward(day_level: int) -> float:
	var difficulty: Dictionary = main_difficulty.get(day_level, {})
	if difficulty.is_empty():
		return 0.0
	var enemy_count := get_standard_enemy_count(day_level)
	if enemy_count <= 0.0:
		return 0.0
	return float(difficulty.get("reward", 0.0)) / enemy_count * float(mission_reward_ratios.get("side", 1.0))

static func get_raw_side_standard_reward(day_level: int) -> float:
	var level := maxf(1.0, float(day_level))
	var para_a := float(standard_reward_parameters.get("para_a", -13875.70021))
	var para_b := float(standard_reward_parameters.get("para_b", -48.37001713))
	var para_c := float(standard_reward_parameters.get("para_c", 50.0))
	var para_k := float(standard_reward_parameters.get("para_k", -1.5))
	return para_a * pow(level - para_b, para_k) + para_c

static func get_side_standard_reward(day_level: int) -> float:
	return get_raw_side_standard_reward(day_level) * float(mission_reward_ratios.get("side", 1.0))

static func get_side_standard_reward_total(day_level: int) -> float:
	return get_raw_side_standard_reward(day_level) * get_standard_enemy_count(day_level)

static func get_side_finish_reward(day_level: int) -> int:
	var total := get_side_standard_reward_total(day_level)
	var result := int(float(mission_finish_reward_ratios.get("side", 3.5)) * total / 1.5)
	if day_level > 85:
		return int(total) * 4
	if day_level > 55:
		return int(total) * 3
	if day_level > 35:
		return int(total) * 2
	return result

static func get_daily_finish_reward(day_level: int, crazy_daily: bool = false) -> int:
	var ratio_key := "daily_a" if crazy_daily else "daily_b"
	var ratio := float(mission_finish_reward_ratios.get(ratio_key, 10.0 if crazy_daily else 2.0))
	return int(ratio * get_side_standard_reward_total(day_level))

static func get_daily_standard_reward(day_level: int, crazy_daily: bool = false) -> float:
	var daily_ratio_key := "daily_b" if crazy_daily else "daily_a"
	var daily_ratio := float(mission_reward_ratios.get(daily_ratio_key, 0.7 if not crazy_daily else 2.0))
	return get_raw_side_standard_reward(day_level) * daily_ratio

static func get_enemy_config(enemy_name: String) -> Dictionary:
	if enemy_configs.has(enemy_name):
		return enemy_configs[enemy_name]
	return enemy_configs.get("Zombie", {
		"name": "Zombie", "view_range": 20.0, "attack_range": 1.2,
		"move_speed": 2.8, "attack_frequency": 1.6, "mission_weight": 1.0,
		"hp_ratio": 1.5, "damage_ratio": 0.8, "reward_ratio": 0.8, "extra": {}
	})

static func get_wave(level: int) -> Array:
	if normal_waves.has(level):
		return normal_waves[level].duplicate(true)
	if not endless_waves.is_empty():
		var endless_index := posmod(level - 27, endless_waves.size())
		return endless_waves[endless_index].duplicate(true)
	if not normal_waves.is_empty():
		return normal_waves[normal_waves.keys().max()].duplicate(true)
	return [{"type": "Zombie", "count": 8 + level, "spawn": "grave"}]

static func _number(parser: XMLParser, attribute: String, fallback: float) -> float:
	var value := parser.get_named_attribute_value_safe(attribute)
	return value.to_float() if not value.is_empty() else fallback
