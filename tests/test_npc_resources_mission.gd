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
	if _worker_animation(worker) != "Forward01":
		push_error("ResourceWorker must start with the source Forward01 animation.")
		quit(1)
		return
	if _worker_has_resource_box(worker):
		push_error("ResourceWorker must not create the source cube before pickup starts.")
		quit(1)
		return
	worker.global_position = resource_node.global_position
	worker._physics_process(0.01)
	var take_up_duration := _worker_animation_length(worker, "TakeUp01") * 0.95
	if worker.worker_state != "taking_up" or worker.carrying_resource or not is_equal_approx(worker._interaction_timer, take_up_duration):
		push_error("Worker TakeUp timer must equal 95% of the imported TakeUp01 clip length.")
		quit(1)
		return
	if _worker_animation(worker) != "TakeUp01":
		push_error("ResourceWorker must play TakeUp01 during resource pickup.")
		quit(1)
		return
	if not _worker_has_resource_box(worker):
		push_error("ResourceWorker must attach the source Cube prefab equivalent to Bip01 Prop1 at pickup start.")
		quit(1)
		return
	var resource_box_attachment := worker.find_child("Resource_Box_Attachment", true, false) as BoneAttachment3D
	var resource_box_mesh := worker.find_child("Cube", true, false) as MeshInstance3D
	if resource_box_attachment == null or resource_box_attachment.bone_name != "Bip01 Prop1":
		push_error("The carried Unity Cube must attach to the source Bip01 Prop1 hand bone.")
		quit(1)
		return
	if resource_box_mesh == null or not resource_box_mesh.mesh is BoxMesh:
		push_error("The carried resource prop must use the source Unity primitive Cube mesh.")
		quit(1)
		return
	var cube_mesh := resource_box_mesh.mesh as BoxMesh
	if not cube_mesh.size.is_equal_approx(Vector3.ONE) or not resource_box_mesh.transform.is_equal_approx(Transform3D.IDENTITY):
		push_error("The carried resource Cube must preserve the source unit size and identity local transform.")
		quit(1)
		return
	var cube_material := resource_box_mesh.material_override as StandardMaterial3D
	if cube_material == null or cube_material.albedo_texture == null or not cube_material.albedo_texture.resource_path.ends_with("/Box_02.png"):
		push_error("The carried resource Cube must use the original Unity Box_02 texture material.")
		quit(1)
		return
	if not cube_material.albedo_color.is_equal_approx(Color(0.60294116, 0.60294116, 0.60294116, 1.0)) or not cube_material.disable_receive_shadows:
		push_error("The carried resource Cube must preserve the original Box_02 tint and receive-shadow setting.")
		quit(1)
		return
	worker.take_damage(10.0)
	if worker._injured_timer > 0.0 or worker.worker_state != "taking_up":
		push_error("Damage during TakeUp must not replace the source resource interaction state with Injured.")
		quit(1)
		return
	worker._physics_process(take_up_duration * 0.5)
	worker._physics_process(take_up_duration * 0.44)
	if worker.carrying_resource or worker.worker_state != "taking_up":
		push_error("Worker must not finish TakeUp before 95% of the source clip has elapsed.")
		quit(1)
		return
	worker._physics_process(take_up_duration * 0.06 + 0.01)
	if not worker.carrying_resource or worker.worker_state != "carrying":
		push_error("Worker must start carrying only after the source TakeUp animation reaches 95%.")
		quit(1)
		return
	if _worker_animation(worker) != "Carry01":
		push_error("ResourceWorker must play Carry01 while carrying resources.")
		quit(1)
		return
	worker.global_position = home_node.global_position
	worker._physics_process(0.01)
	var put_down_duration := _worker_animation_length(worker, "PutDown01") * 0.95
	if worker.worker_state != "putting_down" or mission.current_resources != 0 or not is_equal_approx(worker._interaction_timer, put_down_duration):
		push_error("Worker PutDown timer must equal 95% of the imported PutDown01 clip length.")
		quit(1)
		return
	if _worker_animation(worker) != "PutDown01":
		push_error("ResourceWorker must play PutDown01 during delivery.")
		quit(1)
		return
	worker.take_damage(10.0)
	if worker._injured_timer > 0.0 or worker.worker_state != "putting_down":
		push_error("Damage during PutDown must not replace the source resource interaction state with Injured.")
		quit(1)
		return
	worker._physics_process(put_down_duration + 0.01)
	if _worker_has_resource_box(worker):
		push_error("ResourceWorker must remove the carried cube after PutDown reaches 95%.")
		quit(1)
		return
	var staggered_worker := ResourceWorker.new()
	root.add_child(staggered_worker)
	staggered_worker.configure_routes(resource_node, home_node, mission, 400.0, float(worker_config.move_speed), 2)
	staggered_worker.global_position = resource_node.global_position
	staggered_worker.take_damage(10.0)
	if _worker_animation(staggered_worker) != "Damage01":
		push_error("ResourceWorker must play Damage01 when injured without a carried resource.")
		quit(1)
		return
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
	if staggered_worker.worker_state != "taking_up" or staggered_worker.carrying_resource:
		push_error("A worker must resume by entering the source TakeUp state after the injury state completes.")
		quit(1)
		return
	staggered_worker.queue_free()
	if mission.current_resources != 1 or mission.is_finished or worker.worker_state != "to_resource":
		push_error("Worker must deliver its first resource only after PutDown reaches 95% completion.")
		quit(1)
		return
	if _worker_animation(worker) != "Forward01":
		push_error("ResourceWorker must return to Forward01 after the first delivery.")
		quit(1)
		return
	worker.global_position = resource_node.global_position
	worker._physics_process(0.01)
	worker._physics_process(take_up_duration + 0.01)
	if not _worker_has_resource_box(worker):
		push_error("ResourceWorker must recreate the source cube on its second pickup.")
		quit(1)
		return
	if not worker.carrying_resource:
		push_error("Worker second resource pickup did not complete its TakeUp animation state.")
		quit(1)
		return
	worker.global_position = home_node.global_position
	worker._physics_process(0.01)
	worker._physics_process(put_down_duration + 0.01)
	if _worker_has_resource_box(worker):
		push_error("ResourceWorker must remove the carried cube after the final PutDown.")
		quit(1)
		return
	if mission.current_resources != 2 or not mission.is_finished or worker.worker_state != "finished":
		push_error("Worker second PutDown animation did not finish the resource mission.")
		quit(1)
		return
	worker.take_damage(50.0)
	if worker.health != 330.0:
		push_error("Resource worker damage did not use the configured NPC health pool.")
		quit(1)
		return
	print("NPC resource mission checks passed: imported wave thresholds, worker delivery, objective completion, and damage.")
	quit(0)

func _worker_animation(worker: ResourceWorker) -> String:
	var player := worker.find_child("AnimationPlayer", true, false) as AnimationPlayer
	return str(player.current_animation) if player != null else ""


func _worker_has_resource_box(worker: ResourceWorker) -> bool:
	var visual := worker.get_node_or_null("NPCSwatVisual") as Node3D
	return bool(visual.call("has_resource_box")) if visual != null and visual.has_method("has_resource_box") else false


func _worker_animation_length(worker: ResourceWorker, animation_name: StringName) -> float:
	var visual := worker.get_node_or_null("NPCSwatVisual") as Node3D
	if visual != null and visual.has_method("get_source_animation_length"):
		var source_length := float(visual.call("get_source_animation_length", animation_name))
		if source_length > 0.0:
			return source_length
	var player := worker.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player == null:
		return 0.0
	var animation := player.get_animation(animation_name)
	return animation.length if animation != null else 0.0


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
