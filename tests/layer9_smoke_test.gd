extends Node

## Automated integration test for Layer 9 — Multiple Civilizations & Hybrid Civilizations.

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
		push_error("FAIL: Layer 9 smoke test timed out after 30s.")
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


func _run_tests() -> void:
	print("=== Layer 9 Smoke Test Start ===")
	ResourceManager.reset_economy(false)
	ResourceManager.add_energy(800.0, "Layer 9 test budget")
	SimulationManager.reset_time()
	SimulationManager.reset_divine_state()
	SimulationManager.set_paused(true)
	WorldManager.load_starter_worlds()

	# 1. Definitions check
	_assert_true(CivPathSystem.BASE_PATH_ORDER.size() == 6, "Six base civilization paths configured.")
	_assert_true(CivPathSystem.HYBRID_RECIPES.size() == 5, "Five official hybrid recipes configured.")
	_assert_true(CivPathSystem.find_hybrid_result("Magic", "Technology") == "Magitech", "Magic + Technology -> Magitech.")
	_assert_true(CivPathSystem.find_hybrid_result("Biology", "Cultivation") == "Spiritual Evolution", "Reversed recipe Biology + Cultivation -> Spiritual Evolution.")
	_assert_true(CivPathSystem.get_pinnacle_title("Magic") == "God of Magic", "Magic Era 7 pinnacle title is God of Magic.")
	_assert_true(CivPathSystem.get_pinnacle_title("Biology") == "Apex Bio-Monster", "Biology Era 7 pinnacle title is Apex Bio-Monster.")

	var aurelia := WorldManager.get_world("preview_aurelia")
	aurelia.map_data = WorldMapData.new()
	aurelia.map_data.generate(aurelia.surface_seed, aurelia.environment_type)

	var sp_h := WorldManager.create_species(aurelia.world_id, "Human", "Human", Color("#e8c49e"), 28)
	var sp_e := WorldManager.create_species(aurelia.world_id, "Elf", "Elf", Color("#80e8c8"), 28)
	var sp_o := WorldManager.create_species(aurelia.world_id, "Orc", "Orc", Color("#8cb860"), 28)
	for sp in [sp_h, sp_e, sp_o]:
		sp.intelligence = 35.0
		sp.strength = 30.0
		sp.health = 70.0
	aurelia.resources["food"] = 450.0
	aurelia.resources["minerals"] = 250.0
	CivilizationSystem.process_world_tick(aurelia, 1)
	_assert_true(aurelia.civilizations.size() == 3, "Three kingdoms founded on Aurelia.")

	var civ_magic: CivilizationData = aurelia.civilizations[0]
	var civ_tech: CivilizationData = aurelia.civilizations[1]
	var civ_martial: CivilizationData = aurelia.civilizations[2]

	# 2. Awakening base paths & energy enforcement
	var e_before := ResourceManager.primordial_energy
	_assert_true(WorldManager.unlock_civ_path(aurelia.world_id, civ_magic.civ_id, "Magic"), "Awakened Magic path.")
	_assert_true(is_equal_approx(ResourceManager.primordial_energy, e_before - CivPathSystem.PATH_UNLOCK_COST), "Path unlock deducted exact energy cost.")
	_assert_true(not WorldManager.unlock_civ_path(aurelia.world_id, civ_magic.civ_id, "Technology"), "Cannot overwrite already-awakened path.")
	_assert_true(WorldManager.unlock_civ_path(aurelia.world_id, civ_tech.civ_id, "Technology"), "Awakened Technology path.")
	_assert_true(WorldManager.unlock_civ_path(aurelia.world_id, civ_martial.civ_id, "Martial Arts"), "Awakened Martial Arts path.")

	# 3. Verify distinct gameplay mechanics across Magic / Technology / Martial Arts
	for c in [civ_magic, civ_tech, civ_martial]:
		c.knowledge = 0.0
		c.technology = 0.0
		c.stability = 80.0
	CivilizationSystem.process_world_tick(aurelia, 2)
	_assert_true(civ_magic.knowledge > civ_martial.knowledge * 1.35, "Magic path boosts Knowledge significantly above Martial Arts.")
	_assert_true(civ_tech.technology > civ_martial.technology * 1.35, "Technology path boosts Tech significantly above Martial Arts.")
	_assert_true(civ_martial.military_strength > civ_magic.military_strength * 1.25, "Martial Arts boosts Military significantly above Magic.")

	# 4. Hybrid prerequisites & fusion preserving source kingdoms untouched
	var fail_era1 := WorldManager.fuse_hybrid_civ(aurelia.world_id, civ_magic.civ_id, civ_tech.civ_id)
	_assert_true(fail_era1 == null, "Hybrid fusion blocked while kingdoms are still Era 1.")

	civ_magic.era = 2
	civ_tech.era = 3
	var orig_magic_path := civ_magic.civ_path
	var orig_tech_path := civ_tech.civ_path
	var orig_magic_pop := civ_magic.population
	var orig_tech_pop := civ_tech.population
	var hybrid := WorldManager.fuse_hybrid_civ(aurelia.world_id, civ_magic.civ_id, civ_tech.civ_id)
	_assert_true(hybrid != null and hybrid.is_hybrid and hybrid.civ_path == "Magitech", "Fused Magic + Technology into NEW Magitech hybrid.")
	var dup_hybrid := WorldManager.fuse_hybrid_civ(aurelia.world_id, civ_magic.civ_id, civ_tech.civ_id)
	_assert_true(dup_hybrid == null, "Duplicate hybrid fusion from same recipe blocked at engine level.")
	_assert_true(hybrid.era == 3, "Hybrid inherits max parent era (Era 3).")
	_assert_true(
		not civ_magic.collapsed and not civ_tech.collapsed
		and civ_magic.civ_path == orig_magic_path and civ_tech.civ_path == orig_tech_path
		and civ_magic.population == orig_magic_pop and civ_tech.population == orig_tech_pop,
		"Source kingdoms remained completely intact after Hybrid fusion."
	)
	_assert_true(aurelia.civilizations.size() == 4, "World now holds 4 kingdoms (3 originals + 1 hybrid).")

	hybrid.era = 7
	_assert_true(hybrid.get_era_pinnacle_note() == "Arcane Star-Engine", "Magitech Era 7 pinnacle title is Arcane Star-Engine.")

	# Hybrid survives if only ONE parent species dies
	sp_h.population = 0
	CivilizationSystem.process_world_tick(aurelia, 4)
	_assert_true(civ_magic.collapsed and not hybrid.collapsed, "Magitech survives when one parent remains alive.")

	# 5. Biology path boosts evolution progress & heals health
	var sp_d := WorldManager.create_species(aurelia.world_id, "Dwarf", "Dwarf", Color("#c89862"), 24)
	sp_d.health = 60.0
	sp_d.evolution_progress = 0.0
	CivilizationSystem.process_world_tick(aurelia, 5)
	var civ_bio: CivilizationData = aurelia.civilizations[4]
	_assert_true(WorldManager.unlock_civ_path(aurelia.world_id, civ_bio.civ_id, "Biology"), "Awakened Biology path.")
	CivilizationSystem.process_world_tick(aurelia, 6)
	_assert_true(sp_d.evolution_progress >= 6.0 and sp_d.health > 60.0, "Biology path grants evolution progress & health regeneration.")

	# 6. Energy gating on path unlock & hybrid fusion
	var sp_dr := WorldManager.create_species(aurelia.world_id, "Human", "Human", Color("#e8c49e"), 20)
	sp_dr.intelligence = 30.0
	CivilizationSystem.process_world_tick(aurelia, 7)
	var civ_broke: CivilizationData = aurelia.civilizations[5]
	ResourceManager.spend_energy(ResourceManager.primordial_energy, "Drain for L9 gate test")
	_assert_true(not WorldManager.unlock_civ_path(aurelia.world_id, civ_broke.civ_id, "Steampunk"), "Path awakening blocked when energy insufficient.")

	# 7. Live GameScene UI integration (Hybrids tab, AwakenPathButton, Fuse_Magitech button)
	ResourceManager.reset_economy(false)
	ResourceManager.add_energy(500.0, "L9 UI test budget")
	SimulationManager.reset_time()
	WorldManager.load_starter_worlds()
	aurelia = WorldManager.get_world("preview_aurelia")
	_assert_true(SceneManager.go_to_game() == OK, "Navigate to GameScene.")
	await _wait_frames(4)
	var game: Node = get_tree().current_scene
	game.enter_world_view(aurelia)
	await _wait_frames(3)

	WorldManager.create_species(aurelia.world_id, "Human", "Human", Color("#e8c49e"), 26)
	WorldManager.create_species(aurelia.world_id, "Elf", "Elf", Color("#80e8c8"), 26)
	aurelia.resources["food"] = 400.0
	aurelia.resources["minerals"] = 200.0
	SimulationManager.step_manual_ticks(12)
	game.world_view.update_world_labels(aurelia)
	await _wait_frames(2)

	WorldManager.unlock_civ_path(aurelia.world_id, aurelia.civilizations[0].civ_id, "Magic")
	WorldManager.unlock_civ_path(aurelia.world_id, aurelia.civilizations[1].civ_id, "Technology")

	game.world_view.civs_button.pressed.emit()
	await _wait_frames(2)
	game.civ_info_popup.set_tab(game.civ_info_popup.Tab.HYBRIDS)
	await _wait_frames(2)
	var fuse_btn: Button = game.civ_info_popup.hybrids_list.find_child("Fuse_Magitech", true, false)
	_assert_true(fuse_btn != null and not fuse_btn.disabled, "Hybrids tab enables Fuse_Magitech when Era 2+ Magic & Technology kingdoms exist.")
	fuse_btn.pressed.emit()
	await _wait_frames(2)
	_assert_true(aurelia.civilizations.size() == 3 and aurelia.civilizations[2].civ_path == "Magitech", "Clicking Fuse_Magitech created Magitech kingdom in live UI.")

	game.civ_info_popup.set_tab(game.civ_info_popup.Tab.HISTORY)
	await _wait_frames(1)
	_assert_true("Hybrid Created" in game.civ_info_popup.history_text.text, "Civ History recorded Hybrid Created event.")
	game.civ_info_popup.hide_popup()

	WorldManager.load_starter_worlds()
	ResourceManager.reset_economy(false)

	print("=== Layer 9 Smoke Test Complete: %d checks, %d failures ===" % [_checks, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)
