extends Node

## Versioned, crash-safe atomic multi-slot JSON Save & Load manager (Layer 11).
## Stores plain JSON primitives only (no Nodes/Resources/var_to_str).
## Slot 0 = dedicated autosave; Slots 1..3 = manual save slots.

signal save_completed(slot: int, ok: bool, message: String)
signal load_completed(slot: int, ok: bool, message: String)

const SAVE_VERSION := 2
const SAVE_DIR := "user://saves"
const AUTOSAVE_SLOT := 0
const NUM_MANUAL_SLOTS := 3
const AUTOSAVE_INTERVAL_TICKS := 30
const AUTOSAVE_MIN_COOLDOWN_SEC := 45.0

var last_error: String = ""
var _last_autosave_unix: float = 0.0


func _ready() -> void:
	_ensure_save_dir()


func get_slot_path(slot: int) -> String:
	if slot == AUTOSAVE_SLOT:
		return "%s/autosave.json" % SAVE_DIR
	return "%s/slot_%d.json" % [SAVE_DIR, clampi(slot, 1, NUM_MANUAL_SLOTS)]


func get_slot_display_name(slot: int) -> String:
	return "Autosave" if slot == AUTOSAVE_SLOT else ("Slot %d" % slot)


func has_any_save() -> bool:
	return get_latest_loadable_slot() >= 0


func get_latest_loadable_slot() -> int:
	var best_slot := -1
	var best_time := -1.0
	for s in [AUTOSAVE_SLOT, 1, 2, 3]:
		var info := get_slot_info(s)
		if bool(info.get("exists", false)) and bool(info.get("valid", false)):
			var ts := float(info.get("saved_unix", 0.0))
			if ts >= best_time:
				best_time = ts
				best_slot = s
	return best_slot


func get_slot_info(slot: int) -> Dictionary:
	var path := get_slot_path(slot)
	if not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".bak"):
		return {"slot": slot, "exists": false, "valid": false, "name": get_slot_display_name(slot)}
	var data := _read_json_with_backup(path)
	if data.is_empty():
		return {"slot": slot, "exists": true, "valid": false, "name": get_slot_display_name(slot), "error": last_error}
	var worlds_arr: Array = data.get("worlds", [])
	var econ: Dictionary = data.get("economy", {})
	var sim: Dictionary = data.get("simulation", {})
	return {
		"slot": slot,
		"exists": true,
		"valid": true,
		"name": get_slot_display_name(slot),
		"version": int(data.get("version", 0)),
		"saved_at": String(data.get("saved_at", "")),
		"saved_unix": float(data.get("saved_unix", 0.0)),
		"world_count": worlds_arr.size(),
		"ticks": int(sim.get("total_ticks", 0)),
		"energy": float(econ.get("primordial_energy", 0.0)),
	}


func autosave_if_due(tick_number: int) -> Error:
	if tick_number <= 0 or tick_number % AUTOSAVE_INTERVAL_TICKS != 0:
		return OK
	var now := Time.get_unix_time_from_system()
	if now - _last_autosave_unix < AUTOSAVE_MIN_COOLDOWN_SEC:
		return OK
	_last_autosave_unix = now
	return save_slot(AUTOSAVE_SLOT)


func save_slot(slot: int, custom_path: String = "") -> Error:
	_ensure_save_dir()
	var path := custom_path if not custom_path.is_empty() else get_slot_path(slot)
	var payload := capture_state()
	var err := save_atomic(path, payload)
	if err == OK:
		last_error = ""
		if slot == AUTOSAVE_SLOT:
			_last_autosave_unix = Time.get_unix_time_from_system()
		if has_node("/root/AudioManager"):
			AudioManager.play_save()
		save_completed.emit(slot, true, "Saved %s (Year %d)." % [get_slot_display_name(slot), SimulationManager.get_total_ticks()])
	else:
		last_error = "Save failed (error %d)." % err
		save_completed.emit(slot, false, last_error)
	return err


