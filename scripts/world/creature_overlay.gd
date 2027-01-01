extends Node2D
class_name CreatureOverlay

## Crisp pixel-art living creatures synced to SpeciesData & CivilizationData.
## Behaviors:
##   - Sentient races gather near settlements and march toward battlefields during wars
##   - Herbivores spot nearby predators & dash away with a tiny '!' alert emote
##   - Predators prowl toward prey and trigger brief clash sparks on proximity
##   - Joy/birth sparkles, cursed markers, idle breathing bob, distinct race & fauna silhouettes
## Visual-only representation: authoritative births, deaths, and energy live in PopulationSystem.

const MAX_VISIBLE_PER_SPECIES := 30
const MAX_VISIBLE_TOTAL := 120
const ART_W := float(WorldMapData.ART_W)
const ART_H := float(WorldMapData.ART_H)

var _world: WorldData = null
var _agents: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _behavior_timer: float = 0.0
var _clash_cooldown: float = 0.0


func _ready() -> void:
	_rng.randomize()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func bind_world(data: WorldData) -> void:
	_world = data
	_agents.clear()
	_sparks.clear()
	_rings.clear()
	_behavior_timer = 0.0
	_clash_cooldown = 0.0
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
		"max_radius": 52.0,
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
			for _r in range(cur_count - desired):
				var target_pos := _find_and_remove_agent(sp.species_id)
				if target_pos != Vector2(-1, -1):
					_push_spark(target_pos, sp.color)

		for ag in _agents:
			if String(ag["species_id"]) == sp.species_id:
				ag["cursed"] = sp.cursed_ticks > 0
				if sp.last_births > 0 and float(ag.get("emote_timer", 0.0)) <= 0.0 and _rng.randf() < 0.08:
					ag["emote"] = "joy"
					ag["emote_timer"] = 1.6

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
	_clash_cooldown = maxf(0.0, _clash_cooldown - delta)

	if sim_mult > 0.0 and not _agents.is_empty():
		var step := delta * minf(sim_mult, 3.0)
		_behavior_timer -= step
		if _behavior_timer <= 0.0:
			_behavior_timer = 0.45
			_run_social_interactions()

		for ag in _agents:
			ag["wait"] = float(ag["wait"]) - step
			ag["emote_timer"] = maxf(0.0, float(ag.get("emote_timer", 0.0)) - delta)
			if float(ag["emote_timer"]) <= 0.0:
				ag["emote"] = ""
			if float(ag["wait"]) <= 0.0:
				_pick_new_target(ag)

			var pos: Vector2 = ag["pos"]
			var tgt: Vector2 = ag["target"]
			var to_t := tgt - pos
			var dist := to_t.length()
			if dist > 0.5:
				var boost := 1.45 if String(ag.get("emote", "")) == "flee" else (1.2 if String(ag.get("emote", "")) == "war" else 1.0)
				var spd := float(ag["speed"]) * boost * step
				pos += to_t / dist * minf(dist, spd)
				ag["pos"] = pos
				ag["phase"] = float(ag["phase"]) + step * (10.5 if boost > 1.2 else 7.8)
				ag["facing"] = -1.0 if to_t.x < -0.1 else 1.0
			else:
				ag["phase"] = 0.0
				ag["idle_t"] = float(ag.get("idle_t", 0.0)) + step * 2.8
		needs_draw = true

	if not _sparks.is_empty():
		for i in range(_sparks.size() - 1, -1, -1):
			var sk: Dictionary = _sparks[i]
			sk["life"] = float(sk["life"]) - delta
			var sp_pos: Vector2 = sk["pos"]
			sp_pos.y -= delta * float(sk.get("vy", 14.0))
			sp_pos.x += float(sk.get("vx", 0.0)) * delta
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


