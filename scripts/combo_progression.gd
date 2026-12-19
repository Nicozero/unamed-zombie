extends RefCounted
class_name ComboProgression

static func tier_for_value(value: float, current_tier: int = 0) -> int:
	var earned_tier := 3 if value >= 30.0 else (2 if value >= 20.0 else (1 if value >= 10.0 else 0))
	return maxi(clampi(current_tier, 0, 3), earned_tier)

static func decay_rate(tier: int) -> float:
	match clampi(tier, 0, 3):
		1:
			return 0.75 * 2.0
		2:
			return 0.75 * 3.0
		3:
			return 0.75 * 5.0
		0:
			return 0.75
		_:
			return 0.0

static func limit_for_tier(tier: int) -> float:
	return [10.0, 20.0, 30.0, 40.0][clampi(tier, 0, 3)]
