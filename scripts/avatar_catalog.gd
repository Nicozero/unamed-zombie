extends RefCounted
class_name AvatarCatalog

const AVATAR_PATH := "res://data/AvatarCfg.xml"
const SKILL_PATH := "res://data/SkillCfg.xml"
static var avatar_configs: Dictionary = {}
static var skill_configs: Dictionary = {}
static var combo_configs: Array[Dictionary] = []
static var exp_configs: Array[Dictionary] = []
static var global_configs: Dictionary = {}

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
					"avatar_name", "type", "showName", "firstSkill", "price",
					"CrystalUnlockPrice", "unlockDay", "maxLevel", "hpRatio",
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
				global_configs[node].append(_attributes(parser, []))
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
					"name", "showName", "owner", "ownerType", "content",
					"unlockLevel", "maxLevel", "unlockPrice", "upPriceRatio",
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
