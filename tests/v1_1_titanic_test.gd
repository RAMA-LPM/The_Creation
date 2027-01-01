extends Node

## Automated verification test for v1.1.0 — Titanic Worlds:
## Dynamic map sizes (Classic..Titanic), FastLZ compression, legacy v1 save compatibility,
## renderer/minimap textures, CreateWorldPopup size picker, fit-zoom & minimap camera jump,
## viewport culling, and Titanic performance benchmarks.

const TEST_V2_PATH := "user://saves/test_v1_1_titanic.json"
const TEST_V1_PATH := "user://saves/test_v1_1_legacy_v1.json"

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
	var watchdog := tree.create_timer(45.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: v1.1.0 Titanic test timed out after 45s.")
		tree.quit(1)
	)
	await _run_tests()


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


func _cleanup() -> void:
	for base in [TEST_V2_PATH, TEST_V1_PATH]:
		for p in [base, base + ".bak", base + ".tmp"]:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _run_tests() -> void:
	print("=== v1.1.0 Titanic Worlds Test Start ===")
	_cleanup()
	ResourceManager.reset_economy(false)
	ResourceManager.add_energy(500.0, "v1.1 test budget")
	SimulationManager.reset_time()
	SimulationManager.set_paused(true)
	WorldManager.load_starter_worlds()

	# 1. All 4 map size presets generate deterministically with exact cell counts
	for preset_name in WorldMapData.SIZE_ORDER:
		var dims := WorldMapData.get_size_dims(preset_name)
		var t0 := Time.get_ticks_msec()
		var md := WorldMapData.new()
		md.generate(4242, "Grassland", preset_name)
		var gen_ms := Time.get_ticks_msec() - t0
		_assert_true(md.map_w == dims.x and md.map_h == dims.y, "Size %s dimensions exact (%dx%d)." % [preset_name, dims.x, dims.y])
		_assert_true(md.terrain.size() == dims.x * dims.y, "Size %s terrain array exact (%d cells)." % [preset_name, dims.x * dims.y])
		print("BENCH: %s generate() = %d ms" % [preset_name, gen_ms])

		if preset_name == "Titanic":
			var md2 := WorldMapData.new()
			md2.generate(4242, "Grassland", "Titanic")
			_assert_true(md.terrain == md2.terrain, "Titanic 512x320 generation is deterministic.")

			var r := WorldMapRenderer.new()
			var rt0 := Time.get_ticks_msec()
			r.render_all(md)
			var ren_ms := Time.get_ticks_msec() - rt0
			print("BENCH: Titanic render_all() = %d ms" % ren_ms)
			_assert_true(r.terrain_image.get_width() == 2048 and r.terrain_image.get_height() == 1280, "Titanic art canvas is 2048x1280 RGBA8.")
			_assert_true(r.minimap_image.get_width() == 512 and r.minimap_image.get_height() == 320, "Titanic minimap image is 512x320.")

			var dt0 := Time.get_ticks_msec()
			var paint_res := md.paint_circle(256, 160, 9, WorldMapData.Terrain.MOUNTAIN)
			r.render_dirty_rect(md, paint_res["dirty"])
			var dirty_ms := Time.get_ticks_msec() - dt0
			print("BENCH: Titanic paint+dirty = %d ms" % dirty_ms)
			_assert_true(int(paint_res["changed"]) > 0 and md.get_terrain(256, 160) == WorldMapData.Terrain.MOUNTAIN, "Titanic brush sculpt updates center cell cleanly.")

	# 2. FastLZ compressed v2 save/load round-trip on Titanic world
	var titanic_w := WorldManager.create_world("Atlas", "Grassland", 88123, ["Human", "Elf"], "Titanic")
	_assert_true(titanic_w != null and titanic_w.map_size_preset == "Titanic", "Created Titanic world with starter races.")
	titanic_w.map_data = WorldMapData.new()
	titanic_w.map_data.generate(titanic_w.surface_seed, titanic_w.environment_type, "Titanic")
	titanic_w.map_data.paint_circle(380, 220, 6, WorldMapData.Terrain.OASIS_WATER)
	var saved_oasis := titanic_w.map_data.get_terrain(380, 220)
	_assert_true(SaveManager.save_slot(1, TEST_V2_PATH) == OK, "Saved Titanic v2 compressed snapshot.")
	var v2_bytes := FileAccess.get_file_as_string(TEST_V2_PATH).length()
	print("BENCH: Titanic save JSON size = %.1f KB" % (float(v2_bytes) / 1024.0))
	_assert_true(v2_bytes < 450000, "Compressed Titanic save stays lean (<450 KB JSON).")

	WorldManager.reset_to_empty()
	_assert_true(SaveManager.load_slot(1, TEST_V2_PATH) == OK, "Loaded Titanic v2 compressed snapshot.")
	var loaded_atlas := WorldManager.get_world(titanic_w.world_id)
	_assert_true(loaded_atlas != null and loaded_atlas.map_size_preset == "Titanic", "Titanic preset restored.")
	_assert_true(loaded_atlas.map_data != null and loaded_atlas.map_data.map_w == 512 and loaded_atlas.map_data.map_h == 320, "Titanic map dimensions restored (512x320).")
	_assert_true(loaded_atlas.map_data.get_terrain(380, 220) == saved_oasis, "Titanic sculpted cell restored accurately after FastLZ round-trip.")

	# 3. Legacy uncompressed v1 save (224x136) backward compatibility check
	var legacy_md := WorldMapData.new()
	legacy_md.generate(1234, "Desert", "Classic")
	var legacy_payload := {
		"version": 1,
		"simulation": {"total_ticks": 5, "is_paused": true, "speed_multiplier": 1},
		"economy": {"primordial_energy": 180.0, "total_income": 250.0, "total_expense": 70.0, "last_energy_delta": 0.0, "energy_history": []},
		"divine": {"levels": {}, "log": []},
		"worlds": [{
			"world_id": "legacy_01",
			"world_name": "Old Sands",
			"environment_type": "Desert",
			"surface_seed": "1234",
			"map_data": {
				"terrain_b64": Marshalls.raw_to_base64(legacy_md.terrain),
				"height_b64": Marshalls.raw_to_base64(legacy_md.height),
				"moisture_b64": Marshalls.raw_to_base64(legacy_md.moisture),
				"props_b64": Marshalls.raw_to_base64(legacy_md.props),
				"edit_count": 3,
			},
		}],
		"world_links": [],
		"network_log": [],
	}
	var lf := FileAccess.open(TEST_V1_PATH, FileAccess.WRITE)
	lf.store_string(JSON.stringify(legacy_payload))
	lf.close()
	_assert_true(SaveManager.load_slot(1, TEST_V1_PATH) == OK, "Legacy uncompressed v1 save loads cleanly in v2.")
	var old_w := WorldManager.get_world("legacy_01")
	_assert_true(old_w != null and old_w.map_data != null and old_w.map_data.map_w == 224 and old_w.map_data.map_h == 136, "Legacy v1 world defaults to 224x136 Classic.")

	# 4. Population & settlement caps scale with world size
	var c_world := WorldData.new()
	c_world.map_size_preset = "Classic"
	var t_world := WorldData.new()
	t_world.map_size_preset = "Titanic"
	_assert_true(PopulationSystem.get_world_carrying_capacity(t_world) > PopulationSystem.get_world_carrying_capacity(c_world) * 2, "Titanic carrying capacity > 2x Classic.")
	_assert_true(t_world.get_max_settlements() == 12 and c_world.get_max_settlements() == 5, "Settlement cap scales 5 (Classic) -> 12 (Titanic).")

	# 5. UI Integration: CreateWorldPopup size picker + WorldView fit-zoom & interactive minimap
	ResourceManager.reset_economy(false)
	ResourceManager.add_energy(300.0, "UI Titanic test")
	WorldManager.load_starter_worlds()
	_assert_true(SceneManager.go_to_game() == OK, "Navigate to GameScene.")
	await _wait_frames(4)
	var game: Node = get_tree().current_scene
	game._on_open_create_world()
	await _wait_frames(2)

	var popup: Control = game.create_world_popup
	_assert_true(popup.size_option.item_count == 4, "CreateWorldPopup SizeOption lists all 4 presets.")
	_assert_true(popup.get_selected_size_preset() == "Standard", "CreateWorldPopup defaults to Standard (320x200).")
	popup.select_size_preset("Titanic")
	await _wait_frames(1)
	_assert_true(popup.cost_label.text.contains("Size: 20 E"), "Cost preview displays +20 E for Titanic.")
	popup.name_input.text = "Gigantis"
	popup.toggle_starter_race("Human")
	popup.toggle_starter_race("Orc")
	popup.create_button.pressed.emit()
	await _wait_frames(3)

	var gworld: WorldData = game.primordial_void.get_selected_world()
	_assert_true(gworld != null and gworld.map_size_preset == "Titanic", "Popup created Titanic world.")
	game.enter_world_view(gworld)
	await _wait_frames(5)

	var wv: Control = game.world_view
	_assert_true(wv.get_rendered_cell_count() == 512 * 320, "WorldView renders all 163,840 Titanic cells.")
	_assert_true(wv.size_value.text == "512×320", "InfoCard Size readout shows 512×320.")
	_assert_true(wv.minimap_panel != null and wv.minimap_panel.visible, "Minimap automatically visible on Titanic world.")
	_assert_true(wv._map_zoom < 0.6, "Reset fit-zoom frames entire Titanic continent (%.2fx)." % wv._map_zoom)

	# Zoom in to 200% and jump camera via minimap helper
	wv._step_zoom(2)  # index 0=fit, 1=1.0, 2=2.0
	await _wait_frames(2)
	_assert_true(is_equal_approx(wv._map_zoom, 2.0), "Zoom steps cleanly to 200% integer pixel scale.")
	wv.jump_camera_to_cell(Vector2i(420, 260))
	await _wait_frames(2)
	var pan_after_jump: Vector2 = wv._map_pan
	_assert_true(pan_after_jump.x < -100.0 and pan_after_jump.y < -100.0, "Minimap jump centers camera onto SE continent region.")

	_cleanup()
	WorldManager.load_starter_worlds()
	ResourceManager.reset_economy(false)
	SimulationManager.reset_time()

	print("=== v1.1.0 Titanic Worlds Test Complete: %d checks, %d failures ===" % [_checks, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)
