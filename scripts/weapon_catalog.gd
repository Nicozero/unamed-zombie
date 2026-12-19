extends RefCounted
class_name WeaponCatalog

# Values transcribed from the upstream WeaponCfg.txt. The source mod's 1.4.1
# changelog applies balance changes beyond this base config; these are port defaults.
const WEAPONS := [
	{"id": "MP5", "display_name": "MP5", "damage": 34.0, "fire_interval": 0.13, "magazine": 150, "reserve": 450, "pellets": 1, "spread": 0.012, "unlock_day": 0},
	{"id": "Winchester1200", "display_name": "Winchester 1200", "damage": 54.4, "fire_interval": 1.2, "magazine": 12, "reserve": 96, "pellets": 8, "spread": 0.09, "unlock_day": 3},
	{"id": "M16", "display_name": "M16", "damage": 176.8, "fire_interval": 0.14, "magazine": 150, "reserve": 300, "pellets": 1, "spread": 0.01, "unlock_day": 6},
	{"id": "Xm1014", "display_name": "XM-1014", "damage": 187.0, "fire_interval": 0.8, "magazine": 16, "reserve": 96, "pellets": 8, "spread": 0.1, "unlock_day": 12},
	{"id": "AK47", "display_name": "AK-47", "damage": 510.0, "fire_interval": 0.16, "magazine": 150, "reserve": 300, "pellets": 1, "spread": 0.025, "unlock_day": 20},
	{"id": "Gatlin", "display_name": "Gatling", "damage": 612.0, "fire_interval": 0.07, "magazine": 500, "reserve": 1000, "pellets": 1, "spread": 0.055, "unlock_day": 25},
	{"id": "FN2000", "display_name": "FN2000", "damage": 578.0, "fire_interval": 0.16, "magazine": 200, "reserve": 300, "pellets": 1, "spread": 0.018, "unlock_day": -1}
]

static func available_for_day(day: int) -> Array:
	var result: Array = []
	for weapon in WEAPONS:
		if int(weapon.unlock_day) < 0 or day >= int(weapon.unlock_day):
			result.append(weapon)
	return result
