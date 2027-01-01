extends Node2D
class_name CreatureOverlay

## Crisp pixel-art living creatures synced to SpeciesData & CivilizationData.
## Behaviors:
##   - Sentient races gather near settlements and march toward battlefields during wars
##   - Herbivores spot nearby predators & dash away with a tiny '!' alert emote
##   - Predators prowl toward prey and trigger brief clash sparks on proximity
##   - Joy/birth sparkles, cursed markers, idle breathing bob, distinct race & fauna silhouettes
## Visual-only representation: authoritative births, deaths, and energy live in PopulationSystem.

const MAX_VISIBLE_PER_SPECIES := 40
const MAX_VISIBLE_TOTAL := 120
const SPRITE_SIZE := 16
const SPRITE_PATHS: Dictionary = {
	"Human": "res://assets/sprites/creatures/human.png",
	"Orc": "res://assets/sprites/creatures/orc.png",
	"Elf": "res://assets/sprites/creatures/elf.png",
	"Dwarf": "res://assets/sprites/creatures/dwarf.png",
	"Demon": "res://assets/sprites/creatures/demon.png",
	"Dragon": "res://assets/sprites/creatures/dragon.png",
	"Sheep": "res://assets/sprites/creatures/sheep.png",
	"Rabbit": "res://assets/sprites/creatures/rabbit.png",
	"Griffin": "res://assets/sprites/creatures/griffin.png",
	"Clockwork Hound": "res://assets/sprites/creatures/clockwork_hound.png",
	"Deer": "res://assets/sprites/creatures/deer.png",
	"Wolf": "res://assets/sprites/creatures/wolf.png",
	"Unicorn": "res://assets/sprites/creatures/unicorn.png",
	"Spore Chimera": "res://assets/sprites/creatures/spore_chimera.png",
	"Camel": "res://assets/sprites/creatures/camel.png",
	"Scorpion": "res://assets/sprites/creatures/scorpion.png",
	"Phoenix": "res://assets/sprites/creatures/phoenix.png",
	"Glass Beetle": "res://assets/sprites/creatures/glass_beetle.png",
	"Mountain Goat": "res://assets/sprites/creatures/mountain_goat.png",
	"Bear": "res://assets/sprites/creatures/bear.png",
	"Roc": "res://assets/sprites/creatures/roc.png",
	"Core Golem": "res://assets/sprites/creatures/core_golem.png",
	"Crab": "res://assets/sprites/creatures/crab.png",
	"Manta Ray": "res://assets/sprites/creatures/manta_ray.png",
	"Leviathan": "res://assets/sprites/creatures/leviathan.png",
	"Aether Jelly": "res://assets/sprites/creatures/aether_jelly.png",
	"Arctic Fox": "res://assets/sprites/creatures/arctic_fox.png",
	"Polar Bear": "res://assets/sprites/creatures/polar_bear.png",
	"Frost Wyrm": "res://assets/sprites/creatures/frost_wyrm.png",
	"Cryo-Simulacrum": "res://assets/sprites/creatures/cryo_simulacrum.png",
}
const SMALL_FAUNA: Array[String] = ["Crab", "Rabbit", "Glass Beetle", "Scorpion"]
const FLYING_OR_SWIM: Array[String] = [
	"Dragon", "Griffin", "Phoenix", "Roc", "Manta Ray", "Leviathan",
	"Frost Wyrm", "Aether Jelly", "Cryo-Simulacrum",
]

var _world: WorldData = null
var _map_w: int = WorldMapData.MAP_W
var _map_h: int = WorldMapData.MAP_H
var _max_visible_total: int = MAX_VISIBLE_TOTAL
var _view_bounds: Rect2 = Rect2()
var _agents: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _textures: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _behavior_timer: float = 0.0
var _clash_cooldown: float = 0.0


func _ready() -> void:
	_rng.randomize()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preload_sprites()


func _preload_sprites() -> void:
	for k in SPRITE_PATHS.keys():
		var path: String = String(SPRITE_PATHS[k])
		if ResourceLoader.exists(path):
			var tex := load(path) as Texture2D
			if tex != null:
				_textures[k] = tex


func _get_sprite_texture(arch: String, is_race: bool) -> Texture2D:
	if _textures.is_empty():
		_preload_sprites()
	if _textures.has(arch):
		return _textures[arch] as Texture2D
	if is_race:
		return _textures.get("Human", null) as Texture2D
	return _textures.get("Sheep", null) as Texture2D


func bind_world(data: WorldData) -> void:
	_world = data
	_agents.clear()
	_sparks.clear()
	_rings.clear()
	_behavior_timer = 0.0
	_clash_cooldown = 0.0
	if data != null:
		var dims := data.get_map_dims()
		_map_w = dims.x
		_map_h = dims.y
		_max_visible_total = data.get_max_visible_agents()
		_rng.seed = data.surface_seed + 505
		sync_with_world()
	queue_redraw()