func load_slot(slot: int, custom_path: String = "") -> Error:
	var path := custom_path if not custom_path.is_empty() else get_slot_path(slot)
	var data := _read_json_with_backup(path)
	if data.is_empty():
		var msg := last_error if not last_error.is_empty() else "Save file not found."
		load_completed.emit(slot, false, msg)
		return ERR_FILE_NOT_FOUND if not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".bak") else ERR_PARSE_ERROR

	var v := int(data.get("version", 1))
	if v > SAVE_VERSION:
		last_error = "Save version %d is newer than supported v%d." % [v, SAVE_VERSION]
		load_completed.emit(slot, false, last_error)
		return ERR_FILE_UNRECOGNIZED

	while v < SAVE_VERSION:
		data = _migrate_step(data, v)
		v += 1
		data["version"] = v

	if not _validate_payload(data):
		load_completed.emit(slot, false, last_error)
		return ERR_FILE_CORRUPT

	apply_state(data)
	last_error = ""
	if has_node("/root/AudioManager"):
		AudioManager.play_save()
	load_completed.emit(slot, true, "Loaded %s (Year %d)." % [get_slot_display_name(slot), SimulationManager.get_total_ticks()])
	return OK


func delete_slot(slot: int) -> bool:
	var path := get_slot_path(slot)
	var removed := false
	for p in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			if DirAccess.remove_absolute(ProjectSettings.globalize_path(p)) == OK:
				removed = true
	return removed


func save_atomic(path: String, data: Dictionary) -> Error:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	if not f.store_string(JSON.stringify(data)):
		f.close()
		return ERR_FILE_CANT_WRITE
	f.close()

	var abs_target := ProjectSettings.globalize_path(path)
	var abs_bak := ProjectSettings.globalize_path(path + ".bak")
	var abs_tmp := ProjectSettings.globalize_path(tmp)
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".bak"):
			DirAccess.remove_absolute(abs_bak)
		var bak_err := DirAccess.rename_absolute(abs_target, abs_bak)
		if bak_err != OK:
			push_warning("SaveManager: Could not rotate backup (%d)." % bak_err)
	return DirAccess.rename_absolute(abs_tmp, abs_target)


func capture_state() -> Dictionary:
	var worlds_out: Array = []
	for w in WorldManager.get_all_worlds():
		if w != null:
			worlds_out.append(_serialize_world(w))

	var hist_out: Array = []
	for h in ResourceManager.energy_history:
		hist_out.append(h.duplicate(true))

	var links_out: Array = []
	for lk in WorldManager.world_links:
		links_out.append(lk.duplicate(true))

	return {
		"version": SAVE_VERSION,
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"saved_unix": Time.get_unix_time_from_system(),
		"simulation": {
			"total_ticks": SimulationManager.get_total_ticks(),
			"is_paused": SimulationManager.is_paused(),
			"speed_multiplier": SimulationManager.get_speed_multiplier(),
		},
		"economy": {
			"primordial_energy": ResourceManager.primordial_energy,
			"total_income": ResourceManager.total_income,
			"total_expense": ResourceManager.total_expense,
			"last_energy_delta": ResourceManager.last_energy_delta,
			"energy_history": hist_out,
		},
		"divine": {
			"levels": SimulationManager.divine_levels.duplicate(true),
			"log": Array(SimulationManager.divine_log),
		},
		"worlds": worlds_out,
		"world_links": links_out,
		"network_log": Array(WorldManager.network_log),
	}


