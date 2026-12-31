extends Node

## Automated integration test for Layer 10 — Multiple Worlds & World Connection.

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
		push_error("FAIL: Layer 10 smoke test timed out after 30s.")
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
	print("=== Layer 10 Smoke Test Start ===")
	ResourceManager.reset_economy(false)
	ResourceManager.add_energy(600.0, "Layer 10 test budget")
	SimulationManager.reset_time()
	SimulationManager.reset_divine_state()
	SimulationManager.set_paused(true)
	WorldManager.load_starter_worlds()

	var aurelia := WorldManager.get_world("preview_aurelia")
	var thalassa := WorldManager.get_world("preview_thalassa")

	# 1. Requirements & gating
	var fail_era := WorldManager.connect_worlds(aurelia.world_id, thalassa.world_id, "Auto")
	_assert_true(not bool(fail_era.get("ok", false)), "Connecting blocked before either world reaches Era 3.")
	var fail_self := WorldManager.connect_worlds(aurelia.world_id, aurelia.world_id, "Auto")
	_assert_true(not bool(fail_self.get("ok", false)), "Self-link blocked.")

	# Found civilizations on both worlds; Aurelia reaches Era 3
	var sp_a := WorldManager.create_species(aurelia.world_id, "Human", "Human", Color("#e8c49e"), 30)
	var sp_b := WorldManager.create_species(thalassa.world_id, "Aquari", "Aquari", Color("#54c8e8"), 18)
	sp_a.intelligence = 36.0
	sp_b.intelligence = 26.0
	CivilizationSystem.process_world_tick(aurelia, 1)
	CivilizationSystem.process_world_tick(thalassa, 1)
	var civ_a: CivilizationData = aurelia.civilizations[0]
	var civ_b: CivilizationData = thalassa.civilizations[0]
	civ_a.era = 3
	civ_a.knowledge = 60.0
	civ_a.technology = 65.0
	civ_b.era = 1
	civ_b.knowledge = 10.0
	civ_b.technology = 8.0

	# Energy gate
	var saved_e := ResourceManager.primordial_energy
	ResourceManager.spend_energy(saved_e, "Drain for L10 gate")
	var fail_e := WorldManager.connect_worlds(aurelia.world_id, thalassa.world_id, "Auto")
	_assert_true(not bool(fail_e.get("ok", false)), "Connecting blocked when Energy < 80.")
	ResourceManager.add_energy(400.0, "Restore L10 budget")

	# Valid link opens portal & deducts exact cost
	var e_before := ResourceManager.primordial_energy
	var link_res := WorldManager.connect_worlds(aurelia.world_id, thalassa.world_id, "Trade")
	_assert_true(bool(link_res.get("ok", false)) and WorldManager.world_links.size() == 1, "Portal opened between Aurelia & Thalassa.")
	_assert_true(is_equal_approx(ResourceManager.primordial_energy, e_before - WorldConnectionSystem.CONNECT_COST), "Opening portal deducted exact 80 E cost.")
	var fail_dup := WorldManager.connect_worlds(thalassa.world_id, aurelia.world_id, "Auto")
	_assert_true(not bool(fail_dup.get("ok", false)), "Duplicate reversed link blocked.")

	# 2. Test Trade interaction & anti-duplicate guard
	aurelia.resources["food"] = 300.0
	thalassa.resources["food"] = 60.0
	WorldConnectionSystem.process_all_links(WorldManager.world_links, 2)
	_assert_true(float(aurelia.resources["food"]) < 300.0 and float(thalassa.resources["food"]) > 60.0, "Trade transferred food surplus from Aurelia -> Thalassa.")
	var food_after_first := float(thalassa.resources["food"])
	WorldConnectionSystem.process_all_links(WorldManager.world_links, 2)
	_assert_true(is_equal_approx(float(thalassa.resources["food"]), food_after_first), "Duplicate tick_number did not double-process link.")

	# 3. Test Knowledge & Technology Exchange
	WorldManager.set_link_mode(aurelia.world_id, thalassa.world_id, "Knowledge")
	var k_before := civ_b.knowledge
	var t_before := civ_b.technology
	WorldConnectionSystem.process_all_links(WorldManager.world_links, 3)  # odd -> Knowledge
	WorldConnectionSystem.process_all_links(WorldManager.world_links, 4)  # even -> Technology
	_assert_true(civ_b.knowledge > k_before, "Knowledge Exchange boosted Thalassa's knowledge.")
	_assert_true(civ_b.technology > t_before, "Technology Exchange boosted Thalassa's technology.")

	# 4. Test Migration (give Aurelia higher population density so migrants move Aurelia -> Thalassa)
	WorldManager.set_link_mode(aurelia.world_id, thalassa.world_id, "Migration")
	sp_a.population = 90
	aurelia.recalculate_population()
	var pop_a_before := aurelia.population
	var pop_b_before := thalassa.population
	WorldConnectionSystem.process_all_links(WorldManager.world_links, 5)
	_assert_true(aurelia.population < pop_a_before and thalassa.population > pop_b_before, "Migration moved real population from Aurelia -> Thalassa.")
	_assert_true(thalassa.species.size() >= 2, "Migrant species settled on destination world.")

	# 5. Test Conflict
	WorldManager.set_link_mode(aurelia.world_id, thalassa.world_id, "Conflict")
	var pre_conflict_a := sp_a.population
	var pre_conflict_b := sp_b.population
	var conflict_e := WorldConnectionSystem.process_all_links(WorldManager.world_links, 6)
	_assert_true(sp_a.population < pre_conflict_a and sp_b.population < pre_conflict_b and conflict_e > 0.0, "Interworld Conflict caused real casualties and sparks.")

	# 6. Disconnect leaves both worlds independent & intact
	_assert_true(WorldManager.disconnect_worlds(aurelia.world_id, thalassa.world_id), "Portal severed cleanly.")
	_assert_true(WorldManager.world_links.is_empty() and aurelia.civilizations.size() == 1 and thalassa.civilizations.size() == 1, "Severing portal preserved independent world data.")
	_assert_true(WorldManager.network_log.size() >= 5, "Network Log recorded link lifecycle & interactions.")

	# 7. Live GameScene UI integration (WorldLinksOverlay, WorldListPanel.network_button, WorldNetworkPopup)
	ResourceManager.reset_economy(false)
	ResourceManager.add_energy(500.0, "L10 UI test budget")
	SimulationManager.reset_time()
	WorldManager.load_starter_worlds()
	aurelia = WorldManager.get_world("preview_aurelia")
	thalassa = WorldManager.get_world("preview_thalassa")
	_assert_true(SceneManager.go_to_game() == OK, "Navigate to GameScene.")
	await _wait_frames(4)
	var game: Node = get_tree().current_scene
	_assert_true(game.primordial_void.find_child("WorldLinksOverlay", false, false) != null, "WorldLinksOverlay mounted inside PrimordialVoid.")

	WorldManager.create_species(aurelia.world_id, "Human", "Human", Color("#e8c49e"), 28)
	SimulationManager.step_manual_ticks(12)
	if aurelia.civilizations.size() >= 1:
		aurelia.civilizations[0].era = 3
	WorldManager.connect_worlds(aurelia.world_id, thalassa.world_id, "Auto")

	game.world_list_panel.network_button.pressed.emit()
	await _wait_frames(2)
	_assert_true(game.world_network_popup.visible, "WorldNetworkPopup opens via Links / Compare button.")
	_assert_true(game.world_network_popup.links_list.get_child_count() == 1, "Active portal card displayed in Connections tab.")

	game.world_network_popup.set_tab(game.world_network_popup.Tab.COMPARE)
	await _wait_frames(1)
	_assert_true(game.world_network_popup.compare_list.get_child_count() == 5, "Compare Worlds lists header + 4 worlds.")

	game.world_network_popup.set_tab(game.world_network_popup.Tab.LOG)
	await _wait_frames(1)
	_assert_true("Opened portal" in game.world_network_popup.log_text.text, "Network Log displays portal event.")
	game.world_network_popup.hide_popup()

	WorldManager.load_starter_worlds()
	ResourceManager.reset_economy(false)

	print("=== Layer 10 Smoke Test Complete: %d checks, %d failures ===" % [_checks, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)
