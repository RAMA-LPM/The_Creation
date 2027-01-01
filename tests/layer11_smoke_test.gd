extends Node

## Automated integration & QA test for Layer 11 — Save/Load, Audio, Settings & Stability.

const TEST_PATH := "user://saves/test_l11.json"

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
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: Layer 11 smoke test timed out after 30s.")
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


func _cleanup_test_files() -> void:
	for p in [TEST_PATH, TEST_PATH + ".bak", TEST_PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _run_tests() -> void:
	print("=== Layer 11 Smoke Test Start ===")
	_cleanup_test_files()

	# 1. Audio bus layout & mute safety check
	_assert_true(AudioServer.get_bus_index("Music") >= 0 and AudioServer.get_bus_index("SFX") >= 0, "Music and SFX audio buses exist.")
	_assert_true(AudioManager.get_music_bus() == &"Music" and AudioManager.get_sfx_bus() == &"SFX", "AudioManager routes players to Music & SFX buses.")
	SettingsManager.apply_values(0, false, true, 0.0, false, 0.0, 0.0, 2)
	_assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")) and AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "Zero volume mutes buses safely instead of -inf dB.")
	SettingsManager.reset_defaults(false)
	_assert_true(is_equal_approx(SettingsManager.music_volume, 0.65) and is_equal_approx(SettingsManager.sfx_volume, 0.8) and SettingsManager.default_speed == 1, "SettingsManager restores new audio & default speed defaults.")

	# 2. Build rich live universe state across layers 3-10
	ResourceManager.reset_economy(false)
	ResourceManager.add_energy(700.0, "L11 rich save test")
	SimulationManager.reset_time()
	SimulationManager.reset_divine_state()
	SimulationManager.set_paused(true)
	SimulationManager.set_speed(4)
	WorldManager.load_starter_worlds()

	var aurelia := WorldManager.get_world("preview_aurelia")
	var thalassa := WorldManager.get_world("preview_thalassa")
	aurelia.world_name = "Prime Aurelia"
	aurelia.map_data = WorldMapData.new()
	aurelia.map_data.generate(aurelia.surface_seed, aurelia.environment_type)
	aurelia.map_data.paint_circle(110, 68, 3, WorldMapData.Terrain.OASIS_WATER)
	var saved_cell := aurelia.map_data.get_terrain(110, 68)

	WorldManager.create_species(aurelia.world_id, "Human", "Human", Color("#e8c49e"), 28)
	WorldManager.create_species(aurelia.world_id, "Elf", "Elf", Color("#80e8c8"), 26)
	SimulationManager.step_manual_ticks(12)
	WorldManager.unlock_civ_path(aurelia.world_id, aurelia.civilizations[0].civ_id, "Magic")
	WorldManager.unlock_civ_path(aurelia.world_id, aurelia.civilizations[1].civ_id, "Technology")
	WorldManager.set_civ_guidance(aurelia.world_id, aurelia.civilizations[0].civ_id, "Research")
	aurelia.civilizations[0].era = 3
	aurelia.civilizations[1].era = 3
	WorldManager.fuse_hybrid_civ(aurelia.world_id, aurelia.civilizations[0].civ_id, aurelia.civilizations[1].civ_id)
	SimulationManager.upgrade_divine_power("rain_bless")
	WorldManager.trigger_disaster(aurelia.world_id, "drought", Vector2i(108, 66))
	WorldManager.connect_worlds(aurelia.world_id, thalassa.world_id, "Trade")
	SimulationManager.step_manual_ticks(2)

	var expected_energy := ResourceManager.primordial_energy
	var expected_ticks := SimulationManager.get_total_ticks()
	var expected_links := WorldManager.world_links.size()
	var expected_civs := aurelia.civilizations.size()
	var expected_dis_rem := int(aurelia.active_disasters[0]["remaining"])
	var expected_dis_cell: Vector2i = aurelia.active_disasters[0]["cell"]

	# Verify starter worlds now carry distinct biome attributes
	var solisara := WorldManager.get_world("preview_solisara")
	var borealis := WorldManager.get_world("preview_borealis")
	_assert_true(
		is_equal_approx(solisara.temperature_c, 40.0)
		and is_equal_approx(borealis.temperature_c, -18.0)
		and is_equal_approx(thalassa.water_level, 95.0),
		"Starter worlds carry distinct biome temperature & water attributes."
	)

	# Save first version (will become .bak), then save second version with changed energy
	_assert_true(SaveManager.save_slot(1, TEST_PATH) == OK, "Saved full galaxy snapshot (v1 -> primary).")
	var raw_json := FileAccess.get_file_as_string(TEST_PATH)
	_assert_true(not raw_json.contains("var_to_str") and not raw_json.contains("Resource("), "Save JSON holds plain data only (no serialized objects).")

	ResourceManager.spend_energy(50.0, "Mutation before second save")
	var second_energy := ResourceManager.primordial_energy
	_assert_true(SaveManager.save_slot(1, TEST_PATH) == OK, "Second save succeeded and rotated previous save to .bak.")

	# Wipe live state, load second save, verify exact restoration
	WorldManager.reset_to_empty()
	ResourceManager.reset_economy(false)
	SimulationManager.reset_divine_state()
	SimulationManager.reset_time()
	_assert_true(SaveManager.load_slot(1, TEST_PATH) == OK, "Loaded galaxy snapshot cleanly.")
	var reloaded_a := WorldManager.get_world("preview_aurelia")
	_assert_true(reloaded_a != null and reloaded_a.world_name == "Prime Aurelia", "Restored custom world name.")
	_assert_true(reloaded_a.map_data != null and reloaded_a.map_data.get_terrain(110, 68) == saved_cell, "Restored sculpted terrain cell pixels via Base64.")
	_assert_true(is_equal_approx(ResourceManager.primordial_energy, second_energy), "Restored exact Primordial Energy balance.")
	_assert_true(SimulationManager.get_total_ticks() == expected_ticks and SimulationManager.get_speed_multiplier() == 4, "Restored exact simulation ticks & speed.")
	_assert_true(SimulationManager.get_divine_level("rain_bless") == 2, "Restored Divine Power upgrade level.")
	_assert_true(reloaded_a.civilizations.size() == expected_civs and reloaded_a.civilizations[2].is_hybrid and reloaded_a.civilizations[2].civ_path == "Magitech", "Restored kingdoms, paths, and Magitech hybrid.")
	_assert_true(reloaded_a.civilizations[0].guidance == "Research", "Restored Divine Guidance.")
	_assert_true(
		reloaded_a.active_disasters.size() == 1
		and String(reloaded_a.active_disasters[0]["kind"]) == "drought"
		and String(reloaded_a.active_disasters[0]["label"]) == "Drought"
		and int(reloaded_a.active_disasters[0]["remaining"]) == expected_dis_rem
		and reloaded_a.active_disasters[0]["cell"] == expected_dis_cell,
		"Restored active disaster remaining duration, label, and target cell."
	)
	_assert_true(WorldManager.world_links.size() == expected_links, "Restored interworld portal link.")

	# 3. Corruption fallback test (.bak)
	var cf := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	cf.store_string("{\"version\": 1, \"broken")
	cf.close()
	_assert_true(SaveManager.load_slot(1, TEST_PATH) == OK and is_equal_approx(ResourceManager.primordial_energy, expected_energy), "Truncated primary save fell back cleanly to .bak backup.")

	# 4. Newer version refusal test
	var nf := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	nf.store_string(JSON.stringify({"version": 99, "simulation": {}, "economy": {}, "worlds": []}))
	nf.close()
	ResourceManager.add_energy(10.0, "Marker before newer-version check")
	var marker_e := ResourceManager.primordial_energy
	var ref_err := SaveManager.load_slot(1, TEST_PATH)
	_assert_true(ref_err == ERR_FILE_UNRECOGNIZED and is_equal_approx(ResourceManager.primordial_energy, marker_e), "Refused newer save version (v99) without mutating live state.")
	_cleanup_test_files()

	# 5. Long-session stability QA (60 ticks across all 4 worlds)
	var stable := true
	SimulationManager.step_manual_ticks(60)
	if is_nan(ResourceManager.primordial_energy) or is_inf(ResourceManager.primordial_energy) or ResourceManager.primordial_energy > ResourceManager.MAX_ENERGY + 0.01:
		stable = false
	for w in WorldManager.get_all_worlds():
		if w.population < 0:
			stable = false
		for k in ResourceManager.RESOURCE_KEYS:
			var rv := float(w.resources.get(k, 0.0))
			if is_nan(rv) or is_inf(rv) or rv < 0.0:
				stable = false
	_assert_true(stable, "Long-session QA (60 ticks, 4 worlds + hybrid + portals) remained finite & bounded.")

	# 6. UI integration: SaveLoadPopup + SettingsScene + MainMenu Continue
	_assert_true(SceneManager.go_to_game() == OK, "Navigate to GameScene.")
	await _wait_frames(4)
	var game: Node = get_tree().current_scene
	game.save_load_top_button.pressed.emit()
	await _wait_frames(2)
	_assert_true(game.save_load_popup.visible and game.save_load_popup.slot_list.get_child_count() == 4, "SaveLoadPopup opens with Autosave + Slots 1..3.")
	game.save_load_popup.hide_popup()

	_assert_true(SceneManager.go_to_settings() == OK, "Navigate to SettingsScene.")
	await _wait_frames(3)
	var set_scene: Node = get_tree().current_scene
	_assert_true(set_scene.music_slider != null and set_scene.sfx_slider != null and set_scene.default_speed_option != null, "SettingsScene exposes Music, SFX, and Default Speed controls.")

	# Reset defaults cleanly for subsequent tests
	WorldManager.load_starter_worlds()
	ResourceManager.reset_economy(false)
	SimulationManager.reset_divine_state()
	SimulationManager.reset_time()
	SettingsManager.reset_defaults(false)

	print("=== Layer 11 Smoke Test Complete: %d checks, %d failures ===" % [_checks, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)
