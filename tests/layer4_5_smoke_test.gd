extends Node

## Automated smoke test for Layer 4.5 — Layered WorldBox-style Pixel Map & Terrain Brush.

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
	var watchdog := tree.create_timer(30.0)
	watchdog.timeout.connect(_on_watchdog_timeout)
	await _run_tests()


func _on_watchdog_timeout() -> void:
	push_error("FAIL: Layer 4.5 smoke test timed out after 30s.")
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
	print("=== Layer 4.5 Smoke Test Start ===")
	ResourceManager.reset_economy(false)
	SimulationManager.reset_time()
	SimulationManager.set_paused(true)
	WorldManager.load_starter_worlds()

	# 1. Determinism & bounds across all 6 environments
	for env_name in EnvironmentPresets.get_environment_names():
		var m1 := WorldMapData.new()
		m1.generate(55123, env_name)
		var m2 := WorldMapData.new()
		m2.generate(55123, env_name)
		var m3 := WorldMapData.new()
		m3.generate(88991, env_name)
		_assert_true(m1.terrain.size() == WorldMapData.MAP_W * WorldMapData.MAP_H, "Map size 224x136 for " + env_name)
		_assert_true(m1.terrain == m2.terrain, "Layered map deterministic for " + env_name)
		_assert_true(m1.terrain != m3.terrain, "Different seed yields distinct map for " + env_name)

	# 2. Renderer creates 896x544 RGBA8 images for terrain, foam, and props (CELL_PX=4)
	var test_map := WorldMapData.new()
	test_map.generate(1041, "Grassland")
	var renderer := WorldMapRenderer.new()
	renderer.render_all(test_map)
	_assert_true(renderer.terrain_image.get_width() == WorldMapData.ART_W and renderer.terrain_image.get_height() == WorldMapData.ART_H, "Terrain image matches ART_W x ART_H (896x544).")
	_assert_true(renderer.foam_image_a.get_width() == WorldMapData.ART_W and renderer.foam_image_b.get_width() == WorldMapData.ART_W, "Two coastal foam frames generated.")
	_assert_true(renderer.props_image.get_width() == WorldMapData.ART_W and renderer.props_image.get_height() == WorldMapData.ART_H, "Props layer image matches ART_W x ART_H (896x544).")

	# 3. Brush painting modifies cells, updates dirty rect, and refreshes props
	var paint_res := test_map.paint_circle(112, 68, 5, WorldMapData.Terrain.MOUNTAIN)
	_assert_true(int(paint_res["changed"]) > 0, "Brush paint modifies terrain cells.")
	_assert_true(test_map.get_terrain(112, 68) == WorldMapData.Terrain.MOUNTAIN, "Painted center cell is Mountain.")
	renderer.render_dirty_rect(test_map, paint_res["dirty"])
	_assert_true(renderer.terrain_texture != null, "Dirty-rect texture update succeeds.")

	# 4. In-game WorldView integration & Primordial Energy gating
	_assert_true(SceneManager.go_to_game() == OK, "Navigate to GameScene.")
	await _wait_frames(4)
	var game := get_tree().current_scene
	var aurelia := WorldManager.get_world("preview_aurelia")
	game.enter_world_view(aurelia)
	await _wait_frames(4)

	_assert_true(game.world_view.get_rendered_cell_count() == WorldMapData.MAP_W * WorldMapData.MAP_H, "WorldView renders 224x136 cells.")
	var start_energy := ResourceManager.primordial_energy
	game.world_view.select_brush_tool(WorldMapData.Terrain.FOREST_FLOOR)
	game.world_view.set_brush_size(1)  # Medium = 2 E
	var painted_ok: bool = game.world_view.apply_brush_at_cell(10, 10)  # Ocean -> Forest
	_assert_true(painted_ok, "Terrain brush paints when energy sufficient.")
	_assert_true(is_equal_approx(ResourceManager.primordial_energy, start_energy - 2.0), "Brush stroke deducts exact energy (2 E).")

	# Drain energy completely and verify brush blocks cleanly
	ResourceManager.spend_energy(ResourceManager.primordial_energy, "Drain for L4.5 gate test")
	var blocked: bool = game.world_view.apply_brush_at_cell(20, 20)
	_assert_true(not blocked, "Terrain brush blocked when energy is 0.")
	_assert_true(aurelia.map_data.get_terrain(20, 20) != WorldMapData.Terrain.FOREST_FLOOR, "Blocked brush does not alter map.")

	# Verify terrain edits persist after returning to Void and re-entering World View
	game.return_to_void()
	await _wait_frames(2)
	game.enter_world_view(aurelia)
	await _wait_frames(2)
	_assert_true(aurelia.map_data.get_terrain(10, 10) == WorldMapData.Terrain.FOREST_FLOOR, "Terrain edit persists across Void round-trip.")

	# Restore clean starter state
	WorldManager.load_starter_worlds()
	ResourceManager.reset_economy(false)

	print("=== Layer 4.5 Smoke Test Complete: %d checks, %d failures ===" % [_checks, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)