func set_view_bounds(art_rect: Rect2) -> void:
	_view_bounds = art_rect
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

	var total_cap_remaining := _max_visible_total
	var per_sp_cap := maxi(MAX_VISIBLE_PER_SPECIES, int(round(float(_max_visible_total) / 4.0)))
	for sp in _world.species:
		if sp == null:
			continue
		var desired := 0
		if sp.population > 0:
			desired = mini(per_sp_cap, maxi(1, int(ceil(float(sp.population) / 2.5))))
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
				var fc := Vector2i(clampi(int(flee_tgt.x / WorldMapData.CELL_PX), 2, _map_w - 3), clampi(int(flee_tgt.y / WorldMapData.CELL_PX), 3, _map_h - 3))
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

	var use_cull := _view_bounds.size.x > 0.0 and _view_bounds.size.y > 0.0
	var cull_rect := _view_bounds.grow(28.0)
	var ordered: Array[Dictionary] = []
	if use_cull:
		for ag in _agents:
			if cull_rect.has_point(ag["pos"]):
				ordered.append(ag)
	else:
		ordered = _agents.duplicate()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["pos"].y) < float(b["pos"].y)
	)

	for ag in ordered:
		var raw_p: Vector2 = ag["pos"]
		var phase := float(ag["phase"])
		var idle_t := float(ag.get("idle_t", 0.0))
		var px := int(round(raw_p.x))
		var py := int(round(raw_p.y))
		var arch: String = String(ag.get("archetype", ""))
		var is_race: bool = bool(ag.get("is_race", true))
		var is_cursed: bool = bool(ag.get("cursed", false))
		var facing := -1.0 if float(ag.get("facing", 1.0)) < 0.0 else 1.0
		var shadow_col := Color(0.06, 0.11, 0.10, 0.42)

		var tex := _get_sprite_texture(arch, is_race)
		var frame_idx := 0
		if arch in FLYING_OR_SWIM:
			frame_idx = int(floor((phase + idle_t) * 1.15)) % 4
		elif phase > 0.0:
			var walk_step := int(floor(phase * 1.2)) % 4
			frame_idx = [2, 0, 3, 1][walk_step]
		else:
			frame_idx = 1 if sin(idle_t * 1.1) > 0.45 else 0

		# Grounded elliptical contact shadow offset slightly SE (top-left sun)
		if arch in SMALL_FAUNA:
			draw_rect(Rect2(px - 2, py - 1, 6, 2), shadow_col)
		elif arch == "Dragon":
			draw_rect(Rect2(px - 4, py + 1, 9, 2), Color(0.04, 0.08, 0.10, 0.34))
		else:
			draw_rect(Rect2(px - 3, py - 1, 7, 2), shadow_col)

		if tex != null:
			var src := Rect2(float(frame_idx * SPRITE_SIZE), 0.0, float(SPRITE_SIZE), float(SPRITE_SIZE))
			var tint := Color(1.0, 0.80, 0.90, 1.0) if is_cursed else Color.WHITE
			draw_set_transform(Vector2(float(px), float(py)), 0.0, Vector2(facing, 1.0))
			draw_texture_rect_region(tex, Rect2(-8.0, -14.0, float(SPRITE_SIZE), float(SPRITE_SIZE)), src, tint, false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_rect(Rect2(px - 2, py - 4, 4, 4), ag["color"])

		# Status emotes cleanly above head (flee '!', war clash, joy sparkle, curse diamond)
		var emote := String(ag.get("emote", ""))
		var ey := py - (16 if (is_race or arch == "Dragon") else 12)
		if is_cursed:
			draw_rect(Rect2(px, ey, 2, 2), Color(0.92, 0.24, 0.62))
		elif emote == "flee":
			draw_rect(Rect2(px, ey - 3, 1, 3), Color(1.0, 0.34, 0.28))
			draw_rect(Rect2(px, ey + 1, 1, 1), Color(1.0, 0.92, 0.42))
		elif emote == "war" or emote == "fight":
			draw_rect(Rect2(px - 1, ey - 1, 3, 1), Color(1.0, 0.42, 0.24))
			draw_rect(Rect2(px, ey - 2, 1, 3), Color(1.0, 0.92, 0.48))
		elif emote == "joy":
			draw_rect(Rect2(px - 1, ey, 3, 1), Color(1.0, 0.88, 0.36))
			draw_rect(Rect2(px, ey - 1, 1, 3), Color(1.0, 0.98, 0.72))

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
				var gx := clampi(sc.x + _rng.randi_range(-7, 7), 2, _map_w - 3)
				var gy := clampi(sc.y + _rng.randi_range(-6, 6), 3, _map_h - 3)
				if _is_cell_walkable(gx, gy, aquatic):
					ag["target"] = Vector2((float(gx) + 0.5) * WorldMapData.CELL_PX, (float(gy) + 0.5) * WorldMapData.CELL_PX)
					ag["wait"] = _rng.randf_range(1.2, 3.2)
					return

	for _attempt in range(8):
		var dx := _rng.randi_range(-10, 10)
		var dy := _rng.randi_range(-8, 8)
		var nx := clampi(cur_cell.x + dx, 2, _map_w - 3)
		var ny := clampi(cur_cell.y + dy, 3, _map_h - 3)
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
			var nx := clampi(anchor.x + _rng.randi_range(-6, 6), 2, _map_w - 3)
			var ny := clampi(anchor.y + _rng.randi_range(-6, 6), 3, _map_h - 3)
			if _is_cell_walkable(nx, ny, aquatic):
				return Vector2i(nx, ny)
		return anchor

	for _i in range(40):
		var rx := _rng.randi_range(18, _map_w - 19)
		var ry := _rng.randi_range(16, _map_h - 17)
		if _is_cell_walkable(rx, ry, aquatic):
			return Vector2i(rx, ry)
	return Vector2i(_map_w / 2, _map_h / 2)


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
