extends Node

## Automated integration test for Layer 7 — 7-Era Civilization Development & Kingdoms.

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
		push_error("FAIL: Layer 7 smoke test timed out after 30s.")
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
	print("=== Layer 7 Smoke Test Start ===")
	ResourceManager.reset_economy(false)
	ResourceManager.add_energy(500.0, "Layer 7 test budget")
	SimulationManager.reset_time()
	SimulationManager.set_paused(true)
	WorldManager.load_starter_worlds()

	var aurelia := WorldManager.get_world("preview_aurelia")
	aurelia.map_data = WorldMapData.new()
	aurelia.map_data.generate(aurelia.surface_seed, aurelia.environment_type)

	# 1. Verify 7 Era definitions
	_assert_true(CivilizationData.MAX_ERA == 7, "Seven civilization eras configured.")
	_assert_true(CivilizationData.ERA_NAMES[1] == "Stone Age" and CivilizationData.ERA_NAMES[7] == "Cosmic Age", "Era 1 is Stone Age and Era 7 is Cosmic Age.")

	# 2. Wild Fauna never forms kingdoms; sentient races do!
	WorldManager.spawn_fauna(aurelia.world_id, "Sheep", Vector2i(80, 62))
	var human := WorldManager.create_species(aurelia.world_id, "Human", "Human", Color("#e8c49e"), 25)
	var demon := WorldManager.create_species(aurelia.world_id, "Demon", "Demon", Color("#e04848"), 20)
	aurelia.resources["food"] = 400.0
	aurelia.resources["minerals"] = 200.0
	CivilizationSystem.process_world_tick(aurelia, 1)

	_assert_true(aurelia.civilizations.size() == 2, "Only sentient races formed kingdoms (Fauna Sheep ignored).")
	var civ_h: CivilizationData = aurelia.civilizations[0]
	var civ_d: CivilizationData = aurelia.civilizations[1]
	_assert_true(civ_h.era == 1 and civ_h.get_era_name() == "Stone Age", "Kingdoms start in Era 1 (Stone Age).")
	_assert_true(not aurelia.civ_history.is_empty(), "Foundation recorded in Civilization History.")

	# 3. Anti-duplicate milestone guard
	var tech_before := civ_h.technology
	var dup_bonus := CivilizationSystem.process_world_tick(aurelia, 1)
	_assert_true(is_equal_approx(dup_bonus, 0.0) and is_equal_approx(civ_h.technology, tech_before), "Duplicate tick_number does not double-advance civ tech or energy.")

	# 4. Run ticks: verify stats grow, settlements expand, wars trigger, and Era 7 Cosmic Age is reachable
	var saw_war := false
	var saw_settlement := false
	var milestone_energy := 0.0
	for t in range(2, 500):
		aurelia.resources["food"] = 400.0
		aurelia.resources["minerals"] = 220.0
		human.population = maxi(human.population, 40)
		demon.population = maxi(demon.population, 35)
		milestone_energy += CivilizationSystem.process_world_tick(aurelia, t)
		if not civ_h.at_war_with.is_empty() or not civ_d.at_war_with.is_empty():
			saw_war = true
		if civ_h.settlements.size() > 1 or civ_d.settlements.size() > 1:
			saw_settlement = true
		if civ_h.era == 7 and saw_war and saw_settlement:
			break

	_assert_true(civ_h.era == 7 and civ_h.get_era_name() == "Cosmic Age", "Civilization progressed all the way to Era 7 (Cosmic Age).")
	_assert_true(aurelia.development_status == "Cosmic", "World status updates to Cosmic at Era 7.")
	_assert_true(milestone_energy > 0.0, "Advancing eras awarded Primordial Energy milestones.")
	_assert_true(saw_settlement, "Kingdom expanded with secondary settlements.")
	_assert_true(saw_war, "Rival kingdoms autonomously sparked a war.")

	# 5. Extinction collapses kingdom cleanly & resets world status if no active civs remain
	demon.population = 0
	CivilizationSystem.process_world_tick(aurelia, 600)
	_assert_true(civ_d.collapsed and civ_d.status == "Collapsed" and is_equal_approx(civ_d.stability, 0.0), "Extinct race causes kingdom collapse and clears stability.")
	# Anti-zombie-kingdom check: reviving right after collapse waits for cooldown & min refound pop
	var civ_count_before_refound := aurelia.civilizations.size()
	demon.population = 20
	demon.health = 80.0
	CivilizationSystem.process_world_tick(aurelia, 605)
	_assert_true(aurelia.civilizations.size() == civ_count_before_refound, "Collapsed species cannot instantly spam a replacement kingdom.")
	CivilizationSystem.process_world_tick(aurelia, 645)
	_assert_true(aurelia.civilizations.size() == civ_count_before_refound + 1, "Recovered species can refound after cooldown expires.")
	# Collapse archive pruning cap
	for r in range(10):
		var old_c := CivilizationData.new()
		old_c.civ_id = "old_ruin_%d" % r
		old_c.collapsed = true
		old_c.last_processed_tick = 10 + r
		aurelia.civilizations.append(old_c)
	CivilizationSystem.process_world_tick(aurelia, 646)
	var col_cnt := 0
	for c_chk in aurelia.civilizations:
		if c_chk != null and c_chk.collapsed:
			col_cnt += 1
	_assert_true(col_cnt <= CivilizationSystem.MAX_COLLAPSED_ARCHIVE, "Collapsed kingdom archive capped at 6.")
	human.population = 0
	demon.population = 0
	aurelia.recalculate_population()
	CivilizationSystem.process_world_tick(aurelia, 647)
	_assert_true(aurelia.development_status != "Cosmic", "World status resets when all kingdoms collapse.")

	# 6. Live GameScene UI integration (CivilizationOverlay + CivilizationInfoPopup + History tab)
	ResourceManager.reset_economy(false)
	ResourceManager.add_energy(500.0, "L7 UI test budget")
	WorldManager.load_starter_worlds()
	aurelia = WorldManager.get_world("preview_aurelia")
	_assert_true(SceneManager.go_to_game() == OK, "Navigate to GameScene.")
	await _wait_frames(4)
	var game := get_tree().current_scene
	game.enter_world_view(aurelia)
	await _wait_frames(3)

	WorldManager.create_species(aurelia.world_id, "Human", "Human", Color("#e8c49e"), 24)
	WorldManager.create_species(aurelia.world_id, "Elf", "Elf", Color("#80e8c8"), 18)
	SimulationManager.step_manual_ticks(6)
	game.world_view.update_world_labels(aurelia)
	await _wait_frames(3)
	_assert_true(aurelia.civilizations.size() == 2, "Live WorldView simulation formed 2 kingdoms.")

	game.world_view.civs_button.pressed.emit()
	await _wait_frames(2)
	_assert_true(game.civ_info_popup.visible, "CivilizationInfoPopup opens via Civs button.")
	_assert_true(game.civ_info_popup.civ_list.get_child_count() >= 3, "CivilizationInfoPopup renders both kingdom cards.")

	game.civ_info_popup.set_tab(game.civ_info_popup.Tab.HISTORY)
	await _wait_frames(1)
	_assert_true(game.civ_info_popup.history_box.visible, "Civ History tab displays chronicle.")
	game.civ_info_popup.hide_popup()

	WorldManager.load_starter_worlds()
	ResourceManager.reset_economy(false)

	print("=== Layer 7 Smoke Test Complete: %d checks, %d failures ===" % [_checks, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)
