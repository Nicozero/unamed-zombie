extends SceneTree

const PickupDropManagerScript = preload("res://scripts/pickup_drop_manager.gd")
const WorldPickupScript = preload("res://scripts/world_pickup.gd")
const GameScript = preload("res://scripts/game.gd")
const PlayerScript = preload("res://scripts/player.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var manager = PickupDropManagerScript.new()
	if not is_equal_approx(float(manager.get_drop_chances(false).hp), 0.5) or not is_equal_approx(float(manager.get_drop_chances(false).bullet), 0.75):
		push_error("Enemy HP and bullet pickup chances must match the Unity PickupDropManager defaults.")
		quit(1)
		return
	if not is_equal_approx(float(manager.get_drop_chances(true).bullet), 0.375) or not is_equal_approx(float(manager.get_drop_chances(true).crystal), 1.0) or not is_equal_approx(float(manager.get_drop_chances(true).gold), 1.25):
		push_error("Endless pickup chances must preserve the source bullet reduction and crystal/gold defaults.")
		quit(1)
		return
	var source_mesh_paths := [
		"res://assets/unity_import/Assets/Mesh/weapon_medicine.obj",
		"res://assets/unity_import/Assets/Mesh/Ammo_Large.obj",
		"res://assets/unity_import/Assets/Mesh/money.obj",
		"res://assets/unity_import/Assets/Mesh/crystal.obj",
	]
	for mesh_path in source_mesh_paths:
		var imported_mesh := load(mesh_path) as Mesh
		if imported_mesh == null or imported_mesh.get_surface_count() <= 0:
			push_error("Converted Unity pickup mesh must import as a non-empty Godot Mesh: %s" % mesh_path)
			quit(1)
			return
	manager.hp_drop_chance = 100.0
	manager.bullet_drop_chance = 200.0
	manager.crystal_drop_chance = 100.0
	manager.gold_drop_chance = 100.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261220
	var normal_drops := manager.roll_drops(false, rng)
	var endless_drops := manager.roll_drops(true, rng)
	if normal_drops.size() != 2 or endless_drops.size() != 4:
		push_error("A forced-success roll must create HP/bullet drops normally and all four item types in Endless.")
		quit(1)
		return
	var game = GameScript.new()
	var reward_player = PlayerScript.new()
	reward_player.max_health = 100.0
	reward_player.health = 25.0
	reward_player.reserve_ammo = 20
	game.player = reward_player
	game._apply_pickup_reward("hp", 0)
	if not is_equal_approx(reward_player.health, 100.0):
		push_error("HP pickup must recover the source two-times-max-HP amount, clamped to max health.")
		quit(1)
		return
	game._apply_pickup_reward("bullet", 30)
	if reward_player.reserve_ammo != 50:
		push_error("Bullet pickup must add its configured package amount to reserve ammunition.")
		quit(1)
		return
	game._apply_pickup_reward("gold", 2500)
	game._apply_pickup_reward("crystal", 1)
	if game.cash != 2500 or game.crystals != 1:
		push_error("Gold and crystal pickups must update the saved cash and crystal balances.")
		quit(1)
		return
	reward_player.free()
	game.free()
	var player_dummy := Node3D.new()
	player_dummy.add_to_group("player")
	root.add_child(player_dummy)
	var pickup = WorldPickupScript.new()
	pickup.setup("gold", 2500)
	root.add_child(pickup)
	var collected: Array = []
	pickup.collected.connect(func(type_name: String, value: int): collected.append({"type": type_name, "value": value}))
	pickup.call("_on_body_entered", player_dummy)
	if collected.size() != 1 or str(collected[0].type) != "gold" or int(collected[0].value) != 2500 or not pickup.is_queued_for_deletion():
		push_error("World pickups must emit their item payload exactly once and remove themselves after player collection.")
		quit(1)
		return
	pickup.call("_on_body_entered", player_dummy)
	if collected.size() != 1:
		push_error("A collected pickup must not emit a second collection event.")
		quit(1)
		return
	print("Pickup drop checks passed: Unity chance defaults, Endless rates, item rolls, and one-shot player collection.")
	quit(0)