func _run_social_interactions() -> void:
	# Lightweight predator/prey flee + chase + tiny battle sparks
	var preds: Array[Dictionary] = []
	for ag in _agents:
		if String(ag.get("role", "")) == "predator":
			preds.append(ag)
	if preds.is_empty():
		return

	for ag in _agents:
		if String(ag.get("role", "")) != "herbivore":
			continue
		var hp: Vector2 = ag["pos"]
		for pr in preds:
			var pp: Vector2 = pr["pos"]
			var d := hp.distance_to(pp)
			if d < 44.0 and d > 0.1:
				var away := (hp - pp) / d
				var flee_tgt := hp + away * 34.0
				var fc := Vector2i(clampi(int(flee_tgt.x / WorldMapData.CELL_PX), 2, WorldMapData.MAP_W - 3), clampi(int(flee_tgt.y / WorldMapData.CELL_PX), 3, WorldMapData.MAP_H - 3))
				if _is_cell_walkable(fc.x, fc.y, String(ag["preferred_env"]) == "Ocean"):
					ag["target"] = Vector2((float(fc.x) + 0.5) * WorldMapData.CELL_PX, (float(fc.y) + 0.5) * WorldMapData.CELL_PX)
					ag["wait"] = 1.1
				ag["emote"] = "flee"
				ag["emote_timer"] = 1.2
				if d < 16.0 and _clash_cooldown <= 0.0:
					_clash_cooldown = 0.9
					_push_clash_spark(hp.lerp(pp, 0.5), Color("#ff8838"))
					pr["emote"] = "fight"
					pr["emote_timer"] = 0.8
				break


