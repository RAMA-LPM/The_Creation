extends Node2D
class_name CreatureOverlay

## Crisp pixel-art wandering creatures synced to the active world's SpeciesData (Layer 5).
## Capped at 120 visible agents so simulation runs smoothly in GL Compatibility even at high pop.
## Visual-only representation: authoritative births, deaths, and death energy live in PopulationSystem.

const MAX_VISIBLE_PER_SPECIES := 30
const MAX_VISIBLE_TOTAL := 120
const ART_W := float(WorldMapData.ART_W)
const ART_H := float(WorldMapData.ART_H)

var _world: WorldData = null
var _agents: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func bind_world(data: WorldData) -> void:
	_world = data
	_agents.clear()
	_sparks.clear()
	_rings.clear()
	if data != null:
		_rng.seed = data.surface_seed + 505
		sync_with_world()
	queue_redraw()


func spawn_bless_ring(cell: Vector2i, col: Color) -> void:
	if _rings.size() >= 16:
		_rings.pop_front()
	var pos := Vector2(
		(float(cell.x) + 0.5) * WorldMapData.CELL_PX,
		(float(cell.y) + 0.5) * WorldMapData.CELL_PX
	)
	_rings.append({
		"pos": pos,
		"radius": 2.5,
		"max_radius": 28.0,
		"life": 0.90,
		"max_life": 0.90,
		"color": col,
	})
	queue_redraw()


func get_active_ring_count() -> int:
	return _rings.size()


func get_visible_agent_count() -> int:
	return _agents.size()


func sync_with_world() -> void:
	if _world == null or _world.map_data == null:
		return

	# Group current agents by species_id
	var by_sp: Dictionary = {}
	for i in range(_agents.size() - 1, -1, -1):
		var sid: String = String(_agents[i]["species_id"])
		if _world.get_species(sid) == null:
			_agents.remove_at(i)
			continue
		if not by_sp.has(sid):
			by_sp[sid] = []
		by_sp[sid].append(i)

	var total_cap_remaining := MAX_VISIBLE_TOTAL
	for sp in _world.species:
		if sp == null:
			continue
		# Scale 1 visible dot roughly per 2-3 population so small groups immediately feel alive
		var desired := 0
		if sp.population > 0:
			desired = mini(MAX_VISIBLE_PER_SPECIES, maxi(1, int(ceil(float(sp.population) / 2.5))))
			desired = mini(desired, total_cap_remaining)
			total_cap_remaining -= desired

		var existing_list: Array = by_sp.get(sp.species_id, [])
		var cur_count := existing_list.size()

		if cur_count < desired:
			for _k in range(desired - cur_count):
				_spawn_agent_for(sp)
		elif cur_count > desired:
			# Remove surplus agents from this species and release golden death sparks
			for r_idx in range(cur_count - desired):
				var target_pos := _find_and_remove_agent(sp.species_id)
				if target_pos != Vector2(-1, -1):
					_push_spark(target_pos, sp.color)
		# Keep curse status synchronized visually
		for ag in _agents:
			if String(ag["species_id"]) == sp.species_id:
				ag["cursed"] = sp.cursed_ticks > 0

	# Drain queued death sparks emitted from abstract simulation ticks
	while not _world.pending_death_sparks.is_empty():
		var ev: Dictionary = _world.pending_death_sparks.pop_front()
		var anchor := _pick_agent_pos_for_species(String(ev.get("species_id", "")))
		if anchor != Vector2(-1, -1):
			_push_spark(anchor, Color("#f6d670"))

	queue_redraw()


