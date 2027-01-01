extends Node

## Automated integration test for Layer 6 — Evolution, Fauna, Disasters/Curses, and Edit Stats.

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
		push_error("FAIL: Layer 6 smoke test timed out after 30s.")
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
	print("=== Layer 6 Smoke Test Start ===")
	ResourceManager.reset_economy(false)
	ResourceManager.add_energy(500.0, "Layer 6 test budget")
	SimulationManager.reset_time()
	SimulationManager.set_paused(true)
	WorldManager.load_starter_worlds()

	var aurelia := WorldManager.get_world("preview_aurelia")
	aurelia.map_data = WorldMapData.new()
	aurelia.map_data.generate(aurelia.surface_seed, aurelia.environment_type)

	# 1. Create a Human race + Fauna (Sheep herbivore & Wolf predator)
	var human := WorldManager.create_species(aurelia.world_id, "Human", "Human", Color("#e8c49e"), 20)
	var sheep := WorldManager.spawn_fauna(aurelia.world_id, "Sheep", Vector2i(110, 68))
	var wolf := WorldManager.spawn_fauna(aurelia.world_id, "Wolf", Vector2i(115, 68))
	_assert_true(human != null and human.is_sentient_race, "Sentient race Human created.")
	_assert_true(sheep != null and not sheep.is_sentient_race and sheep.fauna_role == "herbivore", "Herbivore Fauna Sheep created.")
	_assert_true(wolf != null and not wolf.is_sentient_race and wolf.fauna_role == "predator", "Predator Fauna Wolf created.")

	# 2. Edit Stats: lowering is free with no refund; raising deducts exact Energy
	var e_before_down := ResourceManager.primordial_energy
	var lowered := WorldManager.edit_species_stats(aurelia.world_id, human.species_id, human.health, human.lifespan, 20.0, human.intelligence, human.adaptability, human.reproduction_rate)
	_assert_true(lowered and is_equal_approx(ResourceManager.primordial_energy, e_before_down), "Lowering race stats is free (no refund).")

	var e_before_up := ResourceManager.primordial_energy
	var up_cost := SpeciesData.compute_edit_stats_cost(human, human.health, human.lifespan, 35.0, human.intelligence, human.adaptability, human.reproduction_rate)
	var raised := WorldManager.edit_species_stats(aurelia.world_id, human.species_id, human.health, human.lifespan, 35.0, human.intelligence, human.adaptability, human.reproduction_rate)
	_assert_true(raised and is_equal_approx(ResourceManager.primordial_energy, e_before_up - up_cost) and is_equal_approx(human.strength, 35.0), "Raising race stats spends exact Energy and updates trait.")

	# 3. Disasters & Curses impact map, climate, health, and subside after finite duration
	var v_res := WorldManager.trigger_disaster(aurelia.world_id, "volcano", Vector2i(100, 68))
	_assert_true(bool(v_res.get("ok", false)), "Volcano disaster triggered.")
	_assert_true(aurelia.map_data.get_terrain(100, 68) == WorldMapData.Terrain.LAVA, "Volcano carved LAVA terrain onto map.")
	_assert_true(EnvironmentSystem.has_disaster(aurelia, "volcano"), "Volcano recorded in active_disasters.")

	var temp_normal := aurelia.temperature_c
	WorldManager.trigger_disaster(aurelia.world_id, "cold_snap", Vector2i(-1, -1))
	_assert_true(aurelia.get_effective_temperature_c() < temp_normal, "Cold Snap drops effective world temperature.")

	WorldManager.trigger_disaster(aurelia.world_id, "curse", Vector2i(-1, -1))
	_assert_true(human.cursed_ticks > 0 and sheep.cursed_ticks == 0, "Curse targets sentient races and spares wild Fauna.")

	# 4. Evolution system progresses under stress, mutates attributes, logs history, guards duplicates
	var adp_before := human.adaptability
	var str_before := human.strength
	var int_before := human.intelligence
	var life_before := human.lifespan
	var evo_bonus_total := 0.0
	for t in range(1, 18):
		EnvironmentSystem.process_world_tick(aurelia, t)
		PopulationSystem.process_world_tick(aurelia, t)
		evo_bonus_total += EvolutionSystem.process_world_tick(aurelia, t)
	_assert_true(human.evolution_level >= 2, "Race evolved under environmental/disaster stress (Evo %d)." % human.evolution_level)
	_assert_true(
		human.adaptability > adp_before or human.strength > str_before or human.intelligence > int_before or human.lifespan > life_before,
		"Evolution actually mutated a real species attribute."
	)
	_assert_true(evo_bonus_total > 0.0, "Evolution awarded Primordial Energy bonus.")
	_assert_true(not aurelia.evolution_history.is_empty(), "Evolution & disaster history recorded.")
	_assert_true(aurelia.active_disasters.is_empty(), "Finite-duration disasters subsided cleanly.")

	# Anti-duplicate guard on EvolutionSystem
	var dup_evo := EvolutionSystem.process_world_tick(aurelia, 17)
	_assert_true(is_equal_approx(dup_evo, 0.0), "Duplicate evolution tick yields 0 bonus.")

	# 4b. Autonomous biome-tiered fauna emergence (24 beasts: Natural -> Mythical -> Experimental)
	_assert_true(SpeciesData.FAUNA_IDS.size() == 24, "24 biome-tiered fauna configured across 6 biomes.")
	var borealis := WorldManager.get_world("preview_borealis")
	borealis.resources["food"] = 120.0
	borealis.resources["water"] = 120.0
	var e_free_before := ResourceManager.primordial_energy
	FaunaSystem.process_world_tick(borealis, 6)
	_assert_true(borealis.species.size() == 1 and SpeciesData.get_fauna_tier(borealis.species[0].archetype) == "Natural", "Natural biome fauna emerges autonomously on Borealis (tick 6).")
	_assert_true(is_equal_approx(ResourceManager.primordial_energy, e_free_before), "Autonomous fauna emergence costs 0 Primordial Energy.")
	borealis.world_age = 40
	FaunaSystem.process_world_tick(borealis, 12)
	var saw_myth := false
	for s in borealis.species:
		if s != null and SpeciesData.get_fauna_tier(s.archetype) == "Mythical":
			saw_myth = true
	_assert_true(saw_myth, "Mythical beast (Frost Wyrm) awakens on mature Frozen Land.")
	borealis.active_disasters.append({"kind": "cold_snap", "label": "Cold Snap", "remaining": 5, "started_tick": 18, "cell": Vector2i(100, 60)})
	FaunaSystem.process_world_tick(borealis, 18)
	var saw_exp := false
	for s in borealis.species:
		if s != null and SpeciesData.get_fauna_tier(s.archetype) == "Experimental":
			saw_exp = true
	_assert_true(saw_exp, "Experimental anomaly (Cryo-Simulacrum) emerges during disaster.")
	for k in range(24, 90, 6):
		FaunaSystem.process_world_tick(borealis, k)
	_assert_true(borealis.species.size() <= FaunaSystem.MAX_WILD_SPECIES_PER_WORLD, "Autonomous fauna obeys per-world species cap (6).")

	# 5. Live GameScene UI integration (Curse tab, EditSpeciesPopup, SpeciesInfoPopup Evolution Log)
	ResourceManager.reset_economy(false)
	ResourceManager.add_energy(300.0, "L6 UI budget")
	WorldManager.load_starter_worlds()
	aurelia = WorldManager.get_world("preview_aurelia")
	_assert_true(SceneManager.go_to_game() == OK, "Navigate to GameScene.")
	await _wait_frames(4)
	var game := get_tree().current_scene
	game.enter_world_view(aurelia)
	await _wait_frames(3)

	# Switch to Curse tab & cast Volcano on map
	game.world_view.set_rail_mode(game.world_view.RailMode.CURSE)
	game.world_view.select_disaster_tool("volcano")
	var cast_ok: bool = game.world_view.apply_brush_at_cell(108, 66)
	_assert_true(cast_ok and aurelia.map_data.get_terrain(108, 66) == WorldMapData.Terrain.LAVA, "Curse tab casts Volcano live onto WorldView map.")
	_assert_true(game.world_view.disaster_tint.color.a > 0.0, "Disaster atmosphere tint displays while disaster active.")

	# Switch to Life tab & drop Fauna Sheep
	game.world_view.set_rail_mode(game.world_view.RailMode.LIFE)
	game.world_view.select_fauna_brush("Sheep")
	var land_cell := Vector2i(-1, -1)
	for y in range(25, WorldMapData.MAP_H - 25):
		for x in range(35, WorldMapData.MAP_W - 35):
			if aurelia.map_data.get_terrain(x, y) == WorldMapData.Terrain.PLAINS:
				land_cell = Vector2i(x, y)
				break
		if land_cell.x >= 0:
			break
	var sheep_ok: bool = game.world_view.apply_brush_at_cell(land_cell.x, land_cell.y)
	_assert_true(sheep_ok and game.world_view.creature_overlay.get_visible_agent_count() > 0, "Fauna Sheep spawned and visible in CreatureOverlay.")

	# Open EditSpeciesPopup via race & test Evolution Log tab
	var test_race := WorldManager.create_species(aurelia.world_id, "Elf", "Elf", Color("#80e8c8"), 10)
	game._on_open_edit_species(aurelia, test_race)
	await _wait_frames(2)
	_assert_true(game.edit_species_popup.visible, "EditSpeciesPopup opens.")
	game.edit_species_popup.hide_popup()
	game._on_modal_closed()

	game.species_info_popup.open_for_world(aurelia, game.species_info_popup.Tab.HISTORY)
	await _wait_frames(2)
	_assert_true(game.species_info_popup.visible and game.species_info_popup.history_box.visible, "SpeciesInfoPopup Evolution Log tab opens.")
	game.species_info_popup.hide_popup()

	WorldManager.load_starter_worlds()
	ResourceManager.reset_economy(false)

	print("=== Layer 6 Smoke Test Complete: %d checks, %d failures ===" % [_checks, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)