func _draw() -> void:
	if _world == null or (_agents.is_empty() and _sparks.is_empty() and _rings.is_empty()):
		return

	var ordered := _agents.duplicate()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["pos"].y) < float(b["pos"].y)
	)

	for ag in ordered:
		var raw_p: Vector2 = ag["pos"]
		var phase := float(ag["phase"])
		var hop := 0
		if phase > 0.0:
			hop = 1 if sin(phase) > 0.25 else 0
		elif sin(float(ag.get("idle_t", 0.0))) > 0.65:
			hop = 1  # gentle idle breathe bob
		var px := int(round(raw_p.x))
		var py := int(round(raw_p.y))
		var body_col: Color = ag["color"]
		var arch: String = String(ag.get("archetype", ""))
		var is_race: bool = bool(ag.get("is_race", true))
		var is_cursed: bool = bool(ag.get("cursed", false))
		var head_col := body_col.lightened(0.28)
		var shade_col := body_col.darkened(0.32)
		var shadow_col := Color(0.05, 0.10, 0.10, 0.68)
		var facing := int(float(ag.get("facing", 1.0)))

		if arch == "Dragon":
			var wing_flap := 1 if sin(phase * 1.4 + raw_p.x * 0.2) > 0.0 else 0
			draw_rect(Rect2(px - 2, py, 5, 1), shadow_col)
			draw_rect(Rect2(px - 4, py - 5 - wing_flap, 3, 2), shade_col)
			draw_rect(Rect2(px + 2, py - 5 - wing_flap, 3, 2), shade_col)
			draw_rect(Rect2(px - 1, py - 3 - hop, 3, 3), body_col)
			draw_rect(Rect2(px - 1, py - 6 - hop, 3, 3), head_col)
			draw_rect(Rect2(px, py - 7 - hop, 1, 1), Color(1.0, 0.96, 0.72))
		elif not is_race:
			var shape := SpeciesData.get_fauna_shape(arch)
			var tier := SpeciesData.get_fauna_tier(arch)
			var pulse_f := 1 if sin(phase * 1.4 + raw_p.x * 0.1 + float(ag.get("idle_t", 0.0))) > 0.0 else 0
			match shape:
				"crab":
					draw_rect(Rect2(px - 2, py, 5, 1), shadow_col)
					draw_rect(Rect2(px - 1, py - 2 - hop, 3, 2), body_col)
					draw_rect(Rect2(px - 2, py - 3 - hop, 1, 1), head_col)
					draw_rect(Rect2(px + 2, py - 3 - hop, 1, 1), head_col)
				"bulky":
					draw_rect(Rect2(px - 2, py, 5, 1), shadow_col)
					draw_rect(Rect2(px - 2, py - 3 - hop, 4, 3), body_col)
					draw_rect(Rect2(px + facing, py - 4 - hop, 2, 2), shade_col)
				"antler":
					draw_rect(Rect2(px - 2, py, 5, 1), shadow_col)
					draw_rect(Rect2(px - 1, py - 2 - hop, 3, 2), body_col)
					draw_rect(Rect2(px + facing, py - 4 - hop, 1, 2), head_col)
					draw_rect(Rect2(px + facing, py - 5 - hop, 2, 1), Color(0.94, 0.88, 0.72))
				"camel":
					draw_rect(Rect2(px - 2, py, 5, 1), shadow_col)
					draw_rect(Rect2(px - 2, py - 2 - hop, 4, 2), body_col)
					draw_rect(Rect2(px - 1, py - 4 - hop, 2, 2), shade_col)
					draw_rect(Rect2(px + 2 * facing, py - 4 - hop, 1, 2), head_col)
				"glider":
					draw_rect(Rect2(px - 2, py, 5, 1), Color(0.06, 0.16, 0.28, 0.45))
					draw_rect(Rect2(px - 3, py - 2 - pulse_f, 7, 1), body_col)
					draw_rect(Rect2(px - 1, py - 3 - pulse_f, 3, 2), head_col)
					draw_rect(Rect2(px, py - 1 - pulse_f, 1, 2), shade_col)
				"winged":
					draw_rect(Rect2(px - 2, py + 1, 5, 1), shadow_col)
					draw_rect(Rect2(px - 4, py - 5 - pulse_f, 3, 2), head_col)
					draw_rect(Rect2(px + 2, py - 5 - pulse_f, 3, 2), head_col)
					draw_rect(Rect2(px - 1, py - 4 - hop, 3, 3), body_col)
					draw_rect(Rect2(px, py - 6 - hop, 1, 2), Color(1.0, 0.94, 0.56))
				"horned_mystic":
					draw_rect(Rect2(px - 2, py, 5, 1), shadow_col)
					draw_rect(Rect2(px - 2, py - 2 - hop, 4, 2), body_col)
					draw_rect(Rect2(px + facing, py - 4 - hop, 2, 2), head_col)
					draw_rect(Rect2(px + 2 * facing, py - 6 - hop, 1, 2), Color(0.84, 0.58, 1.0))
					if pulse_f == 1:
						draw_rect(Rect2(px + 2 * facing, py - 7 - hop, 1, 1), Color(1.0, 0.96, 1.0))
				"serpent":
					draw_rect(Rect2(px - 3, py, 7, 1), shadow_col)
					draw_rect(Rect2(px - 3, py - 2 - pulse_f, 2, 2), shade_col)
					draw_rect(Rect2(px - 1, py - 3 + pulse_f, 2, 2), body_col)
					draw_rect(Rect2(px + 1, py - 4 - pulse_f, 2, 3), head_col)
					draw_rect(Rect2(px + 2, py - 5 - pulse_f, 1, 1), Color(0.92, 1.0, 1.0))
				"construct":
					draw_rect(Rect2(px - 2, py, 5, 1), shadow_col)
					draw_rect(Rect2(px - 2, py - 4 - hop, 5, 4), shade_col)
					draw_rect(Rect2(px - 1, py - 3 - hop, 3, 2), body_col)
					draw_rect(Rect2(px, py - 3 - hop, 1, 1), Color(1.0, 0.86, 0.34) if pulse_f == 0 else Color(0.42, 0.94, 1.0))
				"mutant":
					draw_rect(Rect2(px - 2, py, 5, 1), shadow_col)
					draw_rect(Rect2(px - 2, py - 3 - hop, 4, 3), shade_col)
					draw_rect(Rect2(px - 1, py - 5 - hop, 3, 2), body_col)
					draw_rect(Rect2(px - 2 + pulse_f, py - 6 - hop, 1, 1), Color(0.68, 1.0, 0.56))
					draw_rect(Rect2(px + 2 - pulse_f, py - 6 - hop, 1, 1), Color(0.68, 1.0, 0.56))
				"crystal":
					draw_rect(Rect2(px - 2, py, 4, 1), shadow_col)
					draw_rect(Rect2(px, py - 5 - hop, 1, 4), head_col)
					draw_rect(Rect2(px - 2, py - 3 - hop, 5, 2), body_col)
					draw_rect(Rect2(px, py - 4 - hop, 1, 1), Color(1.0, 1.0, 1.0) if pulse_f == 1 else head_col)
				"jelly":
					draw_rect(Rect2(px - 2, py - 5 - pulse_f, 5, 2), Color(body_col.r, body_col.g, body_col.b, 0.85))
					draw_rect(Rect2(px - 1, py - 6 - pulse_f, 3, 1), head_col)
					draw_rect(Rect2(px - 1, py - 3 - pulse_f, 1, 3), Color(0.55, 0.95, 1.0, 0.78))
					draw_rect(Rect2(px + 1, py - 3 - pulse_f, 1, 2), Color(0.85, 0.65, 1.0, 0.78))
				"hopper":
					draw_rect(Rect2(px, py, 2, 1), shadow_col)
					draw_rect(Rect2(px - 1, py - 2 - hop, 2, 2), body_col)
					draw_rect(Rect2(px, py - 3 - hop, 1, 1), head_col)
				_:
					draw_rect(Rect2(px - 1, py, 4, 1), shadow_col)
					draw_rect(Rect2(px - 1, py - 2 - hop, 3, 2), body_col)
					draw_rect(Rect2(px + 2 * facing, py - 3 - hop, 1, 2), shade_col)
			if tier == "Mythical" and pulse_f == 1:
				draw_rect(Rect2(px, py - 7 - hop, 1, 1), Color(1.0, 0.92, 0.45, 0.85))
			elif tier == "Experimental":
				draw_rect(Rect2(px - 2, py - 5 - hop, 1, 1), Color(0.42, 0.96, 1.0, 0.78))
		else:
			# Crisp 4x5 humanoid/race silhouette with distinctive racial cues!
			draw_rect(Rect2(px - 2, py, 5, 1), shadow_col)
			draw_rect(Rect2(px - 1, py - 3 - hop, 3, 3), body_col)
			draw_rect(Rect2(px + 1, py - 3 - hop, 1, 3), shade_col)
			draw_rect(Rect2(px - 1, py - 5 - hop, 3, 2), head_col)
			# Racial silhouette flair
			match arch:
				"Demon":
					draw_rect(Rect2(px - 1, py - 6 - hop, 1, 1), Color(0.28, 0.06, 0.08))
					draw_rect(Rect2(px + 1, py - 6 - hop, 1, 1), Color(0.28, 0.06, 0.08))
				"Elf":
					draw_rect(Rect2(px - 2, py - 5 - hop, 1, 1), head_col)
					draw_rect(Rect2(px + 2, py - 5 - hop, 1, 1), head_col)
				"Dwarf":
					draw_rect(Rect2(px - 1, py - 4 - hop, 3, 1), Color(0.76, 0.56, 0.34))
				"Orc":
					draw_rect(Rect2(px - 1, py - 3 - hop, 3, 1), Color(0.92, 0.92, 0.82))

		# Status emotes above head (flee '!', war clash, joy sparkle, curse diamond)
		var emote := String(ag.get("emote", ""))
		if is_cursed:
			draw_rect(Rect2(px, py - 8 - hop, 1, 1), Color(0.90, 0.24, 0.62))
		elif emote == "flee":
			draw_rect(Rect2(px, py - 9 - hop, 1, 2), Color(1.0, 0.34, 0.28))
			draw_rect(Rect2(px, py - 6 - hop, 1, 1), Color(1.0, 0.92, 0.42))
		elif emote == "war" or emote == "fight":
			draw_rect(Rect2(px - 1, py - 8 - hop, 3, 1), Color(1.0, 0.42, 0.24))
			draw_rect(Rect2(px, py - 9 - hop, 1, 3), Color(1.0, 0.92, 0.48))
		elif emote == "joy":
			draw_rect(Rect2(px, py - 8 - hop, 1, 1), Color(1.0, 0.88, 0.36))

	# Rising Primordial Energy / combat sparks
	for sk in _sparks:
		var p: Vector2 = sk["pos"]
		var max_l := maxf(0.1, float(sk.get("max_life", 1.2)))
		var alpha := clampf(float(sk["life"]) / max_l, 0.0, 1.0)
		var base_c: Color = sk.get("color", Color(0.98, 0.88, 0.45))
		var col := Color(base_c.r, base_c.g, base_c.b, alpha)
		var core := Color(1.0, 0.98, 0.86, alpha)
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
		"role": sp.fauna_role,
		"cursed": sp.cursed_ticks > 0,
		"preferred_env": sp.preferred_env,
		"color": sp.color,
		"pos": pos,
		"target": pos,
		"speed": _rng.randf_range(11.0, 19.5),
		"wait": _rng.randf_range(0.1, 1.2),
		"phase": 0.0,
		"idle_t": _rng.randf_range(0.0, TAU),
		"facing": 1.0,
		"emote": "",
		"emote_timer": 0.0,
	}
	_pick_new_target(ag)
	_agents.append(ag)