func _process(delta: float) -> void:
	if _world == null or not is_visible_in_tree():
		return

	var sim_mult := 0.0
	if not SimulationManager.is_paused():
		sim_mult = float(SimulationManager.get_speed_multiplier())

	var needs_draw := false
	if sim_mult > 0.0 and not _agents.is_empty():
		var step := delta * minf(sim_mult, 3.0)
		for ag in _agents:
			ag["wait"] = float(ag["wait"]) - step
			if float(ag["wait"]) <= 0.0:
				_pick_new_target(ag)
			var pos: Vector2 = ag["pos"]
			var tgt: Vector2 = ag["target"]
			var to_t := tgt - pos
			var dist := to_t.length()
			if dist > 0.5:
				var spd := float(ag["speed"]) * step
				pos += to_t / dist * minf(dist, spd)
				ag["pos"] = pos
				ag["phase"] = float(ag["phase"]) + step * 7.5
				ag["facing"] = -1.0 if to_t.x < -0.1 else 1.0
			else:
				ag["phase"] = 0.0
		needs_draw = true

	if not _sparks.is_empty():
		for i in range(_sparks.size() - 1, -1, -1):
			var sk: Dictionary = _sparks[i]
			sk["life"] = float(sk["life"]) - delta
			var sp_pos: Vector2 = sk["pos"]
			sp_pos.y -= delta * 14.0
			sk["pos"] = sp_pos
			if float(sk["life"]) <= 0.0:
				_sparks.remove_at(i)
		needs_draw = true

	if not _rings.is_empty():
		for i in range(_rings.size() - 1, -1, -1):
			var rg: Dictionary = _rings[i]
			rg["life"] = float(rg["life"]) - delta
			var prog := 1.0 - clampf(float(rg["life"]) / float(rg["max_life"]), 0.0, 1.0)
			rg["radius"] = lerpf(2.5, float(rg["max_radius"]), 1.0 - pow(1.0 - prog, 2.0))
			if float(rg["life"]) <= 0.0:
				_rings.remove_at(i)
		needs_draw = true

	if needs_draw:
		queue_redraw()


