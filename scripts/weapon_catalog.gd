extends RefCounted
class_name WeaponCatalog

const WEAPON_CONFIG_PATH := "res://data/WeaponCfg.xml"
const STANDARD_CONFIG_PATH := "res://data/StandardWeaponCfg.xml"
static var weapon_configs: Dictionary = {}
static var standard_weapon_curves: Dictionary = {"StandardWeaponDps": [], "StandardWeaponPrice": [], "StandardWeaponVoucher": []}

static func load_all() -> void:
	weapon_configs.clear()
	var parser := XMLParser.new()
	if parser.open(WEAPON_CONFIG_PATH) != OK:
		push_error("Unable to open source weapon config: " + WEAPON_CONFIG_PATH)
		return
	_load_standard_weapon_curves()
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
					"bullet_shop_currency_type": int(_number(parser, "BulletShopCurrencyType", 1.0)),
					"bullet_battle_price": int(_number(parser, "bulletBalletPrice", 450.0)),
					"bullet_battle_currency_type": int(_number(parser, "BulletBattleCurrencyType", 1.0)),
					"battle_bullet_count_ratio": _number(parser, "battleButtleCountRatio", 1.0),
					"max_level": int(_number(parser, "maxLevel", 1.0)),
					"unlock_day": int(_number(parser, "unlockDay", 0.0)),
					"fire_interval": 0.15,
					"frequency_max": 0.15,
					"magazine_size": 30,
					"magazine_max": 30,
					"range": 0.0,
					"range_max": 0.0,
					"stretch_max": 0.0,
					"stretch_max_max": 0.0,
					"stretch_price_ratio": _number(parser, "upStretchPriceRatio", 1.0),
					"stretch_range": _number(parser, "stretchRange", 0.0),
					"stretch_range_run": _number(parser, "stretchRangeRun", 0.0),
					"recoil": _number(parser, "Recoil", 0.0),
					"move_speed_drag": _number(parser, "moveSpeedDrag", 0.0),
					"after_fire_time": _number(parser, "AfterFireTime", 0.8),
					"auto_lock": _number(parser, "AutoLock", 0.0) > 0.5,
					"infinite_ammo": _number(parser, "infinityAmmo", 0.0) > 0.5,
					"explode_range": 0.0,
					"frozen_time": 0.0,
					"extra_base": _number(parser, "base", 0.0),
					"extra_max": _number(parser, "max", 0.0),
					"extra_price_base": _number(parser, "priceBase", 0.0),
					"extra_price_max": _number(parser, "priceMax", 0.0),
					"upgrade_price_ratio": _number(parser, "upPriceRatio", 1.0),
					"upgrade_currency_type": int(_number(parser, "UpgradeCurrencyType", 1.0)),
					"damage_price_ratio": _number(parser, "upDamagePriceRatio", 1.0),
					"frequency_price_ratio": _number(parser, "upFrequencyPriceRatio", 1.0),
					"clip_price_ratio": _number(parser, "upClipPriceRatio", 1.0),
					"range_price_ratio": _number(parser, "upRangePriceRatio", 1.0),
					"combo_base": _number(parser, "ComboBase", 0.0)
				}
			elif not active_name.is_empty():
				if node_name == "Frequency":
					weapon_configs[active_name]["fire_interval"] = _number(parser, "base", 0.15)
					weapon_configs[active_name]["frequency_max"] = _number(parser, "max", weapon_configs[active_name]["fire_interval"])
				elif node_name == "Clip":
					weapon_configs[active_name]["magazine_size"] = int(_number(parser, "base", 30.0))
					weapon_configs[active_name]["magazine_max"] = int(_number(parser, "max", weapon_configs[active_name]["magazine_size"]))
				elif node_name == "Range":
					weapon_configs[active_name]["range"] = _number(parser, "base", 0.0)
					weapon_configs[active_name]["range_max"] = _number(parser, "max", weapon_configs[active_name]["range"])
				elif node_name == "stretchMaxRange":
					weapon_configs[active_name]["stretch_max"] = _number(parser, "base", 0.0)
					weapon_configs[active_name]["stretch_max_max"] = _number(parser, "max", weapon_configs[active_name]["stretch_max"])
				elif node_name == "Ex":
					weapon_configs[active_name]["explode_range"] = _number(parser, "explodeRange", 0.0)
					weapon_configs[active_name]["frozen_time"] = _number(parser, "frozenTime", 0.0)
					weapon_configs[active_name]["extra_base"] = _number(parser, "base", weapon_configs[active_name]["extra_base"])
					weapon_configs[active_name]["extra_max"] = _number(parser, "max", weapon_configs[active_name]["extra_max"])
					weapon_configs[active_name]["extra_price_base"] = _number(parser, "priceBase", weapon_configs[active_name]["extra_price_base"])
					weapon_configs[active_name]["extra_price_max"] = _number(parser, "priceMax", weapon_configs[active_name]["extra_price_max"])
		elif parser.get_node_type() == XMLParser.NODE_ELEMENT_END and parser.get_node_name() == "Weapon":
			active_name = ""

