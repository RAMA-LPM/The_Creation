extends Node

## Automated integration test for Layer 3 — World Creation System + D-001 Pixel-Art Surface Map.

var _failures: Array[String] = []
var _checks: int = 0
var _started: bool = false


func _ready() -> void:
	if _started:
		return
	_started = true
	call_deferred("_detach_and_run")


func _detach_and_run() -> void:
	var tree := get_tree()
	if tree.current_scene == self:
		tree.current_scene = null
	var watchdog := tree.create_timer(25.0)
	watchdog.timeout.connect(_on_watchdog_timeout)
	await _run_tests()


func _on_watchdog_timeout() -> void:
	push_error("FAIL: Layer 3 smoke test timed out after 25s.")
	get_tree().quit(1)


func _assert_true(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("FAIL: " + message)
	else:
		print("PASS: " + message)


func _wait_frames(count: int = 3) -> void:
	for _i in range(count):
		await get_tree().process_frame


func _run_tests() -> void:
	print("=== Layer 3 Smoke Test Start ===")
	ResourceManager.reset_economy(false)
	ResourceManager.add_energy(500.0, "Layer 3 test budget")
	WorldManager.load_starter_worlds()

	# 1. Six Environment presets exist with distinct attributes
	var env_names := EnvironmentPresets.get_environment_names()
	_assert_true(env_names.size() == 6, "Six environments defined.")
	var desert := EnvironmentPresets.get_preset("Desert")
	var ocean := EnvironmentPresets.get_preset("Ocean")
	_assert_true(float(desert["temperature_c"]) > float(ocean["temperature_c"]), "Desert warmer than Ocean.")
	_assert_true(float(ocean["water_level"]) > float(desert["water_level"]), "Ocean has higher water than Desert.")

	# 2. Deterministic SurfaceGenerator across all 6 environments + seed sweep
	for env_name in env_names:
		var m1 := SurfaceGenerator.generate_map(12345, env_name)
		var m2 := SurfaceGenerator.generate_map(12345, env_name)
		var m3 := SurfaceGenerator.generate_map(54321, env_name)
		_assert_true(m1.size() == SurfaceGenerator.MAP_WIDTH * SurfaceGenerator.MAP_HEIGHT, "Map size exact for " + env_name)
		_assert_true(m1 == m2, "Map deterministic for same seed: " + env_name)
		_assert_true(m1 != m3, "Different seed generates distinct map: " + env_name)

	# 3. TileSet loads cleanly with all 16 atlas tiles
	var tileset := load("res://resources/tilesets/world_biome_tileset.tres") as TileSet
	_assert_true(tileset != null, "world_biome_tileset.tres loads cleanly.")
	_assert_true(tileset != null and tileset.tile_size == Vector2i(16, 16), "TileSet tile_size is 16x16.")
	_assert_true(tileset != null and tileset.get_source_count() == 1, "TileSet has atlas source 0.")

	# 4. WorldManager creation, unique IDs, non-overlapping placement & data isolation
	var empty_attempt := WorldManager.create_world("   ", "Desert")
	_assert_true(empty_attempt == null, "Empty world name rejected.")

	var w1 := WorldManager.create_world("Kaelos", "Desert", 777)
	var w2 := WorldManager.create_world("Sylva", "Forest", 888)
	_assert_true(w1 != null and w2 != null, "Worlds created successfully.")
	_assert_true(w1.world_id != w2.world_id, "Created worlds have unique IDs.")
	_assert_true(w1.environment_type == "Desert" and w2.environment_type == "Forest", "Environment types stored accurately.")
	_assert_true(w1.void_position.distance_to(w2.void_position) >= 120.0, "Created planets do not overlap.")

	# Mutating w1 resources must not affect w2
	w1.resources["minerals"] = 999.0
	_assert_true(float(w2.resources["minerals"]) != 999.0, "World resource dicts are independent.")

	# 5. Live GameScene integration: WorldListPanel, CreateWorldPopup, RenameWorldPopup, WorldView TileMapLayer
	_assert_true(SceneManager.go_to_game() == OK, "Navigate to GameScene.")
	await _wait_frames(4)
	var game := get_tree().current_scene
	var void_node: Node2D = game.primordial_void
	var expected_count := WorldManager.get_world_count()
	_assert_true(void_node.get_planet_count() == expected_count, "Void renders all worlds from WorldManager.")
	_assert_true(game.world_list_panel.list_container.get_child_count() == expected_count, "WorldListPanel shows all worlds.")

	# Open CreateWorldPopup and create a Mountain world via UI controls
	game.world_list_panel.create_button.pressed.emit()
	await _wait_frames(2)
	_assert_true(game.create_world_popup.visible, "CreateWorldPopup opens.")
	_assert_true(not void_node.void_camera.input_enabled, "VoidCamera blocked while CreateWorldPopup open.")

	game.create_world_popup.name_input.text = "IgnisPeak"
	game.create_world_popup.env_option.select(3)  # Mountain
	game.create_world_popup.env_option.item_selected.emit(3)
	game.create_world_popup.seed_input.text = "4242"
	game.create_world_popup.create_button.pressed.emit()
	await _wait_frames(3)

	_assert_true(not game.create_world_popup.visible, "CreateWorldPopup closes after creation.")
	_assert_true(void_node.get_planet_count() == expected_count + 1, "New planet spawned live in Void.")
	var selected: WorldData = void_node.get_selected_world()
	_assert_true(selected != null and selected.world_name == "IgnisPeak", "New world auto-selected in Void.")
	_assert_true(selected != null and selected.surface_seed == 4242, "Custom map seed preserved.")

	# Rename world via RenameWorldPopup & verify propagation
	game.world_panel.rename_button.pressed.emit()
	await _wait_frames(2)
	_assert_true(game.rename_world_popup.visible, "RenameWorldPopup opens.")
	game.rename_world_popup.name_input.text = "Ironspire"
	game.rename_world_popup.save_button.pressed.emit()
	await _wait_frames(2)
	_assert_true(not game.rename_world_popup.visible, "RenameWorldPopup closes after save.")
	_assert_true(selected.world_name == "Ironspire", "WorldData renamed.")
	_assert_true(game.world_panel.name_label.text == "Ironspire", "WorldPanel updated after rename.")
	var pnode: Node2D = void_node._planet_nodes[selected.world_id]
	_assert_true(pnode.name_label.text == "Ironspire", "Planet label in Void updated after rename.")

	# Verify layered WorldBox-style pixel map renders inside WorldView
	game.world_panel.enter_button.pressed.emit()
	await _wait_frames(3)
	_assert_true(game.is_in_world_view(), "Entered WorldView for created world.")
	_assert_true(game.world_view.get_rendered_cell_count() == selected.get_map_w() * selected.get_map_h(), "WorldView renders all %dx%d logical cells for %s preset." % [selected.get_map_w(), selected.get_map_h(), selected.map_size_preset])
	_assert_true(game.world_view.title_label.text == "Ironspire", "WorldView title reflects renamed world.")

	# Restore clean starter state for subsequent runs
	WorldManager.load_starter_worlds()

	print("=== Layer 3 Smoke Test Complete: %d checks, %d failures ===" % [_checks, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)
