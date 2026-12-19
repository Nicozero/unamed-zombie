extends RefCounted
class_name CampaignDirector

signal mission_started(quest: Dictionary)
signal mission_updated(message: String)
signal mission_completed(quest: Dictionary, reward: int)

var active_quest: Dictionary = {}
var completed_levels: Array[int] = []
var rescue_ready := false
var rescue_person_found := false
var reward_cash := 0

func begin_for_wave(wave: int) -> Dictionary:
	var quest := QuestCatalog.get_quest(wave)
	if quest.is_empty() or completed_levels.has(wave):
		active_quest = {}
		rescue_ready = false
		rescue_person_found = false
		return {}
	active_quest = quest
	rescue_ready = false
	rescue_person_found = false
	mission_started.emit(active_quest)
	return active_quest.duplicate(true)

func is_boss_mission() -> bool:
	return not active_quest.is_empty() and int(active_quest.get("mode", 0)) == 5

func is_rescue_mission() -> bool:
	return not active_quest.is_empty() and int(active_quest.get("mode", 0)) == 4

func get_boss_to_spawn() -> String:
	return str(active_quest.get("boss", "")) if is_boss_mission() else ""

func on_boss_defeated(enemy_type: String) -> bool:
	if not is_boss_mission() or str(active_quest.get("boss", "")) != enemy_type:
		return false
	_complete_active(EnemyCatalog.get_main_finish_reward(int(active_quest.get("level", 0))))
	return true

func rescue_person() -> bool:
	if not is_rescue_mission() or rescue_person_found:
		return false
	rescue_person_found = true
	mission_updated.emit("SURVIVOR FOUND — CLEAR THE REMAINING ZOMBIES")
	return true

func on_wave_cleared() -> bool:
	if not is_rescue_mission() or rescue_ready or not rescue_person_found:
		return false
	rescue_ready = true
	mission_updated.emit("EXTRACTION OPEN — REACH THE BEACON AND PRESS E")
	return true

func extract() -> bool:
	if not is_rescue_mission() or not rescue_ready:
		return false
	_complete_active(EnemyCatalog.get_main_finish_reward(int(active_quest.get("level", 0))))
	return true

func _complete_active(reward: int) -> void:
	var finished := active_quest.duplicate(true)
	completed_levels.append(int(finished.get("level", 0)))
	reward_cash = reward
	active_quest = {}
	rescue_ready = false
	rescue_person_found = false
	mission_completed.emit(finished, reward)