func apply_state(data: Dictionary) -> void:
	# 1. Restore Simulation Time
	var sim: Dictionary = data.get("simulation", {})
	SimulationManager.time_system.total_ticks = int(sim.get("total_ticks", 0))
	SimulationManager.time_system.speed_multiplier = clampi(int(sim.get("speed_multiplier", 1)), 1, 4)
	SimulationManager.time_system.is_paused = bool(sim.get("is_paused", true))
	SimulationManager.time_state_changed.emit(SimulationManager.is_paused(), SimulationManager.get_speed_multiplier())

	# 2. Restore Economy
	var econ: Dictionary = data.get("economy", {})
	ResourceManager.primordial_energy = clampf(float(econ.get("primordial_energy", ResourceManager.STARTING_ENERGY)), 0.0, ResourceManager.MAX_ENERGY)
	ResourceManager.total_income = float(econ.get("total_income", ResourceManager.STARTING_ENERGY))
	ResourceManager.total_expense = float(econ.get("total_expense", 0.0))
	ResourceManager.last_energy_delta = float(econ.get("last_energy_delta", 0.0))
	ResourceManager.energy_history.clear()
	for entry in econ.get("energy_history", []):
		if entry is Dictionary:
			ResourceManager.energy_history.append({
				"tick": int(entry.get("tick", 0)),
				"kind": String(entry.get("kind", "income")),
				"amount": float(entry.get("amount", 0.0)),
				"reason": String(entry.get("reason", "")),
				"balance_after": float(entry.get("balance_after", 0.0)),
			})
	ResourceManager.energy_changed.emit(ResourceManager.primordial_energy, ResourceManager.last_energy_delta, "Loaded save")
	ResourceManager.history_updated.emit()

	# 3. Restore Divine state
	var div: Dictionary = data.get("divine", {})
	SimulationManager.divine_levels.clear()
	var lv_dict: Dictionary = div.get("levels", {})
	for pid in DivinePowerSystem.POWER_ORDER:
		SimulationManager.divine_levels[pid] = clampi(int(lv_dict.get(pid, 1)), 1, DivinePowerSystem.MAX_POWER_LEVEL)
	SimulationManager.divine_log.clear()
	for line in div.get("log", []):
		SimulationManager.divine_log.append(String(line))
	SimulationManager.divine_state_changed.emit()

	# 4. Restore Worlds
	WorldManager.reset_to_empty()
	var worlds_arr: Array = data.get("worlds", [])
	for w_raw in worlds_arr:
		if not (w_raw is Dictionary):
			continue
		var w := _deserialize_world(w_raw)
		WorldManager._register_world(w)

	# 5. Restore Interworld Links & Network Log
	WorldManager.world_links.clear()
	for lk in data.get("world_links", []):
		if lk is Dictionary:
			WorldManager.world_links.append({
				"world_a": String(lk.get("world_a", "")),
				"world_b": String(lk.get("world_b", "")),
				"mode": String(lk.get("mode", "Auto")),
				"created_tick": int(lk.get("created_tick", 0)),
				"last_tick": int(lk.get("last_tick", -1)),
				"age_ticks": int(lk.get("age_ticks", 0)),
				"event_count": int(lk.get("event_count", 0)),
				"last_kind": String(lk.get("last_kind", "Link")),
				"last_summary": String(lk.get("last_summary", "")),
			})
	WorldManager.network_log.clear()
	for nl in data.get("network_log", []):
		WorldManager.network_log.append(String(nl))
	WorldManager.links_changed.emit()


func _serialize_world(w: WorldData) -> Dictionary:
	var sp_out: Array = []
	for sp in w.species:
		if sp != null:
			sp_out.append(_serialize_species(sp))

	var civ_out: Array = []
	for c in w.civilizations:
		if c != null:
			civ_out.append(_serialize_civ(c))

	var dis_out: Array = []
	for d in w.active_disasters:
		var dc: Vector2i = d.get("cell", Vector2i(-1, -1))
		dis_out.append({
			"kind": String(d.get("kind", "")),
			"label": String(d.get("label", "")),
			"remaining": int(d.get("remaining", 0)),
			"started_tick": int(d.get("started_tick", 0)),
			"cell": [dc.x, dc.y],
		})

	var map_payload := {}
	if w.map_data != null and not w.map_data.terrain.is_empty():
		map_payload = {
			"size_preset": w.map_data.size_preset,
			"map_w": w.map_data.map_w,
			"map_h": w.map_data.map_h,
			"compressed": true,
			"terrain_b64": _encode_map_bytes(w.map_data.terrain),
			"height_b64": _encode_map_bytes(w.map_data.height),
			"moisture_b64": _encode_map_bytes(w.map_data.moisture),
			"props_b64": _encode_map_bytes(w.map_data.props),
			"edit_count": w.map_data.edit_count,
		}

	return {
		"world_id": w.world_id,
		"world_name": w.world_name,
		"environment_type": w.environment_type,
		"description": w.description,
		"primary_color": w.primary_color.to_html(true),
		"secondary_color": w.secondary_color.to_html(true),
		"atmosphere_color": w.atmosphere_color.to_html(true),
		"radius": w.radius,
		"has_ring": w.has_ring,
		"ring_color": w.ring_color.to_html(true),
		"seed_offset": w.seed_offset,
		"surface_seed": str(w.surface_seed),
		"void_position": [w.void_position.x, w.void_position.y],
		"orbit_bob_amplitude": w.orbit_bob_amplitude,
		"orbit_bob_speed": w.orbit_bob_speed,
		"phase_offset": w.phase_offset,
		"development_status": w.development_status,
		"temperature_label": w.temperature_label,
		"water_label": w.water_label,
		"fertility_label": w.fertility_label,
		"temperature_c": w.temperature_c,
		"water_level": w.water_level,
		"fertility": w.fertility,
		"resources": w.resources.duplicate(true),
		"last_resource_deltas": w.last_resource_deltas.duplicate(true),
		"world_age": w.world_age,
		"population": w.population,
		"is_preview": w.is_preview,
		"map_size_preset": w.map_size_preset,
		"next_species_number": w._next_species_number,
		"next_civ_number": w._next_civ_number,
		"temp_offset_c": w.temp_offset_c,
		"water_offset": w.water_offset,
		"fertility_offset": w.fertility_offset,
		"active_disasters": dis_out,
		"evolution_history": Array(w.evolution_history),
		"civ_history": Array(w.civ_history),
		"species": sp_out,
		"civilizations": civ_out,
		"map_data": map_payload,
	}


