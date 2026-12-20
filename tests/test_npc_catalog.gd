extends SceneTree

const NpcCatalog = preload("res://scripts/npc_catalog.gd")

func _initialize() -> void:
	NpcCatalog.load_all()
	var follower := NpcCatalog.get_npc_config("follower")
	var worker := NpcCatalog.get_npc_config("worker")
	if follower.is_empty() or worker.is_empty():
		push_error("Source follower and worker NPC configs were not imported.")
		quit(1)
		return
	if not is_equal_approx(float(follower.get("move_speed", 0.0)), 1.8) or not is_equal_approx(float(follower.get("hp_ratio", 0.0)), 2.0):
		push_error("Follower movement speed or HP ratio differs from source NPCCfg.")
		quit(1)
		return
	if not is_equal_approx(float(worker.get("move_speed", 0.0)), 3.2) or not is_equal_approx(float(worker.get("hp_ratio", 0.0)), 2.0):
		push_error("Worker movement speed or HP ratio differs from source NPCCfg.")
		quit(1)
		return
	print("NpcCatalog checks passed: follower and worker source stats imported.")
	quit(0)
