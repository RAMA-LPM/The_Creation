extends Node

## Automated integration test for Layer 5 — Life Creation and Population Simulation.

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
		push_error("FAIL: Layer 5 smoke test timed out after 30s.")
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
	print("=== Layer 5 Smoke Test Start ===")
	ResourceManager.reset_economy(false)
	SimulationManager.reset_time()
	SimulationManager.set_paused(true)
	WorldManager.load_starter_worlds()

	var aurelia := WorldManager.get_world("preview_aurelia")
	var borealis := WorldManager.get_world("preview_borealis")
	_assert_true(aurelia != null and borealis != null, "Starter worlds available for L5 test.")

	# 1. Species creation & energy gating
	var empty_sp := WorldManager.create_species(aurelia.world_id, "   ", "Verdan", Color("#7ce868"))
	_assert_true(empty_sp == null, "Empty species name rejected.")

	var e_before := ResourceManager.primordial_energy
	var sp1 := WorldManager.create_species(aurelia.world_id, "Verdan", "Verdan", Color("#7ce868"), 10)
	_assert_true(sp1 != null, "Verdan species created on Aurelia.")
	_assert_true(is_equal_approx(ResourceManager.primordial_energy, e_before - sp1.creation_cost), "Species creation deducted exact energy.")
	_assert_true(aurelia.population == 10, "World population updated to 10.")
	_assert_true(aurelia.development_status == "Living", "World status transitioned to Living.")
	_assert_true(borealis.species.is_empty() and borealis.population == 0, "Species strictly isolated per world.")

	# Unaffordable species blocked cleanly
	ResourceManager.spend_energy(ResourceManager.primordial_energy, "Drain for L5 gate test")
	var blocked_sp := WorldManager.create_species(aurelia.world_id, "Goldkin", "Aquari", Color("#5c9ef5"))
	_assert_true(blocked_sp == null, "Species creation blocked when energy is 0.")
	ResourceManager.add_energy(300.0, "Refill for L5 simulation tests")

	# 2. Population growth under favorable conditions
	aurelia.resources["food"] = 300.0
	aurelia.resources["water"] = 300.0
	var pop_start := sp1.population
	var saw_growth := false
	for t in range(1, 16):
		var res := PopulationSystem.process_world_tick(aurelia, t)
		if int(res["world_pop"]) > pop_start:
			saw_growth = true
		var yield_e := float(res["energy_yield"])
		if yield_e > 0.0:
			ResourceManager.add_energy(yield_e, "Test death energy", t)
	_assert_true(saw_growth, "Population grows under favorable food/water/biome.")

	# 3. Carrying capacity cap enforced (never infinite population)
	var cap := PopulationSystem.get_world_carrying_capacity(aurelia)
	sp1.population = cap * 2
	aurelia.resources["food"] = 100.0
	aurelia.resources["water"] = 100.0
	var pop_before_crowd := sp1.population
	PopulationSystem.process_world_tick(aurelia, 16)
	_assert_true(sp1.population < pop_before_crowd, "Overpopulation increases mortality and reduces pop.")
	_assert_true(sp1.last_deaths > 0 and sp1.last_energy_yield > 0.0, "Deaths produce positive Primordial Energy.")

	# 4. Anti-duplicate death energy guard (same tick_number produces 0 energy!)
	var dup_res := PopulationSystem.process_world_tick(aurelia, 16)
	_assert_true(is_equal_approx(float(dup_res["energy_yield"]), 0.0), "Duplicate tick_number yields 0 energy (no double count).")
	_assert_true(int(dup_res["total_deaths"]) == 0, "Duplicate tick_number does not double-process deaths.")

	# 5. Death energy scales with strength, evolution level, and rarity
	var weak_sp := SpeciesData.create_from_archetype("t1", "w", "Weak", "Verdan", Color.GREEN, 10, 20.0, 15.0, 50.0, 0.1)
	var strong_sp := SpeciesData.create_from_archetype("t2", "w", "Strong", "Frostkin", Color.CYAN, 10, 75.0, 25.0, 70.0, 0.1)
	strong_sp.evolution_level = 3
	_assert_true(
		PopulationSystem.compute_death_energy(strong_sp, 5) > PopulationSystem.compute_death_energy(weak_sp, 5),
		"Death energy scales up with strength, evolution level, and rarity."
	)
	_assert_true(
		PopulationSystem.compute_death_energy(strong_sp, 500) <= PopulationSystem.MAX_ENERGY_PER_SPECIES_TICK,
		"Death energy strictly capped per species per tick."
	)

	# 6. Anti-exploit check: spawning 5 creatures cannot be killed for immediate profit at base evo 1
	var e_spawn_5 := PopulationSystem.get_spawn_energy_cost(weak_sp, 0)
	var e_kill_5 := PopulationSystem.compute_death_energy(weak_sp, PopulationSystem.SPAWN_COUNTS[0])
	_assert_true(e_spawn_5 >= e_kill_5, "Spawn cost covers immediate death energy (no spawn-kill exploit).")

	# 7. Environment affects adaptation & starvation decreases population
	var desert_sp := WorldManager.create_species(borealis.world_id, "Sandling", "Emberling", Color("#f58d4e"), 25)
	_assert_true(desert_sp != null, "Created Desert-adapted species on Frozen Land.")
	var adapt_harsh := PopulationSystem.compute_adaptation(desert_sp, borealis)
	var adapt_match := PopulationSystem.compute_adaptation(sp1, aurelia)
	_assert_true(adapt_harsh < adapt_match, "Mismatched environment lowers adaptation score.")
	borealis.resources["food"] = 0.0
	borealis.resources["water"] = 0.0
	var b_start := desert_sp.population
	for t in range(1, 10):
		PopulationSystem.process_world_tick(borealis, t)
	_assert_true(desert_sp.population < b_start, "Starvation + harsh climate decreases population.")
	_assert_true(desert_sp.last_starved > 0 or desert_sp.status_note in ["Hungry", "Harsh Climate", "Extinct"], "Species status reflects hardship.")

	# 8. Live GameScene + WorldView Life tab + CreatureOverlay + Popups
	ResourceManager.reset_economy(false)
	ResourceManager.add_energy(200.0, "UI test budget")
	WorldManager.load_starter_worlds()
	aurelia = WorldManager.get_world("preview_aurelia")

	_assert_true(SceneManager.go_to_game() == OK, "Navigate to GameScene.")
	await _wait_frames(4)
	var game := get_tree().current_scene
	game.enter_world_view(aurelia)
	await _wait_frames(3)
	game.world_view.set_rail_mode(game.world_view.RailMode.LIFE)
	await _wait_frames(2)

	# Create species via popup
	game._on_open_create_species(aurelia)
	await _wait_frames(2)
	_assert_true(game.create_species_popup.visible, "CreateSpeciesPopup opens.")
	_assert_true(not game.primordial_void.void_camera.input_enabled, "VoidCamera blocked while CreateSpeciesPopup open.")
	game.create_species_popup.name_input.text = "Mosskin"
	game.create_species_popup.create_btn.pressed.emit()
	await _wait_frames(3)
	_assert_true(not game.create_species_popup.visible, "CreateSpeciesPopup closes after create.")
	_assert_true(aurelia.species.size() == 1 and aurelia.species[0].species_name == "Mosskin", "Mosskin added to Aurelia.")
	_assert_true(game.world_view.creature_overlay.get_visible_agent_count() > 0, "CreatureOverlay spawns visible pixel creatures.")

	# Drop more life via Life brush onto a valid land cell
	var land_cell := Vector2i(-1, -1)
	for y in range(20, WorldMapData.MAP_H - 20):
		for x in range(30, WorldMapData.MAP_W - 30):
			var terr := aurelia.map_data.get_terrain(x, y)
			if terr == WorldMapData.Terrain.PLAINS or terr == WorldMapData.Terrain.FOREST_FLOOR:
				land_cell = Vector2i(x, y)
				break
		if land_cell.x >= 0:
			break
	game.world_view.select_species_brush(aurelia.species[0].species_id)
	game.world_view.set_brush_size(0)  # +5
	var before_drop := aurelia.population
	var dropped: bool = game.world_view.apply_brush_at_cell(land_cell.x, land_cell.y)
	_assert_true(dropped and aurelia.population == before_drop + 5, "Life brush spawns +5 population on land.")

	# Inspect via SpeciesInfoPopup
	game._on_open_species_info(aurelia)
	await _wait_frames(2)
	_assert_true(game.species_info_popup.visible, "SpeciesInfoPopup opens.")
	_assert_true(game.species_info_popup.species_list.get_child_count() >= 2, "SpeciesInfoPopup renders Mosskin card.")
	game.species_info_popup.hide_popup()
	await _wait_frames(2)
	_assert_true(not game.species_info_popup.visible, "SpeciesInfoPopup closes cleanly.")

	# Restore clean starter state
	WorldManager.load_starter_worlds()
	ResourceManager.reset_economy(false)

	print("=== Layer 5 Smoke Test Complete: %d checks, %d failures ===" % [_checks, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)
