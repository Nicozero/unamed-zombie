extends SceneTree

const NpcResourceWaveCatalog = preload("res://scripts/npc_resource_wave_catalog.gd")
const NpcResourcesMission = preload("res://scripts/npc_resources_mission.gd")
const ResourceWorker = preload("res://scripts/resource_worker.gd")
const NpcCatalog = preload("res://scripts/npc_catalog.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	NpcResourceWaveCatalog.load_all()
	if NpcResourceWaveCatalog.wave_sets.size() != 28:
		push_error("NPC resource wave import should contain all 28 source wave entries.")
		quit(1)
		return
	if not is_equal_approx(NpcResourceWaveCatalog.line_interval, 3.0) or not is_equal_approx(NpcResourceWaveCatalog.wave_interval, 4.0):
		push_error("NPC resource wave timing does not match source config.")
		quit(1)
	var day_1 := NpcResourceWaveCatalog.get_wave_set_for_day(1)
	var day_26 := NpcResourceWaveCatalog.get_wave_set_for_day(26)
	var day_27 := NpcResourceWaveCatalog.get_wave_set_for_day(27)
	if day_1.size() != 1 or int(day_1[0].get("level", 0)) != 1 or day_26.size() != 1 or int(day_26[0].get("level", 0)) != 26 or day_27.size() != 2 or int(day_27[0].get("level", 0)) != 9999:
		push_error("NPC resource mission wave threshold selection differs from Unity.")
		quit(1)
		return
	if not NpcResourceWaveCatalog.get_enemy_types_for_day(1).has("Zombie_Commis") or not NpcResourceWaveCatalog.get_enemy_types_for_day(26).has("Nurse_E"):
		push_error("NPC resource mission enemy type extraction is incomplete.")
		quit(1)
		return

	var mission := NpcResourcesMission.new()
	root.add_child(mission)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	if not mission.start_mission(27, rng) or mission.selected_wave.is_empty():
		push_error("NPC resource mission failed to select its source wave.")
		quit(1)
		return
	NpcCatalog.load_all()
	var worker_config := NpcCatalog.get_npc_config("worker")
	if worker_config.is_empty() or not is_equal_approx(float(worker_config.get("move_speed", 0.0)), 3.2) or not is_equal_approx(float(worker_config.get("hp_ratio", 0.0)), 2.0):
		push_error("Worker NPC config did not preserve source speed and health ratio.")
		quit(1)
		return
	var worker := ResourceWorker.new()
	root.add_child(worker)
	var resource_node := Node3D.new()
	resource_node.position = Vector3(2.0, 0.0, 0.0)
	root.add_child(resource_node)
	var home_node := Node3D.new()
	home_node.position = Vector3(-2.0, 0.0, 0.0)
	root.add_child(home_node)
	worker.global_position = Vector3(2.0, 0.0, 0.0)
	worker.configure_routes(resource_node, home_node, mission, 200.0 * float(worker_config.hp_ratio), float(worker_config.move_speed), 2)
	worker.global_position = resource_node.global_position
	worker._deliver_resource()
	if mission.current_resources != 1 or mission.is_finished:
		push_error("Worker first resource delivery did not update mission progress.")
		quit(1)
		return
	worker._deliver_resource()
	if mission.current_resources != 2 or not mission.is_finished or worker.worker_state != "finished":
		push_error("Worker second resource delivery did not finish the mission.")
		quit(1)
		return
	worker.take_damage(50.0)
	if worker.health != 350.0:
		push_error("Resource worker damage did not use the configured NPC health pool.")
		quit(1)
		return
	print("NPC resource mission checks passed: imported wave thresholds, worker delivery, objective completion, and damage.")
	quit(0)
