extends RefCounted
class_name AvatarCatalog

const AVATAR_PATH := "res://data/AvatarCfg.xml"
const SKILL_PATH := "res://data/SkillCfg.xml"
static var avatar_configs: Dictionary = {}
static var skill_configs: Dictionary = {}
static var combo_configs: Array[Dictionary] = []
static var exp_configs: Array[Dictionary] = []
static var global_configs: Dictionary = {}
static var enchantable_enemy_types: Array[String] = [
	"Zombie_Commis", "BoomerTimer", "BoomerTimer_E", "Zombie", "Nurse", "Boomer",
	"Clown", "Zombie_Commis_E", "Zombie_E", "Nurse_E", "Boomer_E", "Clown_E"
]

static func load_all() -> void:
	avatar_configs.clear()
	skill_configs.clear()
	combo_configs.clear()
	exp_configs.clear()
	global_configs.clear()
	_load_avatars()
	_load_skills()

static func _load_avatars() -> void:
	var parser := XMLParser.new()
	if parser.open(AVATAR_PATH) != OK:
		push_error("Unable to open avatar config: " + AVATAR_PATH)
		return
	var active := ""
	while parser.read() == OK:
		if parser.get_node_type() == XMLParser.NODE_ELEMENT:
			var node := parser.get_node_name()
			if node == "Avatar":
				active = parser.get_named_attribute_value_safe("avatar_name")
				avatar_configs[active] = _attributes(parser, [
					"price", "CrystalUnlockPrice", "unlockDay", "maxLevel", "hpRatio",
					"reloadRatio", "fixVal", "existState", "upHpPriceFactor",
					"upDamagePriceFactor", "upArmorPriceFactor", "upPriceFactor"
				])
				avatar_configs[active]["stats"] = {}
			elif node in ["HP", "Speed", "Damage", "Armor", "Ex"] and not active.is_empty():
				avatar_configs[active]["stats"][node.to_lower()] = {
					"base": _number(parser, "base", 0.0),
					"max": _number(parser, "max", 0.0)
				}
			elif node == "AvatarCombo":
				combo_configs.append(_attributes(parser, ["level", "DmgRatio", "RateRatio"]))
			elif node == "AvatarExp":
				exp_configs.append(_attributes(parser, ["levelRange", "ParaA", "ParaB"]))
			elif node in ["GameInitCurrency", "Rebirth", "AvatarHpCfg", "AvatarUpCfg", "AvatarHpUpPriceCfg", "AvatarDamagePriceCfg", "AvatarArmorPriceCfg", "ExchgCurrcyCfg", "ChannelSceneColor"]:
				global_configs[node] = global_configs.get(node, [])
				global_configs[node].append(_attributes(parser, ["ParaA", "ParaB", "ParaC", "ParaK"]))
		elif parser.get_node_type() == XMLParser.NODE_ELEMENT_END and parser.get_node_name() == "Avatar":
			active = ""

static func _load_skills() -> void:
	var parser := XMLParser.new()
	if parser.open(SKILL_PATH) != OK:
		push_error("Unable to open skill config: " + SKILL_PATH)
		return
	var active := ""
	while parser.read() == OK:
		if parser.get_node_type() == XMLParser.NODE_ELEMENT:
			var node := parser.get_node_name()
			if node == "Skill":
				active = parser.get_named_attribute_value_safe("name")
				skill_configs[active] = _attributes(parser, [
					"ownerType", "unlockLevel", "maxLevel", "unlockPrice", "upPriceRatio",
					"damagePara", "existState"
				])
				skill_configs[active]["stats"] = {}
			elif node == "SkillUpPriceCfg":
				global_configs[node] = _attributes(parser, ["ParaA", "ParaB", "ParaK"])
			elif node in ["CDTime", "LifeTime", "HP", "Frequency", "Damage", "Range"] and not active.is_empty():
				skill_configs[active]["stats"][node.to_lower()] = {
					"base": _number(parser, "base", 0.0),
					"max": _number(parser, "max", 0.0)
				}
		elif parser.get_node_type() == XMLParser.NODE_ELEMENT_END and parser.get_node_name() == "Skill":
			active = ""

static func get_avatar(name: String) -> Dictionary:
	return avatar_configs.get(name, {}).duplicate(true)

static func get_skill(name: String) -> Dictionary:
	return skill_configs.get(name, {}).duplicate(true)

static func get_skill_for_avatar(name: String) -> Dictionary:
	var avatar := get_avatar(name)
	return get_skill(str(avatar.get("firstSkill", "")))

static func _attributes(parser: XMLParser, numeric_keys: Array) -> Dictionary:
	var result := {}
	for index in range(parser.get_attribute_count()):
		var key := parser.get_attribute_name(index)
		var value := parser.get_attribute_value(index)
		result[key] = value.to_float() if key in numeric_keys else value
	return result

static func _number(parser: XMLParser, attribute: String, fallback: float) -> float:
	var value := parser.get_named_attribute_value_safe(attribute)
	return value.to_float() if not value.is_empty() else fallback


static func get_enchantable_enemy_types(level: int) -> Array[String]:
	var result: Array[String] = []
	var unlocked_count := mini(maxi(1, level) + 1, enchantable_enemy_types.size())
	for index in range(unlocked_count):
		result.append(enchantable_enemy_types[index])
	return result

