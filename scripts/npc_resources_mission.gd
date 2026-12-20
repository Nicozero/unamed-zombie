extends Node
class_name NpcResourcesMission

signal progress_changed(current: int, target: int)
signal mission_completed

var current_resources := 0
var target_resources := 2
var is_finished := false
var day_level := 1
var selected_wave: Dictionary = {}

func start_mission(day: int, rng: RandomNumberGenerator = null) -> bool:
	NpcResourceWaveCatalog.load_all()
	day_level = maxi(1, day)
	selected_wave = NpcResourceWaveCatalog.get_random_wave_for_day(day_level, rng)
	current_resources = 0
	target_resources = 2
	is_finished = false
	progress_changed.emit(current_resources, target_resources)
	return not selected_wave.is_empty()

func add_resources(count: int) -> bool:
	if is_finished or count <= 0:
		return is_finished
	current_resources += count
	progress_changed.emit(current_resources, target_resources)
	if current_resources >= target_resources:
		is_finished = true
		mission_completed.emit()
		return true
	return false

func get_progress_text() -> String:
	return "%d / %d" % [mini(current_resources, target_resources), target_resources]