static func get_weapon(name: String) -> Dictionary:
	return weapon_configs.get(name, weapon_configs.get("MP5", {}))

static func _number(parser: XMLParser, attribute: String, fallback: float) -> float:
	var value := parser.get_named_attribute_value_safe(attribute)
	return value.to_float() if not value.is_empty() else fallback

static func _load_standard_weapon_curves() -> void:
	standard_weapon_curves = {"StandardWeaponDps": [], "StandardWeaponPrice": [], "StandardWeaponVoucher": []}
	var parser := XMLParser.new()
	if parser.open(STANDARD_CONFIG_PATH) != OK:
		push_error("Unable to open standard weapon config: " + STANDARD_CONFIG_PATH)
		return
	while parser.read() == OK:
		if parser.get_node_type() != XMLParser.NODE_ELEMENT:
			continue
		var node_name := parser.get_node_name()
		if not standard_weapon_curves.has(node_name):
			continue
		standard_weapon_curves[node_name].append({
			"level_range": int(parser.get_named_attribute_value_safe("levelRange")),
			"base": _number(parser, "base", 0.0),
			"para": _number(parser, "para", 1.0)
		})
	for curve_name in standard_weapon_curves:
		standard_weapon_curves[curve_name].sort_custom(
			func(a: Dictionary, b: Dictionary) -> bool:
				return int(a.level_range) < int(b.level_range)
		)

static func get_standard_weapon_value(curve_name: String, level: int) -> float:
	var curve: Array = standard_weapon_curves.get(curve_name, [])
	if curve.is_empty():
		return 0.0
	var selected: Dictionary = {}
	for entry in curve:
		if int(entry.get("level_range", 0)) > level:
			break
		selected = entry
	if selected.is_empty():
		return 0.0
	return float(selected.get("base", 0.0)) * pow(
		float(selected.get("para", 1.0)),
		maxi(0, level - int(selected.get("level_range", 0)))
	)

static func get_standard_weapon_dps(level: int) -> float:
	return get_standard_weapon_value("StandardWeaponDps", level)

static func get_standard_weapon_price(level: int) -> float:
	return get_standard_weapon_value("StandardWeaponPrice", level)

static func get_standard_weapon_voucher_price(level: int) -> float:
	return get_standard_weapon_value("StandardWeaponVoucher", level)


static func get_weapon_frequency(config: Dictionary, level: int) -> float:
	var max_level := maxi(1, int(config.get("max_level", 1)))
	var base_frequency := float(config.get("fire_interval", 0.15))
	var max_frequency := float(config.get("frequency_max", base_frequency))
	var clamped_level := clampi(level, 1, max_level)
	return base_frequency + float(clamped_level - 1) * (max_frequency - base_frequency) / float(maxi(1, max_level - 1))

static func get_weapon_damage_per_shot(config: Dictionary, damage_level: int = 1) -> float:
	var level := maxi(1, damage_level)
	var standard_dps := get_standard_weapon_dps(level)
	var frequency_at_damage_level := get_weapon_frequency(config, level)
	return standard_dps * frequency_at_damage_level * float(config.get("damage_ratio", 1.0))


static func get_weapon_upgrade_price(config: Dictionary, track: String, current_level: int) -> int:
	var max_level := maxi(1, int(config.get("max_level", 1)))
	if current_level >= max_level or current_level < 1:
		return 0
	var next_level := current_level + 1
	var weapon_type := str(config.get("type", "")).to_lower()
	var normalized_track := track.to_lower()
	if normalized_track == "damage" and weapon_type == "medicine":
		var medicine_price_base := float(config.get("extra_price_base", 0.0))
		var medicine_price_max := float(config.get("extra_price_max", 0.0))
		return int(medicine_price_base + float(current_level) * (medicine_price_max - medicine_price_base) / float(max_level - 1))
	if normalized_track == "clip" and weapon_type == "shield":
		var shield_price_base := float(config.get("extra_price_base", 0.0))
		var shield_price_max := float(config.get("extra_price_max", 0.0))
		return int(shield_price_base + float(current_level) * (shield_price_max - shield_price_base) / float(max_level - 1))
	var ratio_key := "damage_price_ratio"
	match normalized_track:
		"frequency":
			ratio_key = "frequency_price_ratio"
		"clip":
			ratio_key = "clip_price_ratio"
		"range":
			ratio_key = "range_price_ratio"
		"stretch":
			ratio_key = "stretch_price_ratio"
		"damage":
			ratio_key = "damage_price_ratio"
		_:
			return 0
	var currency_type := int(config.get("upgrade_currency_type", 1))
	var curve_name := ""
	if currency_type == 2:
		curve_name = "StandardWeaponVoucher"
	elif currency_type == 1:
		curve_name = "StandardWeaponPrice"
	else:
		return 9999 if normalized_track == "frequency" else 0
	var base_value := get_standard_weapon_value(curve_name, next_level)
	return int(base_value * float(config.get("upgrade_price_ratio", 1.0)) * float(config.get(ratio_key, 1.0)))
