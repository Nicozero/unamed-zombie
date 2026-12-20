extends SceneTree

const NpcResourceWaveCatalog = preload("res://scripts/npc_resource_wave_catalog.gd")
const NpcResourcesMission = preload("res://scripts/npc_resources_mission.gd")
const ResourceWorker = preload("res://scripts/resource_worker.gd")
const NpcCatalog = preload("res://scripts/npc_catalog.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if not _check_source_resource_anchors():
		push_error("One or more resource mission anchors differ from the Unity scene transforms.")
		quit(1)
		return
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
	var staggered_worker := ResourceWorker.new()
	root.add_child(staggered_worker)
	staggered_worker.configure_routes(resource_node, home_node, mission, 400.0, float(worker_config.move_speed), 2)
	staggered_worker.global_position = resource_node.global_position
	staggered_worker.take_damage(10.0)
	var worker_injury_remaining: float = staggered_worker._injured_timer
	staggered_worker.take_damage(10.0)
	if not is_equal_approx(staggered_worker._injured_timer, worker_injury_remaining):
		push_error("Repeated worker hits must not restart an already active Unity injured state.")
		quit(1)
		return
	staggered_worker._physics_process(0.5)
	if staggered_worker.carrying_resource:
		push_error("A worker must not collect resources while the Unity NPC injured state is active.")
		quit(1)
		return
	staggered_worker._physics_process(0.46)
	if staggered_worker.carrying_resource:
		push_error("A worker must not transition into carry state before the 95% injury clip completes.")
		quit(1)
		return
	staggered_worker._physics_process(0.1)
	if not staggered_worker.carrying_resource:
		push_error("A worker must resume resource pickup after the injury state completes.")
		quit(1)
		return
	staggered_worker.queue_free()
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

func _check_source_resource_anchors() -> bool:
	var expected := {
		"church_spawns.json": [[-20.570702, 0.15625, -19.949703], [-26.68949, 0.15625, -6.6668034], [29.786257, 0.10644531, 14.589769]],
		"depot_spawns.json": [[20.145046, 0.15625, -17.103249], [21.427063, 0.15625, -25.549553], [0.46266174, 4.0439453, 12.270442]],
		"junkyard_spawns.json": [[18.694565, 0.15625, -13.4657], [22.638363, 0.15625, -4.773753], [-30.85895, 0.15625, 17.581362]],
		"com2_kill_3_spawns.json": [[-19.886433, 0.15625, -20.90277], [-13.342807, 0.15625, -17.626995], [39.069244, 0.10546875, 19.112125]]
	}
	for filename in expected:
		var file := FileAccess.open("res://data/maps/" + filename, FileAccess.READ)
		if file == null:
			return false
		var data = JSON.parse_string(file.get_as_text())
		if not data is Dictionary:
			return false
		var keys := ["resource_worker_spawn", "resource_pickup", "resource_home"]
		for index in range(keys.size()):
			var actual: Array = data.get(keys[index], [])
			if actual.size() != 3:
				return false
			var expected_position: Array = expected[filename][index]
			var actual_position := Vector3(float(actual[0]), float(actual[1]), float(actual[2]))
			var wanted_position := Vector3(float(expected_position[0]), float(expected_position[1]), float(expected_position[2]))
			if actual_position.distance_to(wanted_position) > 0.001:
				return false
	return true