func _draw() -> void:
	if _world == null or (_agents.is_empty() and _sparks.is_empty() and _rings.is_empty()):
		return

	# Y-sort copy for proper front/back overlap
	var ordered := _agents.duplicate()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["pos"].y) < float(b["pos"].y)
	)

	for ag in ordered:
		var raw_p: Vector2 = ag["pos"]
		var hop := 0
		if float(ag["phase"]) > 0.0:
			hop = 1 if sin(float(ag["phase"])) > 0.25 else 0
		var px := int(round(raw_p.x))
		var py := int(round(raw_p.y))
		var body_col: Color = ag["color"]
		var arch: String = String(ag.get("archetype", ""))
		var is_race: bool = bool(ag.get("is_race", true))
		var is_cursed: bool = bool(ag.get("cursed", false))
		var head_col := body_col.lightened(0.28)
		var shade_col := body_col.darkened(0.32)
		var shadow_col := Color(0.06, 0.12, 0.10, 0.65)

		if arch == "Dragon":
			# Winged apex wyrm silhouette (wider span + gold crest)
			var wing_flap := 1 if sin(float(ag["phase"]) * 1.4) > 0.0 else 0
			draw_rect(Rect2(px - 2, py, 5, 1), shadow_col)
			draw_rect(Rect2(px - 3, py - 4 - wing_flap, 2, 2), shade_col)
			draw_rect(Rect2(px + 2, py - 4 - wing_flap, 2, 2), shade_col)
			draw_rect(Rect2(px - 1, py - 3 - hop, 3, 3), body_col)
			draw_rect(Rect2(px - 1, py - 5 - hop, 3, 2), head_col)
			draw_rect(Rect2(px, py - 6 - hop, 1, 1), Color(1.0, 0.96, 0.72))
		elif not is_race:
			# Distinct WorldBox-style quadruped / crab animal silhouettes
			if arch == "Crab":
				draw_rect(Rect2(px - 1, py, 3, 1), shadow_col)
				draw_rect(Rect2(px - 1, py - 2 - hop, 3, 2), body_col)
				draw_rect(Rect2(px - 2, py - 3 - hop, 1, 1), head_col)
				draw_rect(Rect2(px + 2, py - 3 - hop, 1, 1), head_col)
			elif arch == "Bear":
				draw_rect(Rect2(px - 2, py, 5, 1), shadow_col)
				draw_rect(Rect2(px - 2, py - 3 - hop, 4, 3), body_col)
				draw_rect(Rect2(px + 1, py - 4 - hop, 2, 2), shade_col)
			elif arch == "Deer":
				draw_rect(Rect2(px - 1, py, 3, 1), shadow_col)
				draw_rect(Rect2(px - 1, py - 2 - hop, 3, 2), body_col)
				draw_rect(Rect2(px + 1, py - 4 - hop, 1, 2), head_col)
				draw_rect(Rect2(px + 1, py - 5 - hop, 2, 1), Color(0.92, 0.86, 0.72))
			elif arch == "Rabbit":
				draw_rect(Rect2(px, py, 2, 1), shadow_col)
				draw_rect(Rect2(px - 1, py - 2 - hop, 2, 2), body_col)
				draw_rect(Rect2(px, py - 3 - hop, 1, 1), head_col)
			else:  # Sheep / Wolf quadruped
				draw_rect(Rect2(px - 1, py, 4, 1), shadow_col)
				draw_rect(Rect2(px - 1, py - 2 - hop, 3, 2), body_col)
				draw_rect(Rect2(px + 2, py - 3 - hop, 1, 2), shade_col)
		else:
			# Contact shadow (1px ground line)
			draw_rect(Rect2(px - 1, py, 3, 1), shadow_col)
			# Crisp 3x4 pixel WorldBox-style humanoid/creature silhouette
			draw_rect(Rect2(px - 1, py - 2 - hop, 3, 2), body_col)
			draw_rect(Rect2(px + 1, py - 2 - hop, 1, 2), shade_col)
			draw_rect(Rect2(px - 1, py - 4 - hop, 2, 2), head_col)
			draw_rect(Rect2(px + 1, py - 4 - hop, 1, 2), body_col)
			if arch == "Demon":
				draw_rect(Rect2(px - 1, py - 5 - hop, 1, 1), Color(0.24, 0.06, 0.08))
				draw_rect(Rect2(px + 1, py - 5 - hop, 1, 1), Color(0.24, 0.06, 0.08))
		if is_cursed:
			draw_rect(Rect2(px, py - 6 - hop, 1, 1), Color(0.86, 0.24, 0.56))

	# Rising Primordial Energy sparks on creature death
	for sk in _sparks:
		var p: Vector2 = sk["pos"]
		var alpha := clampf(float(sk["life"]) / 1.2, 0.0, 1.0)
		var col := Color(0.98, 0.88, 0.45, alpha)
		var core := Color(1.0, 0.98, 0.82, alpha)
		var sx := int(round(p.x))
		var sy := int(round(p.y))
		draw_rect(Rect2(sx - 1, sy, 3, 1), col)
		draw_rect(Rect2(sx, sy - 1, 1, 3), col)
		draw_rect(Rect2(sx, sy, 1, 1), core)

	# Expanding Divine Blessing burst rings
	for rg in _rings:
		var rpos: Vector2 = rg["pos"]
		var ralpha := clampf(float(rg["life"]) / float(rg["max_life"]), 0.0, 1.0)
		var rad := float(rg["radius"])
		var rcol: Color = rg["color"]
		var outer := Color(rcol.r, rcol.g, rcol.b, ralpha * 0.92)
		var inner := Color(1.0, 0.98, 0.88, ralpha * 0.72)
		draw_arc(rpos, rad, 0.0, TAU, 32, outer, 1.6, false)
		draw_arc(rpos, maxf(1.0, rad * 0.62), 0.0, TAU, 24, inner, 1.0, false)
		var rx := int(round(rpos.x))
		var ry := int(round(rpos.y))
		draw_rect(Rect2(rx - 2, ry, 5, 1), inner)
		draw_rect(Rect2(rx, ry - 2, 1, 5), inner)


