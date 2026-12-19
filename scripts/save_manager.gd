extends RefCounted
class_name SaveManager

const SAVE_PATH := "user://com_zombies_progress.cfg"

static func save_progress(data: Dictionary, path: String = SAVE_PATH) -> Error:
	var config := ConfigFile.new()
	config.set_value("progress", "data", data.duplicate(true))
	return config.save(path)

static func load_progress(path: String = SAVE_PATH) -> Dictionary:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return {}
	var data = config.get_value("progress", "data", {})
	return data.duplicate(true) if data is Dictionary else {}