func _deserialize_world(d: Dictionary) -> WorldData:
	var w := WorldData.new()
	w.world_id = String(d.get("world_id", ""))
	w.world_name = String(d.get("world_name", "Unnamed World"))
	w.environment_type = String(d.get("environment_type", "Grassland"))
	w.description = String(d.get("description", ""))
	w.primary_color = Color.html(String(d.get("primary_color", "#38856bff")))
	w.secondary_color = Color.html(String(d.get("secondary_color", "#9ead5cff")))
	w.atmosphere_color = Color.html(String(d.get("atmosphere_color", "#73ccf5ff")))
	w.radius = float(d.get("radius", 54.0))
	w.has_ring = bool(d.get("has_ring", false))
	w.ring_color = Color.html(String(d.get("ring_color", "#bfdbff7a")))
	w.seed_offset = float(d.get("seed_offset", 0.0))
	w.surface_seed = int(d.get("surface_seed", "1001"))
	var vp: Array = d.get("void_position", [0.0, 0.0])
	if vp.size() >= 2:
		w.void_position = Vector2(float(vp[0]), float(vp[1]))
	w.orbit_bob_amplitude = float(d.get("orbit_bob_amplitude", 6.0))
	w.orbit_bob_speed = float(d.get("orbit_bob_speed", 0.75))
	w.phase_offset = float(d.get("phase_offset", 0.0))
	w.development_status = String(d.get("development_status", "Dormant"))
	w.temperature_label = String(d.get("temperature_label", "Moderate"))
	w.water_label = String(d.get("water_label", "Medium"))
	w.fertility_label = String(d.get("fertility_label", "High"))
	w.temperature_c = float(d.get("temperature_c", 20.0))
	w.water_level = float(d.get("water_level", 55.0))
	w.fertility = float(d.get("fertility", 80.0))
	w.resources = (d.get("resources", {}) as Dictionary).duplicate(true)
	w.last_resource_deltas = (d.get("last_resource_deltas", {}) as Dictionary).duplicate(true)
	w.world_age = int(d.get("world_age", 0))
	w.population = int(d.get("population", 0))
	w.is_preview = bool(d.get("is_preview", false))
	var raw_preset := String(d.get("map_size_preset", "Classic"))
	w.map_size_preset = raw_preset if WorldMapData.SIZE_PRESETS.has(raw_preset) else "Classic"
	w._next_species_number = int(d.get("next_species_number", 1))
	w._next_civ_number = int(d.get("next_civ_number", 1))
	w.temp_offset_c = float(d.get("temp_offset_c", 0.0))
	w.water_offset = float(d.get("water_offset", 0.0))
	w.fertility_offset = float(d.get("fertility_offset", 0.0))
	for dis in d.get("active_disasters", []):
		if dis is Dictionary:
			var dc_raw: Array = dis.get("cell", [-1, -1])
			var d_cell := Vector2i(int(dc_raw[0]), int(dc_raw[1])) if dc_raw.size() >= 2 else Vector2i(-1, -1)
			var kind_str := String(dis.get("kind", ""))
			w.active_disasters.append({
				"kind": kind_str,
				"label": String(dis.get("label", EnvironmentSystem.get_label(kind_str))),
				"remaining": int(dis.get("remaining", dis.get("ticks_left", 1))),
				"started_tick": int(dis.get("started_tick", 0)),
				"cell": d_cell,
			})
	for eh in d.get("evolution_history", []):
		w.evolution_history.append(String(eh))
	for ch in d.get("civ_history", []):
		w.civ_history.append(String(ch))
	for sr in d.get("species", []):
		if sr is Dictionary:
			w.species.append(_deserialize_species(sr))
	for cr in d.get("civilizations", []):
		if cr is Dictionary:
			w.civilizations.append(_deserialize_civ(cr))

	var mp: Dictionary = d.get("map_data", {})
	if mp.has("terrain_b64"):
		var mw := int(mp.get("map_w", WorldMapData.MAP_W))
		var mh := int(mp.get("map_h", WorldMapData.MAP_H))
		var mpreset := String(mp.get("size_preset", w.map_size_preset))
		var is_comp := bool(mp.get("compressed", false))
		var expected_len := mw * mh
		var md := WorldMapData.new()
		md.map_seed = w.surface_seed
		md.env_type = w.environment_type
		md.configure_dimensions(mw, mh, mpreset)
		md.terrain = _decode_map_bytes(String(mp["terrain_b64"]), expected_len, is_comp)
		md.height = _decode_map_bytes(String(mp.get("height_b64", "")), expected_len, is_comp)
		md.moisture = _decode_map_bytes(String(mp.get("moisture_b64", "")), expected_len, is_comp)
		md.props = _decode_map_bytes(String(mp.get("props_b64", "")), expected_len, is_comp)
		md.edit_count = int(mp.get("edit_count", 0))
		if md.terrain.size() == expected_len and expected_len > 0:
			if md.height.size() != expected_len:
				md.height.resize(expected_len)
			if md.moisture.size() != expected_len:
				md.moisture.resize(expected_len)
			if md.props.size() != expected_len:
				md.props.resize(expected_len)
			w.map_data = md
			w.map_size_preset = md.size_preset

	w.civ_map_dirty = true
	return w


