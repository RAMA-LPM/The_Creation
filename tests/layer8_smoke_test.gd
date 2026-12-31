extends Node

## Automated integration test for Layer 8 — Divine Power System, Guidance & Upgrades.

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
		push_error("FAIL: Layer 8 smoke test timed out after 30s.")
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
	print("=== Layer 8 Smoke Test Start ===")
	ResourceManager.reset_economy(false)
	ResourceManager.add_energy(600.0, "Layer 8 test budget")
	SimulationManager.reset_time()
	SimulationManager.reset_divine_state()
	SimulationManager.set_paused(true)
	WorldManager.load_starter_worlds()

	var aurelia := WorldManager.get_world("preview_aurelia")
	aurelia.map_data = WorldMapData.new()
	aurelia.map_data.generate(aurelia.surface_seed, aurelia.environment_type)

	# 1. Verify 6 Divine Powers configured
	_assert_true(DivinePowerSystem.POWER_ORDER.size() == 6, "Six Divine Powers configured.")
	var human := WorldManager.create_species(aurelia.world_id, "Human", "Human", Color("#e8c49e"), 24)
	aurelia.resources["food"] = 100.0
	aurelia.resources["water"] = 100.0
	aurelia.resources["minerals"] = 50.0
	aurelia.resources["biological"] = 40.0

	# 2. Rain Blessing boosts water/food/fertility and paints soil
	var e_before := ResourceManager.primordial_energy
	var rain_res := WorldManager.cast_divine_power(aurelia.world_id, "rain_bless", Vector2i(110, 68))
	_assert_true(bool(rain_res.get("ok", false)), "rain_bless succeeded.")
	_assert_true(float(aurelia.resources["water"]) > 100.0 and float(aurelia.resources["food"]) > 100.0 and aurelia.fertility_offset >= 10.0, "rain_bless increased water, food, and fertility.")
	_assert_true(is_equal_approx(ResourceManager.primordial_energy, e_before - DivinePowerSystem.get_cast_cost("rain_bless")), "rain_bless deducted exact energy cost.")

	# 3. Heal Blessing cures Plague & Curse and restores health
	WorldManager.trigger_disaster(aurelia.world_id, "plague", Vector2i(110, 68))
	WorldManager.trigger_disaster(aurelia.world_id, "curse", Vector2i(110, 68))
	human.health = 50.0
	human.cursed_ticks = 4
	var heal_res := WorldManager.cast_divine_power(aurelia.world_id, "heal_bless", Vector2i(110, 68))
	_assert_true(bool(heal_res.get("ok", false)), "heal_bless succeeded.")
	_assert_true(not EnvironmentSystem.has_disaster(aurelia, "plague") and not EnvironmentSystem.has_disaster(aurelia, "curse"), "heal_bless cured both Plague and Curse.")
	_assert_true(human.health > 65.0 and human.cursed_ticks == 0, "heal_bless restored health and cleared cursed_ticks.")

	# 4. Growth Boom increases population cleanly within ceiling
	var pop_before := human.population
	var grow_res := WorldManager.cast_divine_power(aurelia.world_id, "growth_boom", Vector2i(110, 68))
	_assert_true(bool(grow_res.get("ok", false)) and human.population > pop_before, "growth_boom increased species population.")

	# 5. Resource Bloom refills all 4 local stocks
	aurelia.resources["food"] = 80.0
	aurelia.resources["water"] = 80.0
	aurelia.resources["minerals"] = 40.0
	aurelia.resources["biological"] = 30.0
	var bloom_res := WorldManager.cast_divine_power(aurelia.world_id, "resource_bloom", Vector2i(100, 65))
	_assert_true(
		bool(bloom_res.get("ok", false))
		and float(aurelia.resources["food"]) > 80.0
		and float(aurelia.resources["water"]) > 80.0
		and float(aurelia.resources["minerals"]) > 40.0
		and float(aurelia.resources["biological"]) > 30.0,
		"resource_bloom restored all four local resource stocks."
	)

	# 6. Evolution Spark advances progress and evolves immediately WITHOUT poisoning last_evo_tick
	var evo_lv_before := human.evolution_level
	human.evolution_progress = 70.0
	human.last_evo_tick = 5
	var evo_res := WorldManager.cast_divine_power(aurelia.world_id, "evo_spark", Vector2i(110, 68))
	_assert_true(bool(evo_res.get("ok", false)) and human.evolution_level == evo_lv_before + 1, "evo_spark pushed sentient race to next evolution level.")
	_assert_true(human.last_evo_tick <= 10, "evo_spark did NOT poison last_evo_tick with a fake future tick.")
	var prog_after_spark := human.evolution_progress
	EvolutionSystem.process_world_tick(aurelia, 12)
	_assert_true(human.evolution_progress > prog_after_spark, "Natural evolution still advances normally on subsequent tick.")

	# 7. Calm Disasters stops Volcano & Drought and clears climate offsets
	WorldManager.trigger_disaster(aurelia.world_id, "volcano", Vector2i(112, 70))
	WorldManager.trigger_disaster(aurelia.world_id, "drought", Vector2i(112, 70))
	var calm_res := WorldManager.cast_divine_power(aurelia.world_id, "calm_storm", Vector2i(112, 70))
	_assert_true(bool(calm_res.get("ok", false)) and aurelia.active_disasters.is_empty() and is_equal_approx(aurelia.temp_offset_c, 0.0), "calm_storm cleared all disasters and reset temperature offset.")

	# 8. Energy cost enforcement blocks casting when broke
	ResourceManager.spend_energy(ResourceManager.primordial_energy, "Drain for test")
	var fail_cast := WorldManager.cast_divine_power(aurelia.world_id, "rain_bless", Vector2i(110, 68))
	_assert_true(not bool(fail_cast.get("ok", false)), "Casting blocked when Primordial Energy is insufficient.")

	# 9. Upgrades scale multiplier and deduct cost
	ResourceManager.add_energy(200.0, "Upgrade test budget")
	var upg_cost := DivinePowerSystem.get_upgrade_cost("rain_bless", 1)
	var upg_e_before := ResourceManager.primordial_energy
	_assert_true(SimulationManager.upgrade_divine_power("rain_bless"), "Upgraded rain_bless from Lv 1 to Lv 2.")
	_assert_true(SimulationManager.get_divine_level("rain_bless") == 2 and is_equal_approx(DivinePowerSystem.get_effect_multiplier(2), 1.25), "Lv 2 rain_bless multiplier is x1.25.")
	_assert_true(is_equal_approx(ResourceManager.primordial_energy, upg_e_before - upg_cost), "Upgrade deducted exact Primordial Energy cost.")
	ResourceManager.spend_energy(ResourceManager.primordial_energy, "Drain before blocked upgrade")
	_assert_true(not SimulationManager.upgrade_divine_power("rain_bless"), "Upgrade blocked when energy insufficient.")

	# 10. Divine Guidance applies real multiplier in CivilizationSystem
	ResourceManager.add_energy(150.0, "Guidance test budget")
	var elf := WorldManager.create_species(aurelia.world_id, "Elf", "Elf", Color("#80e8c8"), 24)
	human.intelligence = elf.intelligence
	human.population = 24
	elf.population = 24
	human.health = 90.0
	elf.health = 90.0
	aurelia.resources["food"] = 400.0
	aurelia.resources["minerals"] = 200.0
	CivilizationSystem.process_world_tick(aurelia, 20)
	_assert_true(aurelia.civilizations.size() == 2, "Two kingdoms founded for guidance comparison.")
	var civ_a: CivilizationData = aurelia.civilizations[0]
	var civ_b: CivilizationData = aurelia.civilizations[1]
	_assert_true(WorldManager.set_civ_guidance(aurelia.world_id, civ_a.civ_id, "Research"), "Set kingdom A guidance to Research.")
	civ_a.knowledge = 0.0
	civ_b.knowledge = 0.0
	civ_a.stability = 80.0
	civ_b.stability = 80.0
	CivilizationSystem.process_world_tick(aurelia, 21)
	_assert_true(civ_a.knowledge > civ_b.knowledge * 1.30, "Research guidance granted real +40% knowledge multiplier.")
	_assert_true(not SimulationManager.divine_log.is_empty(), "Divine log recorded casts, upgrades, and guidance.")

	# 11. Live GameScene UI integration (Bless tab, burst ring, Upgrades modal, Guidance dropdown, read-only Pan)
	ResourceManager.reset_economy(false)
	ResourceManager.add_energy(500.0, "L8 UI test budget")
	SimulationManager.reset_divine_state()
	SimulationManager.reset_time()
	WorldManager.load_starter_worlds()
	aurelia = WorldManager.get_world("preview_aurelia")
	_assert_true(SceneManager.go_to_game() == OK, "Navigate to GameScene.")
	await _wait_frames(4)
	var game := get_tree().current_scene
	game.enter_world_view(aurelia)
	await _wait_frames(3)

	WorldManager.create_species(aurelia.world_id, "Human", "Human", Color("#e8c49e"), 24)
	SimulationManager.step_manual_ticks(2)
	game.world_view.update_world_labels(aurelia)
	await _wait_frames(2)

	game.world_view.set_rail_mode(game.world_view.RailMode.BLESS)
	await _wait_frames(2)
	_assert_true(not game.world_view.size_row.visible, "S/M/L SizeRow hidden in Bless tab.")
	# Read-only Pan check
	var pan_e := ResourceManager.primordial_energy
	var pan_ok: bool = game.world_view.apply_brush_at_cell(100, 68)
	_assert_true(not pan_ok and is_equal_approx(ResourceManager.primordial_energy, pan_e), "Pan mode remains strictly read-only.")

	WorldManager.trigger_disaster(aurelia.world_id, "volcano", Vector2i(110, 68))
	game.world_view.select_divine_power("calm_storm")
	var cast_ok: bool = game.world_view.apply_brush_at_cell(110, 68)
	await _wait_frames(2)
	_assert_true(cast_ok and aurelia.active_disasters.is_empty(), "Calm Disasters cast from Bless tab stopped volcano.")
	_assert_true(game.world_view.creature_overlay.get_active_ring_count() >= 1, "Blessing spawned expanding visual burst ring.")

	game.world_view.open_divine_upgrades_requested.emit()
	await _wait_frames(2)
	_assert_true(game.divine_upgrade_popup.visible, "DivineUpgradePopup opens from Bless rail.")
	_assert_true(game.divine_upgrade_popup.power_list.get_child_count() == 6, "DivineUpgradePopup displays all 6 power upgrade cards.")
	game.divine_upgrade_popup.set_tab(game.divine_upgrade_popup.Tab.LOG)
	await _wait_frames(1)
	_assert_true(game.divine_upgrade_popup.log_box.visible, "Divine Log tab displays action chronicle.")
	game.divine_upgrade_popup.hide_popup()

	game.world_view.civs_button.pressed.emit()
	await _wait_frames(2)
	var first_card: Node = game.civ_info_popup.civ_list.get_child(1)
	var guidance_opt: Node = first_card.find_child("GuidanceOption", true, false)
	_assert_true(guidance_opt != null, "CivilizationInfoPopup kingdom card includes GuidanceOption dropdown.")
	game.civ_info_popup.hide_popup()

	WorldManager.load_starter_worlds()
	ResourceManager.reset_economy(false)
	SimulationManager.reset_divine_state()

	print("=== Layer 8 Smoke Test Complete: %d checks, %d failures ===" % [_checks, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)
