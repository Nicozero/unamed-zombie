extends RefCounted
class_name WeaponCatalog

const WEAPON_CONFIG_PATH := "res://data/WeaponCfg.xml"
static var weapon_configs: Dictionary = {}

static func load_all() -> void:
	weapon_configs.clear()
	var parser := XMLParser.new()
	if parser.open(WEAPON_CONFIG_PATH) != OK:
		push_error("Unable to open source weapon config: " + WEAPON_CONFIG_PATH)
		return
	var active_name := ""
	while parser.read() == OK:
		if parser.get_node_type() == XMLParser.NODE_ELEMENT:
			var node_name := parser.get_node_name()
			if node_name == "Weapon":
				active_name = parser.get_named_attribute_value_safe("weapon_name")
				weapon_configs[active_name] = {
					"name": active_name,
					"display_name": parser.get_named_attribute_value_safe("showName"),
					"price": int(_number(parser, "price", 0.0)),
					"buy_currency_type": _number(parser, "BuyCurrencyType", 1.0),
					"type": parser.get_named_attribute_value_safe("type"),
					"damage_ratio": _number(parser, "dmgRatio", 1.0),
					"initial_bullets": int(_number(parser, "initBullet", 90.0)),
					"buy_bullets": int(_number(parser, "buyBulletCount", 90.0)),
					"bullet_shop_price": int(_number(parser, "bulletShopPrice", 250.0)),
					"max_level": int(_number(parser, "maxLevel", 1.0)),
					"unlock_day": int(_number(parser, "unlockDay", 0.0)),
					"fire_interval": 0.15,
					"magazine_size": 30,
					"range": 0.0,
					"stretch_max": 0.0,
					"explode_range": 0.0,
					"frozen_time": 0.0,
					"upgrade_price_ratio": _number(parser, "upPriceRatio", 1.0),
					"combo_base": _number(parser, "ComboBase", 0.0)
				}
			elif not active_name.is_empty():
				if node_name == "Frequency":
					weapon_configs[active_name]["fire_interval"] = _number(parser, "base", 0.15)
				elif node_name == "Clip":
					weapon_configs[active_name]["magazine_size"] = int(_number(parser, "base", 30.0))
				elif node_name == "Range":
					weapon_configs[active_name]["range"] = _number(parser, "base", 0.0)
				elif node_name == "stretchMaxRange":
					weapon_configs[active_name]["stretch_max"] = _number(parser, "base", 0.0)
				elif node_name == "Ex":
					weapon_configs[active_name]["explode_range"] = _number(parser, "explodeRange", 0.0)
					weapon_configs[active_name]["frozen_time"] = _number(parser, "frozenTime", 0.0)
		elif parser.get_node_type() == XMLParser.NODE_ELEMENT_END and parser.get_node_name() == "Weapon":
			active_name = ""

static func get_weapon(name: String) -> Dictionary:
	return weapon_configs.get(name, weapon_configs.get("MP5", {}))

static func _number(parser: XMLParser, attribute: String, fallback: float) -> float:
	var value := parser.get_named_attribute_value_safe(attribute)
	return value.to_float() if not value.is_empty() else fallback