func _encode_map_bytes(raw: PackedByteArray) -> String:
	if raw.is_empty():
		return ""
	return Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_FASTLZ))


func _decode_map_bytes(b64: String, expected_len: int, compressed: bool) -> PackedByteArray:
	if b64.is_empty():
		return PackedByteArray()
	var buf := Marshalls.base64_to_raw(b64)
	if not compressed:
		return buf
	if expected_len <= 0:
		return PackedByteArray()
	return buf.decompress(expected_len, FileAccess.COMPRESSION_FASTLZ)


func _serialize_species(sp: SpeciesData) -> Dictionary:
	var anchors: Array = []
	for a in sp.spawn_anchors:
		anchors.append([a.x, a.y])
	return {
		"species_id": sp.species_id,
		"species_name": sp.species_name,
		"world_id": sp.world_id,
		"archetype": sp.archetype,
		"is_sentient_race": sp.is_sentient_race,
		"fauna_role": sp.fauna_role,
		"color": sp.color.to_html(true),
		"preferred_env": sp.preferred_env,
		"population": sp.population,
		"health": sp.health,
		"lifespan": sp.lifespan,
		"intelligence": sp.intelligence,
		"strength": sp.strength,
		"adaptability": sp.adaptability,
		"reproduction_rate": sp.reproduction_rate,
		"rarity": sp.rarity,
		"evolution_level": sp.evolution_level,
		"creation_cost": sp.creation_cost,
		"last_births": sp.last_births,
		"last_deaths": sp.last_deaths,
		"last_starved": sp.last_starved,
		"last_growth_delta": sp.last_growth_delta,
		"total_births": sp.total_births,
		"total_deaths": sp.total_deaths,
		"last_energy_yield": sp.last_energy_yield,
		"total_energy_harvested": sp.total_energy_harvested,
		"last_adaptation_score": sp.last_adaptation_score,
		"last_processed_tick": sp.last_processed_tick,
		"status_note": sp.status_note,
		"evolution_progress": sp.evolution_progress,
		"last_evo_tick": sp.last_evo_tick,
		"food_efficiency": sp.food_efficiency,
		"cursed_ticks": sp.cursed_ticks,
		"last_mutation_note": sp.last_mutation_note,
		"spawn_anchors": anchors,
	}


