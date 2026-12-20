extends RefCounted
class_name PickupDropManager

var hp_drop_chance := 0.5
var bullet_drop_chance := 0.75
var crystal_drop_chance := 1.0
var gold_drop_chance := 1.25
var hp_package_ratio := 2.0
var bullet_package_ratio := 1.0
var cash_package_value := 2500

func get_drop_chances(is_endless: bool) -> Dictionary:
	return {
		"hp": hp_drop_chance,
		"bullet": bullet_drop_chance * (0.5 if is_endless else 1.0),
		"crystal": crystal_drop_chance if is_endless else 0.0,
		"gold": gold_drop_chance if is_endless else 0.0,
	}

func roll_drops(is_endless: bool, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var drops: Array[Dictionary] = []
	var chances := get_drop_chances(is_endless)
	for item_type in chances:
		var chance := float(chances[item_type])
		if chance > 0.0 and rng.randf_range(0.0, 100.0) <= chance:
			drops.append({"item_type": item_type, "value": 0})
	return drops
