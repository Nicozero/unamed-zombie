extends SceneTree

const ComboProgressionScript = preload("res://scripts/combo_progression.gd")

func _initialize() -> void:
	call_deferred("_run_checks")

func _run_checks() -> void:
	var failures: Array[String] = []
	if ComboProgressionScript.decay_rate(0) != 0.75:
		failures.append("Unbuffed combo meter should decay at 0.75 points per second.")
	if ComboProgressionScript.tier_for_value(9.99) != 0:
		failures.append("Combo should remain inactive below 10 points.")
	if ComboProgressionScript.tier_for_value(10.0) != 1:
		failures.append("Fast combo should activate at 10 points.")
	if ComboProgressionScript.tier_for_value(20.0) != 2:
		failures.append("Strong combo should activate at 20 points.")
	if ComboProgressionScript.tier_for_value(30.0) != 3:
		failures.append("SuperMan combo should activate at 30 points.")
	if ComboProgressionScript.tier_for_value(24.0, 3) != 3:
		failures.append("Original combo should retain the highest buff until its meter empties.")
	if ComboProgressionScript.decay_rate(1) != 1.5:
		failures.append("Fast combo decay should be 1.5 points per second.")
	if ComboProgressionScript.decay_rate(2) != 2.25:
		failures.append("Strong combo decay should be 2.25 points per second.")
	if ComboProgressionScript.decay_rate(3) != 3.75:
		failures.append("SuperMan combo decay should be 3.75 points per second.")
	if ComboProgressionScript.limit_for_tier(3) != 40.0:
		failures.append("SuperMan combo meter should use the 40-point cap.")
	if failures.is_empty():
		print("Combo progression checks passed: source thresholds, tier retention and decay.")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)