func _deserialize_species(d: Dictionary) -> SpeciesData:
	var sp := SpeciesData.new()
	sp.species_id = String(d.get("species_id", ""))
	sp.species_name = String(d.get("species_name", "Unnamed"))
	sp.world_id = String(d.get("world_id", ""))
	sp.archetype = String(d.get("archetype", "Human"))
	sp.is_sentient_race = bool(d.get("is_sentient_race", true))
	sp.fauna_role = String(d.get("fauna_role", ""))
	sp.color = Color.html(String(d.get("color", "#7ce868ff")))
	sp.preferred_env = String(d.get("preferred_env", "Grassland"))
	sp.population = int(d.get("population", 0))
	sp.health = float(d.get("health", 85.0))
	sp.lifespan = float(d.get("lifespan", 50.0))
	sp.intelligence = float(d.get("intelligence", 18.0))
	sp.strength = float(d.get("strength", 30.0))
	sp.adaptability = float(d.get("adaptability", 60.0))
	sp.reproduction_rate = float(d.get("reproduction_rate", 0.14))
	sp.rarity = float(d.get("rarity", 1.0))
	sp.evolution_level = int(d.get("evolution_level", 1))
	sp.creation_cost = float(d.get("creation_cost", 25.0))
	sp.last_births = int(d.get("last_births", 0))
	sp.last_deaths = int(d.get("last_deaths", 0))
	sp.last_starved = int(d.get("last_starved", 0))
	sp.last_growth_delta = int(d.get("last_growth_delta", 0))
	sp.total_births = int(d.get("total_births", 0))
	sp.total_deaths = int(d.get("total_deaths", 0))
	sp.last_energy_yield = float(d.get("last_energy_yield", 0.0))
	sp.total_energy_harvested = float(d.get("total_energy_harvested", 0.0))
	sp.last_adaptation_score = float(d.get("last_adaptation_score", 0.8))
	sp.last_processed_tick = int(d.get("last_processed_tick", -1))
	sp.status_note = String(d.get("status_note", "Stable"))
	sp.evolution_progress = float(d.get("evolution_progress", 0.0))
	sp.last_evo_tick = int(d.get("last_evo_tick", -1))
	sp.food_efficiency = float(d.get("food_efficiency", 0.0))
	sp.cursed_ticks = int(d.get("cursed_ticks", 0))
	sp.last_mutation_note = String(d.get("last_mutation_note", ""))
	for a in d.get("spawn_anchors", []):
		if a is Array and a.size() >= 2:
			sp.spawn_anchors.append(Vector2i(int(a[0]), int(a[1])))
	return sp


func _serialize_civ(c: CivilizationData) -> Dictionary:
	var settles: Array = []
	for s in c.settlements:
		settles.append([s.x, s.y])
	var dists: Array = []
	for d_item in c.districts:
		var dc: Vector2i = d_item.get("cell", Vector2i(0, 0))
		dists.append({
			"t": String(d_item.get("type", "farm")),
			"c": [dc.x, dc.y],
			"e": int(d_item.get("built_era", 1)),
		})
	return {
		"civ_id": c.civ_id,
		"civ_name": c.civ_name,
		"world_id": c.world_id,
		"species_id": c.species_id,
		"species_name": c.species_name,
		"archetype": c.archetype,
		"banner_color": c.banner_color.to_html(true),
		"civ_path": c.civ_path,
		"is_hybrid": c.is_hybrid,
		"parent_civ_ids": Array(c.parent_civ_ids),
		"parent_paths": Array(c.parent_paths),
		"guidance": c.guidance,
		"era": c.era,
		"founded_tick": c.founded_tick,
		"capital_cell": [c.capital_cell.x, c.capital_cell.y],
		"settlements": settles,
		"districts": dists,
		"territory_radius": c.territory_radius,
		"population": c.population,
		"intelligence": c.intelligence,
		"knowledge": c.knowledge,
		"technology": c.technology,
		"culture": c.culture,
		"stability": c.stability,
		"military_strength": c.military_strength,
		"economy": c.economy,
		"at_war_with": Array(c.at_war_with),
		"war_ticks_remaining": c.war_ticks_remaining,
		"status": c.status,
		"collapsed": c.collapsed,
		"last_processed_tick": c.last_processed_tick,
	}