func _pick_new_target(ag: Dictionary) -> void:
	var pos: Vector2 = ag["pos"]
	var cur_cell := Vector2i(int(pos.x / WorldMapData.CELL_PX), int(pos.y / WorldMapData.CELL_PX))
	var aquatic := String(ag["preferred_env"]) == "Ocean"

	# Sentient races gather near settlements or march to war midpoints!
	if bool(ag.get("is_race", false)) and _world != null and not _world.civilizations.is_empty():
		var sid := String(ag["species_id"])
		for c in _world.civilizations:
			if c == null or c.collapsed or c.species_id != sid:
				continue
			if not c.at_war_with.is_empty() and _rng.randf() < 0.35:
				var enemy := _world.get_civ(c.at_war_with[0])
				if enemy != null and not enemy.collapsed:
					var mid_cell := Vector2i(
						int(round(lerpf(float(c.capital_cell.x), float(enemy.capital_cell.x), _rng.randf_range(0.35, 0.65)))),
						int(round(lerpf(float(c.capital_cell.y), float(enemy.capital_cell.y), _rng.randf_range(0.35, 0.65))))
					)
					if _is_cell_walkable(mid_cell.x, mid_cell.y, aquatic):
						ag["target"] = Vector2((float(mid_cell.x) + 0.5) * WorldMapData.CELL_PX, (float(mid_cell.y) + 0.5) * WorldMapData.CELL_PX)
						ag["wait"] = _rng.randf_range(1.6, 3.0)
						ag["emote"] = "war"
						ag["emote_timer"] = 2.0
						return
			if not c.settlements.is_empty() and _rng.randf() < 0.62:
				var sc: Vector2i = c.settlements[_rng.randi_range(0, c.settlements.size() - 1)]
				var gx := clampi(sc.x + _rng.randi_range(-7, 7), 2, WorldMapData.MAP_W - 3)
				var gy := clampi(sc.y + _rng.randi_range(-6, 6), 3, WorldMapData.MAP_H - 3)
				if _is_cell_walkable(gx, gy, aquatic):
					ag["target"] = Vector2((float(gx) + 0.5) * WorldMapData.CELL_PX, (float(gy) + 0.5) * WorldMapData.CELL_PX)
					ag["wait"] = _rng.randf_range(1.2, 3.2)
					return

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
			ag["wait"] = _rng.randf_range(1.2, 3.6)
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
	if _sparks.size() >= 28:
		_sparks.pop_front()
	_sparks.append({
		"pos": pos + Vector2(0, -4),
		"life": 1.2,
		"max_life": 1.2,
		"vy": 14.0,
		"vx": 0.0,
		"color": Color(0.98, 0.88, 0.45),
	})


func _push_clash_spark(pos: Vector2, col: Color) -> void:
	if _sparks.size() >= 28:
		_sparks.pop_front()
	_sparks.append({
		"pos": pos + Vector2(0, -2),
		"life": 0.45,
		"max_life": 0.45,
		"vy": 8.0,
		"vx": _rng.randf_range(-10.0, 10.0),
		"color": col,
	})