func _spawn_agent_for(sp: SpeciesData) -> void:
	var spawn_cell := _find_walkable_cell_near(sp)
	var pos := Vector2(
		(float(spawn_cell.x) + 0.5) * WorldMapData.CELL_PX + _rng.randf_range(-1.5, 1.5),
		(float(spawn_cell.y) + 0.5) * WorldMapData.CELL_PX + _rng.randf_range(-1.5, 1.5)
	)
	var ag := {
		"species_id": sp.species_id,
		"archetype": sp.archetype,
		"is_race": sp.is_sentient_race,
		"cursed": sp.cursed_ticks > 0,
		"preferred_env": sp.preferred_env,
		"color": sp.color,
		"pos": pos,
		"target": pos,
		"speed": _rng.randf_range(5.0, 9.5),
		"wait": _rng.randf_range(0.1, 1.2),
		"phase": 0.0,
		"facing": 1.0,
	}
	_pick_new_target(ag)
	_agents.append(ag)


func _pick_new_target(ag: Dictionary) -> void:
	var pos: Vector2 = ag["pos"]
	var cur_cell := Vector2i(int(pos.x / WorldMapData.CELL_PX), int(pos.y / WorldMapData.CELL_PX))
	var aquatic := String(ag["preferred_env"]) == "Ocean"

	for _attempt in range(8):
		var dx := _rng.randi_range(-10, 10)
		var dy := _rng.randi_range(-8, 8)
		var nx := clampi(cur_cell.x + dx, 2, WorldMapData.MAP_W - 3)
		var ny := clampi(cur_cell.y + dy, 3, WorldMapData.MAP_H - 3)
		if _is_cell_walkable(nx, ny, aquatic):
			ag["target"] = Vector2(
				(float(nx) + 0.5) * WorldMapData.CELL_PX,
				(float(ny) + 0.5) * WorldMapData.CELL_PX
			)
			ag["wait"] = _rng.randf_range(1.4, 3.8)
			return
	ag["target"] = pos
	ag["wait"] = 1.6


func _find_walkable_cell_near(sp: SpeciesData) -> Vector2i:
	var aquatic := sp.preferred_env == "Ocean"
	if not sp.spawn_anchors.is_empty():
		var anchor: Vector2i = sp.spawn_anchors[_rng.randi_range(0, sp.spawn_anchors.size() - 1)]
		for _i in range(12):
			var nx := clampi(anchor.x + _rng.randi_range(-6, 6), 2, WorldMapData.MAP_W - 3)
			var ny := clampi(anchor.y + _rng.randi_range(-6, 6), 3, WorldMapData.MAP_H - 3)
			if _is_cell_walkable(nx, ny, aquatic):
				return Vector2i(nx, ny)
		return anchor

	for _i in range(40):
		var rx := _rng.randi_range(18, WorldMapData.MAP_W - 19)
		var ry := _rng.randi_range(16, WorldMapData.MAP_H - 17)
		if _is_cell_walkable(rx, ry, aquatic):
			return Vector2i(rx, ry)
	return Vector2i(WorldMapData.MAP_W / 2, WorldMapData.MAP_H / 2)


func _is_cell_walkable(cx: int, cy: int, aquatic: bool) -> bool:
	if _world == null or _world.map_data == null:
		return false
	var t := _world.map_data.get_terrain(cx, cy)
	if t == WorldMapData.Terrain.LAVA:
		return false
	if aquatic:
		return t != WorldMapData.Terrain.DEEP_OCEAN and t != WorldMapData.Terrain.MOUNTAIN and t != WorldMapData.Terrain.SNOW
	return not WorldMapData.is_water(t) and t != WorldMapData.Terrain.MOUNTAIN and t != WorldMapData.Terrain.SNOW


func _find_and_remove_agent(sid: String) -> Vector2:
	for i in range(_agents.size() - 1, -1, -1):
		if String(_agents[i]["species_id"]) == sid:
			var p: Vector2 = _agents[i]["pos"]
			_agents.remove_at(i)
			return p
	return Vector2(-1, -1)


func _pick_agent_pos_for_species(sid: String) -> Vector2:
	for ag in _agents:
		if String(ag["species_id"]) == sid:
			return ag["pos"]
	if not _agents.is_empty():
		return _agents[0]["pos"]
	return Vector2(-1, -1)


func _push_spark(pos: Vector2, _col: Color) -> void:
	if _sparks.size() >= 24:
		_sparks.pop_front()
	_sparks.append({
		"pos": pos + Vector2(0, -4),
		"life": 1.2,
	})