func _deserialize_civ(d: Dictionary) -> CivilizationData:
	var c := CivilizationData.new()
	c.civ_id = String(d.get("civ_id", ""))
	c.civ_name = String(d.get("civ_name", "Unnamed Kingdom"))
	c.world_id = String(d.get("world_id", ""))
	c.species_id = String(d.get("species_id", ""))
	c.species_name = String(d.get("species_name", ""))
	c.archetype = String(d.get("archetype", "Human"))
	c.banner_color = Color.html(String(d.get("banner_color", "#e8c49eff")))
	c.civ_path = String(d.get("civ_path", ""))
	c.is_hybrid = bool(d.get("is_hybrid", false))
	for pc in d.get("parent_civ_ids", []):
		c.parent_civ_ids.append(String(pc))
	for pp in d.get("parent_paths", []):
		c.parent_paths.append(String(pp))
	c.guidance = String(d.get("guidance", "Balanced"))
	c.era = clampi(int(d.get("era", 1)), 1, CivilizationData.MAX_ERA)
	c.founded_tick = int(d.get("founded_tick", 0))
	var cap: Array = d.get("capital_cell", [112, 68])
	if cap.size() >= 2:
		c.capital_cell = Vector2i(int(cap[0]), int(cap[1]))
	for s in d.get("settlements", []):
		if s is Array and s.size() >= 2:
			c.settlements.append(Vector2i(int(s[0]), int(s[1])))
	for dr in d.get("districts", []):
		if dr is Dictionary:
			var dc_raw: Array = dr.get("c", [0, 0])
			if dc_raw.size() >= 2:
				c.districts.append({
					"type": String(dr.get("t", "farm")),
					"cell": Vector2i(int(dc_raw[0]), int(dc_raw[1])),
					"built_era": clampi(int(dr.get("e", 1)), 1, CivilizationData.MAX_ERA),
				})
	c.territory_radius = int(d.get("territory_radius", 12))
	c.population = int(d.get("population", 0))
	c.intelligence = float(d.get("intelligence", 20.0))
	c.knowledge = float(d.get("knowledge", 0.0))
	c.technology = float(d.get("technology", 0.0))
	c.culture = float(d.get("culture", 0.0))
	c.stability = float(d.get("stability", 78.0))
	c.military_strength = float(d.get("military_strength", 10.0))
	c.economy = float(d.get("economy", 10.0))
	for wid in d.get("at_war_with", []):
		c.at_war_with.append(String(wid))
	c.war_ticks_remaining = int(d.get("war_ticks_remaining", 0))
	c.status = String(d.get("status", "Active"))
	c.collapsed = bool(d.get("collapsed", false))
	c.last_processed_tick = int(d.get("last_processed_tick", -1))
	return c


func _read_json_with_backup(path: String) -> Dictionary:
	for candidate in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var raw := FileAccess.get_file_as_string(candidate)
		if raw.is_empty():
			last_error = "Save file is empty."
			continue
		var parser := JSON.new()
		var perr := parser.parse(raw)
		if perr != OK:
			last_error = "Corrupt JSON at line %d: %s" % [parser.get_error_line(), parser.get_error_message()]
			continue
		if parser.data is Dictionary and (parser.data as Dictionary).has("version"):
			var out: Dictionary = parser.data
			out["version"] = int(out["version"])
			return out
		last_error = "Save missing version header."
	return {}


func _migrate_step(data: Dictionary, _from_version: int) -> Dictionary:
	return data


func _validate_payload(data: Dictionary) -> bool:
	for req in ["version", "simulation", "economy", "worlds"]:
		if not data.has(req):
			last_error = "Missing required save section: %s" % req
			return false
	if not (data["worlds"] is Array):
		last_error = "Invalid worlds list in save."
		return false
	return true


func _ensure_save_dir() -> void:
	if not DirAccess.dir_exists_absolute(SAVE_DIR):
		DirAccess.make_dir_recursive_absolute(SAVE_DIR)
