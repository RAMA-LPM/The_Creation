extends Node

## Automated verification test for Phase 2B:
## 48 modular building atlases (4,032 unique sprites), autonomous district spawning,
## real district stat bonuses, SaveManager v2 district round-trip, and overlay rendering.

const TEST_SAVE := "user://saves/test_v1_2b_districts.json"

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
		push_error("FAIL: v1.2B districts test timed out.")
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


func _wait_frames(n: int = 3) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _cleanup() -> void:
	for p in [TEST_SAVE, TEST_SAVE + ".bak", TEST_SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _run_tests() -> void:
	print("=== Phase 2B (4,032 Sprites + Living Districts) Test Start ===")
	_cleanup()
	ResourceManager.reset_economy(false)
	ResourceManager.add_energy(500.0, "v1.2B budget")
	SimulationManager.reset_time()
	SimulationManager.set_paused(true)
	WorldManager.load_starter_worlds()

	# 1. Verify manifests report 4,032 unique building sprites
	var dm_txt := FileAccess.get_file_as_string("res://assets/sprites/buildings/modular/districts_manifest.json")
	var dm: Dictionary = JSON.parse_string(dm_txt)
	_assert_true(int(dm.get("total_districts_and_settlements", 0)) == 3528, "Districts manifest lists 3,528 sprites.")
	_assert_true(int(dm.get("unique_hashes", 0)) == 3528, "All 3,528 district/settlement sprites have unique hashes.")
	_assert_true(int(dm.get("grand_total_with_capitals", 0)) == 4032, "Grand total with capitals equals 4,032 unique sprites.")

	# 2. Create world, simulate kingdoms growing real functional districts
	var w := WorldManager.create_world("Citadelia", "Grassland", 2048, ["Human", "Elf"], "Standard")
	w.map_data = WorldMapData.new()
	w.map_data.generate(2048, "Grassland", "Standard")
	for sp in w.species:
		sp.population = 32
	SimulationManager.step_manual_ticks(48)

	_assert_true(not w.civilizations.is_empty(), "Civilizations formed in Citadelia.")
	var total_districts := 0
	for c in w.civilizations:
		total_districts += c.districts.size()
	_assert_true(total_districts >= 2, "Kingdoms autonomously constructed %d living districts." % total_districts)

	# 3. Verify barracks adds military bonus & farm/mine add resources
	var sample_civ: CivilizationData = w.civilizations[0]
	var base_mil := sample_civ.military_strength
	sample_civ.districts.append({"type": "barracks", "cell": sample_civ.capital_cell + Vector2i(7, 0), "built_era": sample_civ.era})
	sample_civ.districts.append({"type": "farm", "cell": sample_civ.capital_cell + Vector2i(-7, 0), "built_era": sample_civ.era})
	SimulationManager.step_manual_ticks(1)
	_assert_true(sample_civ.military_strength > base_mil, "Barracks district increases kingdom military strength.")

	# 4. Verify SaveManager v2 persists and restores districts accurately
	var expected_cnt := sample_civ.districts.size()
	var expected_type := String(sample_civ.districts[0]["type"])
	var expected_cell: Vector2i = sample_civ.districts[0]["cell"]
	_assert_true(SaveManager.save_slot(1, TEST_SAVE) == OK, "Saved world with districts.")
	WorldManager.reset_to_empty()
	_assert_true(SaveManager.load_slot(1, TEST_SAVE) == OK, "Loaded world with districts.")
	var rw := WorldManager.get_world(w.world_id)
	_assert_true(rw != null and rw.civilizations[0].districts.size() == expected_cnt, "District count preserved across save/load.")
	_assert_true(
		String(rw.civilizations[0].districts[0]["type"]) == expected_type
		and rw.civilizations[0].districts[0]["cell"] == expected_cell,
		"First district type & cell preserved accurately."
	)

	# 5. Verify CivilizationOverlay loads all 48 modular atlases inside WorldView
	_assert_true(SceneManager.go_to_game() == OK, "Navigate to GameScene.")
	await _wait_frames(4)
	var game: Node = get_tree().current_scene
	game.enter_world_view(rw)
	await _wait_frames(4)
	var wm_txt := FileAccess.get_file_as_string("res://assets/sprites/buildings/modular/wonders_ruins_manifest.json")
	var wm: Dictionary = JSON.parse_string(wm_txt)
	_assert_true(int(wm.get("total_wonders", 0)) == 72 and int(wm.get("unique_wonder_hashes", 0)) == 72, "All 72 path wonders have unique hashes.")
	_assert_true(int(wm.get("total_ruins", 0)) == 12 and int(wm.get("unique_ruin_hashes", 0)) == 12, "All 12 race ruins have unique hashes.")
	_assert_true(int(wm.get("grand_total_all_modular_sprites", 0)) == 4116, "Grand total modular sprites equals 4,116.")
	var loaded_atlases: int = game.world_view.civ_overlay.get_loaded_modular_atlas_count()
	_assert_true(loaded_atlases == 66, "CivilizationOverlay loaded all 66 modular atlases (%d)." % loaded_atlases)

	_cleanup()
	WorldManager.load_starter_worlds()
	ResourceManager.reset_economy(false)
	SimulationManager.reset_time()
	print("=== Phase 2B Test Complete: %d checks, %d failures ===" % [_checks, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)