static func get_skill_stat_value(skill: Dictionary, stat: String, level: int, fallback: float = 0.0) -> float:
	var stats: Dictionary = skill.get("stats", {})
	var values: Dictionary = stats.get(stat.to_lower(), {})
	if not values.has("base"):
		return fallback
	var base_value := float(values.get("base", fallback))
	var max_level := maxi(1, int(skill.get("maxLevel", 20)))
	var safe_level := clampi(level, 1, max_level)
	if stat.to_lower() == "damage":
		var damage_para := float(skill.get("damagePara", 1.0))
		return base_value * pow(maxf(0.0, damage_para), float(safe_level - 1))
	var max_value := float(values.get("max", base_value))
	var progress := float(safe_level - 1) / float(maxi(1, max_level - 1))
	return lerpf(base_value, max_value, progress)

static func get_skill_upgrade_price(skill: Dictionary, current_level: int) -> int:
	var max_level := maxi(1, int(skill.get("maxLevel", 20)))
	if current_level >= max_level:
		return 0
	var cfg: Dictionary = global_configs.get("SkillUpPriceCfg", {})
	var para_a := float(cfg.get("ParaA", 3.43069))
	var para_b := float(cfg.get("ParaB", 5.0))
	var para_k := float(cfg.get("ParaK", 1.8))
	var ratio := maxf(1.0, float(skill.get("upPriceRatio", 1.1)))
	var base_price := para_a * pow(float(maxi(1, current_level)), para_k) + para_b
	return maxi(1, int(ceil(base_price * pow(ratio, float(maxi(0, current_level - 1))))))

static func get_avatar_upgrade_price(avatar: Dictionary, stat: String, current_level: int) -> int:
	var max_level := maxi(1, int(avatar.get("maxLevel", 60)))
	if current_level >= max_level:
		return 0
	var config_key := ""
	var ratio_key := ""
	match stat.to_lower():
		"hp":
			config_key = "AvatarHpUpPriceCfg"
			ratio_key = "upHpPriceFactor"
		"damage":
			config_key = "AvatarDamagePriceCfg"
			ratio_key = "upDamagePriceFactor"
		"armor":
			config_key = "AvatarArmorPriceCfg"
			ratio_key = "upArmorPriceFactor"
		_:
			return 0
	var configs: Array = global_configs.get(config_key, [])
	if configs.is_empty():
		return 0
	var price_config: Dictionary = configs[0]
	var para_a := float(price_config.get("ParaA", 0.0))
	var para_b := float(price_config.get("ParaB", 0.0))
	var para_k := float(price_config.get("ParaK", 1.0))
	var level_offset := float(current_level - 1)
	var ratio := float(avatar.get(ratio_key, 1.0))
	return maxi(0, int((para_a * pow(level_offset, para_k) + para_b) * ratio))

static func get_avatar_stat_value(avatar: Dictionary, stat: String, level: int) -> float:
	var stats: Dictionary = avatar.get("stats", {})
	var values: Dictionary = stats.get(stat.to_lower(), {})
	var base_value := float(values.get("base", 0.0))
	var max_value := float(values.get("max", base_value))
	var max_level := maxi(1, int(avatar.get("maxLevel", 60)))
	var safe_level := clampi(level, 1, max_level)
	if stat.to_lower() == "hp":
		var hp_configs: Array = global_configs.get("AvatarHpCfg", [])
		if hp_configs.is_empty():
			return base_value
		var hp_cfg: Dictionary = hp_configs[0]
		var a := float(hp_cfg.get("ParaA", 0.0))
		var b := float(hp_cfg.get("ParaB", 0.0))
		var c := float(hp_cfg.get("ParaC", 0.0))
		return base_value + (a * pow(float(safe_level), 2.0) + b * safe_level + c) * float(avatar.get("hpRatio", 1.0))
	var progress := float(safe_level - 1) / float(maxi(1, max_level - 1))
	progress = pow(progress, 2.0)
	return base_value + (max_value - base_value) * progress

static func get_avatar_speed_value(avatar: Dictionary, level: int) -> float:
	var stats: Dictionary = avatar.get("stats", {})
	var values: Dictionary = stats.get("speed", {})
	var base_value := float(values.get("base", 0.0))
	var max_value := float(values.get("max", base_value))
	var max_level := maxi(1, int(avatar.get("maxLevel", 60)))
	var progress := float(clampi(level, 1, max_level) - 1) / float(maxi(1, max_level - 1))
	return lerpf(base_value, max_value, progress)

static func get_avatar_level_upgrade_price(avatar: Dictionary, current_level: int) -> int:
	var max_level := maxi(1, int(avatar.get("maxLevel", 60)))
	if current_level >= max_level:
		return 0
	var configs: Array = global_configs.get("AvatarUpCfg", [])
	if configs.is_empty():
		return 0
	var price_config: Dictionary = configs[0]
	var level_offset := float(current_level - 1)
	var base_price := float(price_config.get("ParaA", 0.0)) * pow(level_offset, float(price_config.get("ParaK", 1.0))) + float(price_config.get("ParaB", 0.0))
	return maxi(0, int(base_price * float(avatar.get("upPriceFactor", 1.0))))
