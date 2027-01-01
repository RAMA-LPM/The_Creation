extends RefCounted
class_name WorldMapData

## Layered organic WorldBox-style surface map data with dynamic size presets
## (Classic 224x136 up to Titanic 512x320 logical cells).
## Art canvas is (map_w * 4) x (map_h * 4) rendered with crisp nearest filter.
## Pure data + deterministic generation + fast localized brush editing.

const MAP_W := 224
const MAP_H := 136
const CELL_PX := 4
const ART_W := MAP_W * CELL_PX  # 896 (Classic default)
const ART_H := MAP_H * CELL_PX  # 544 (Classic default)

const SIZE_ORDER: Array[String] = ["Classic", "Standard", "Large", "Titanic"]
const SIZE_PRESETS: Dictionary = {
	"Classic": {
		"w": 224,
		"h": 136,
		"cost": 0.0,
		"label": "Classic (224×136)",
		"max_settlements": 5,
		"max_agents": 120,
		"pop_mult": 1.0,
		"desc": "Compact island realm",
	},
	"Standard": {
		"w": 320,
		"h": 200,
		"cost": 0.0,
		"label": "Standard (320×200)",
		"max_settlements": 7,
		"max_agents": 180,
		"pop_mult": 1.35,
		"desc": "Balanced continent (2.1× area)",
	},
	"Large": {
		"w": 416,
		"h": 260,
		"cost": 12.0,
		"label": "Large (416×260)",
		"max_settlements": 9,
		"max_agents": 240,
		"pop_mult": 1.75,
		"desc": "Vast empires & seas (3.5× area, +12 E)",
	},
	"Titanic": {
		"w": 512,
		"h": 320,
		"cost": 20.0,
		"label": "Titanic (512×320)",
		"max_settlements": 12,
		"max_agents": 300,
		"pop_mult": 2.25,
		"desc": "Epic PC-scale world (5.4× area, +20 E)",
	},
}

enum Terrain {
	DEEP_OCEAN = 0,
	CLOSE_OCEAN = 1,
	SHALLOW_WATER = 2,
	SAND = 3,
	PLAINS = 4,
	FERTILE_GRASS = 5,
	FOREST_FLOOR = 6,
	SOIL = 7,
	HILLS = 8,
	MOUNTAIN = 9,
	SNOW = 10,
	OASIS_WATER = 11,
	ICE_SHELF = 12,
	MESA = 13,
	LAVA = 14,
}

enum Prop {
	NONE = 0,
	OAK_SMALL = 1,
	OAK_LARGE = 2,
	PINE = 3,
	PINE_SNOW = 4,
	PALM = 5,
	CACTUS = 6,
	BUSH = 7,
	FLOWERS = 8,
	BOULDER = 9,
	ORE_IRON = 10,
	ORE_GOLD = 11,
}

const BRUSH_RADII: Array[int] = [2, 5, 9]
const BRUSH_COSTS: Array[float] = [1.0, 2.0, 4.0]

var size_preset: String = "Classic"
var map_w: int = MAP_W
var map_h: int = MAP_H
var map_seed: int = 1001
var env_type: String = "Grassland"
var terrain: PackedByteArray = PackedByteArray()
var height: PackedByteArray = PackedByteArray()
var moisture: PackedByteArray = PackedByteArray()
var props: PackedByteArray = PackedByteArray()
var edit_count: int = 0


static func get_size_names() -> Array[String]:
	return SIZE_ORDER.duplicate()


static func get_size_preset(preset_name: String) -> Dictionary:
	if SIZE_PRESETS.has(preset_name):
		return SIZE_PRESETS[preset_name]
	return SIZE_PRESETS["Classic"]


static func get_size_dims(preset_name: String) -> Vector2i:
	var p := get_size_preset(preset_name)
	return Vector2i(int(p["w"]), int(p["h"]))


static func get_size_cost(preset_name: String) -> float:
	var p := get_size_preset(preset_name)
	return float(p["cost"])


static func get_size_label(preset_name: String) -> String:
	var p := get_size_preset(preset_name)
	return String(p["label"])


func configure_dimensions(w: int, h: int, preset_name: String = "Classic") -> void:
	map_w = maxi(64, w)
	map_h = maxi(64, h)
	size_preset = preset_name if SIZE_PRESETS.has(preset_name) else "Classic"


func get_art_w() -> int:
	return map_w * CELL_PX


func get_art_h() -> int:
	return map_h * CELL_PX


func generate(seed_value: int, environment: String, preset_name: String = "Classic") -> void:
	map_seed = seed_value
	env_type = environment
	size_preset = preset_name if SIZE_PRESETS.has(preset_name) else "Classic"
	var dims := get_size_dims(size_preset)
	map_w = dims.x
	map_h = dims.y
	edit_count = 0

	var total := map_w * map_h
	terrain.resize(total)
	height.resize(total)
	moisture.resize(total)
	props.resize(total)
	props.fill(Prop.NONE)

	# Gently scale noise frequencies on larger maps so continents & bays stay grand, not noisy
	var scale_ratio := float(map_w) / float(MAP_W)
	var freq_scale := sqrt(float(MAP_W) / float(map_w))

	# Domain warp noises give organic bays, peninsulas, straits, and archipelagos (like WorldBox)
	var warp_x := FastNoiseLite.new()
	warp_x.seed = seed_value + 101
	warp_x.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	warp_x.fractal_type = FastNoiseLite.FRACTAL_FBM
	warp_x.fractal_octaves = 3
	warp_x.frequency = 0.016 * freq_scale

	var warp_y := FastNoiseLite.new()
	warp_y.seed = seed_value + 307
	warp_y.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	warp_y.fractal_type = FastNoiseLite.FRACTAL_FBM
	warp_y.fractal_octaves = 3
	warp_y.frequency = 0.016 * freq_scale

	var elev_noise := FastNoiseLite.new()
	elev_noise.seed = seed_value
	elev_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	elev_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	elev_noise.fractal_octaves = 5
	elev_noise.fractal_gain = 0.52
	elev_noise.frequency = 0.017 * freq_scale

	var ridge_noise := FastNoiseLite.new()
	ridge_noise.seed = seed_value + 1999
	ridge_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ridge_noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridge_noise.fractal_octaves = 4
	ridge_noise.frequency = 0.022 * freq_scale

	var moist_noise := FastNoiseLite.new()
	moist_noise.seed = seed_value + 7919
	moist_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	moist_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	moist_noise.fractal_octaves = 3
	moist_noise.frequency = 0.024 * freq_scale

	var sea_bias := -0.06
	var falloff := 1.24
	var ridge_weight := 0.08
	var warp_amp := 18.0
	match env_type:
		"Ocean":
			sea_bias = -0.22
			falloff = 0.88
			ridge_weight = 0.09
			warp_amp = 24.0
		"Desert":
			sea_bias = -0.02
			falloff = 1.20
			ridge_weight = 0.09
			warp_amp = 16.0
		"Mountain":
			sea_bias = -0.04
			falloff = 1.20
			ridge_weight = 0.16
			warp_amp = 16.0
		"Frozen Land":
			sea_bias = -0.05
			falloff = 1.18
			ridge_weight = 0.12
			warp_amp = 20.0
		"Forest":
			sea_bias = -0.05
			falloff = 1.22
			ridge_weight = 0.06
			warp_amp = 20.0
		_:  # Grassland
			sea_bias = -0.06
			falloff = 1.22
			ridge_weight = 0.08
			warp_amp = 20.0

	warp_amp *= scale_ratio
	for y in range(map_h):
		var ny := (float(y) / float(map_h - 1)) * 2.0 - 1.0
		var row := y * map_w
		for x in range(map_w):
			var nx := (float(x) / float(map_w - 1)) * 2.0 - 1.0
			var wx := float(x) + warp_x.get_noise_2d(float(x), float(y)) * warp_amp
			var wy := float(y) + warp_y.get_noise_2d(float(x), float(y)) * warp_amp

			# Smooth continent falloff keeps islands framed by sapphire ocean on all 4 sides
			var edge_x := clampf((absf(nx) - 0.78) / 0.22, 0.0, 1.0)
			var edge_y := clampf((absf(ny) - 0.74) / 0.26, 0.0, 1.0)
			var edge_drop := maxf(edge_x, edge_y)
			var dist := sqrt(nx * nx * 0.94 + ny * ny * 1.16)
			var mask := clampf(1.0 - pow(dist, 2.25) * falloff, -0.95, 1.0)
			var base_n := elev_noise.get_noise_2d(wx, wy)
			var ridge_n := (ridge_noise.get_noise_2d(wx * 0.9, wy * 0.9) * 0.5 + 0.5)
			var elev := base_n * 0.52 + mask * 0.44 + sea_bias - edge_drop * edge_drop * 0.55
			if elev > 0.16:
				elev += (ridge_n - 0.42) * ridge_weight
			if env_type == "Mountain" and elev > 0.10:
				elev += 0.09 * ridge_n

			# Normalize height to 0..255 cleanly (sea level ~105, peaks ~235)
			var h_norm := clampf((elev + 0.52) / 1.24, 0.0, 1.0)
			var h_byte := int(round(h_norm * 255.0))
			var m_norm := clampf(moist_noise.get_noise_2d(wx * 1.05, wy * 1.05) * 0.5 + 0.5, 0.0, 1.0)
			var m_byte := int(round(m_norm * 255.0))

			var idx := row + x
			height[idx] = h_byte
			moisture[idx] = m_byte
			terrain[idx] = _classify_terrain(env_type, elev, m_norm)

	# Secondary pass: ensure tiny inland coastal pools become oasis springs in Desert
	if env_type == "Desert":
		_carve_desert_oases()

	# Populate organic Y-sorted vegetation & geology props using deterministic cell hashes
	_populate_all_props()


func _classify_terrain(environment: String, elev: float, moist: float) -> int:
	match environment:
		"Desert":
			if elev < -0.20:
				return Terrain.DEEP_OCEAN
			if elev < -0.09:
				return Terrain.CLOSE_OCEAN
			if elev < -0.02:
				return Terrain.SHALLOW_WATER
			if elev > 0.50:
				return Terrain.MOUNTAIN
			if elev > 0.31:
				return Terrain.MESA
			if elev > 0.23 and moist < 0.46:
				return Terrain.MESA
			if moist > 0.72 and elev < 0.17:
				return Terrain.FERTILE_GRASS
			return Terrain.SAND

		"Frozen Land":
			if elev < -0.20:
				return Terrain.DEEP_OCEAN
			if elev < -0.08:
				return Terrain.CLOSE_OCEAN
			if elev < -0.01:
				return Terrain.ICE_SHELF if moist > 0.36 else Terrain.SHALLOW_WATER
			if elev > 0.46:
				return Terrain.SNOW
			if elev > 0.31:
				return Terrain.MOUNTAIN
			if elev > 0.20:
				return Terrain.HILLS
			if elev < 0.06:
				return Terrain.SOIL if moist < 0.44 else Terrain.SNOW
			if moist > 0.52:
				return Terrain.FOREST_FLOOR
			return Terrain.SNOW if moist > 0.42 else Terrain.SOIL

		"Mountain":
			if elev < -0.20:
				return Terrain.DEEP_OCEAN
			if elev < -0.09:
				return Terrain.CLOSE_OCEAN
			if elev < -0.01:
				return Terrain.SHALLOW_WATER
			if elev < 0.03:
				return Terrain.SAND
			if elev > 0.54:
				return Terrain.SNOW
			if elev > 0.34:
				return Terrain.MOUNTAIN
			if elev > 0.21:
				return Terrain.HILLS
			if moist > 0.56:
				return Terrain.FOREST_FLOOR
			if moist > 0.36:
				return Terrain.PLAINS
			return Terrain.FERTILE_GRASS

		"Forest":
			if elev < -0.20:
				return Terrain.DEEP_OCEAN
			if elev < -0.08:
				return Terrain.CLOSE_OCEAN
			if elev < -0.01:
				return Terrain.SHALLOW_WATER
			if elev < 0.035:
				return Terrain.SAND
			if elev > 0.58:
				return Terrain.SNOW
			if elev > 0.43:
				return Terrain.MOUNTAIN
			if elev > 0.32:
				return Terrain.HILLS
			if moist > 0.32:
				return Terrain.FOREST_FLOOR
			if moist > 0.20:
				return Terrain.PLAINS
			return Terrain.FERTILE_GRASS

		"Ocean":
			if elev < -0.19:
				return Terrain.DEEP_OCEAN
			if elev < -0.07:
				return Terrain.CLOSE_OCEAN
			if elev < 0.04:
				return Terrain.SHALLOW_WATER
			if elev < 0.10:
				return Terrain.SAND
			if elev > 0.44:
				return Terrain.MOUNTAIN
			if elev > 0.32:
				return Terrain.HILLS
			if moist > 0.56:
				return Terrain.FOREST_FLOOR
			return Terrain.PLAINS if moist > 0.30 else Terrain.FERTILE_GRASS

		_:  # Grassland (iconic WorldBox lush continent with compact mountain spine)
			if elev < -0.20:
				return Terrain.DEEP_OCEAN
			if elev < -0.08:
				return Terrain.CLOSE_OCEAN
			if elev < -0.01:
				return Terrain.SHALLOW_WATER
			if elev < 0.04:
				return Terrain.SAND
			if elev > 0.56:
				return Terrain.SNOW
			if elev > 0.39:
				return Terrain.MOUNTAIN
			if elev > 0.28:
				return Terrain.HILLS
			if moist > 0.58:
				return Terrain.FOREST_FLOOR
			if moist > 0.34:
				return Terrain.PLAINS
			return Terrain.FERTILE_GRASS


func _carve_desert_oases() -> void:
	var max_oases := clampi(int(round(4.0 * float(map_w) / float(MAP_W))), 4, 10)
	var count := 0
	for y in range(18, map_h - 18):
		for x in range(20, map_w - 20):
			if count >= max_oases:
				return
			var idx := y * map_w + x
			if terrain[idx] == Terrain.FERTILE_GRASS and moisture[idx] > 205:
				var h_roll := _cell_hash(x, y, 77)
				if h_roll % 97 == 0:
					_stamp_oasis_pool(x, y, 3 + (h_roll % 2))
					count += 1


func _stamp_oasis_pool(cx: int, cy: int, rad: int) -> void:
	for dy in range(-rad - 2, rad + 3):
		for dx in range(-rad - 2, rad + 3):
			var nx := cx + dx
			var ny := cy + dy
			if not in_bounds(nx, ny):
				continue
			var d := sqrt(float(dx * dx + dy * dy))
			var idx := ny * map_w + nx
			if d <= float(rad):
				terrain[idx] = Terrain.OASIS_WATER
				height[idx] = 104
			elif d <= float(rad) + 2.2:
				if terrain[idx] == Terrain.SAND:
					terrain[idx] = Terrain.FERTILE_GRASS
					height[idx] = 116


func _populate_all_props() -> void:
	for y in range(map_h):
		for x in range(map_w):
			props[y * map_w + x] = _pick_prop_for_cell(x, y)


func _pick_prop_for_cell(x: int, y: int) -> int:
	if x < 2 or x >= map_w - 2 or y < 3 or y >= map_h - 2:
		return Prop.NONE
	var t := terrain[y * map_w + x]
	var h := _cell_hash(x, y, 13)
	var r := float(h % 1000) / 1000.0

	match t:
		Terrain.FOREST_FLOOR:
			# Lush clustered WorldBox canopy, leaving tiny sunlit clearings
			if (x + y) % 2 == 0 or r < 0.04:
				return Prop.NONE
			if _near_water(x, y, 1):
				return Prop.BUSH if r < 0.35 else Prop.NONE
			if env_type == "Frozen Land":
				if r < 0.16:
					return Prop.PINE_SNOW
				if r < 0.24:
					return Prop.BOULDER
				return Prop.NONE
			if env_type == "Forest":
				if r < 0.14:
					return Prop.OAK_LARGE
				if r < 0.24:
					return Prop.PINE if (h >> 3) % 3 == 0 else Prop.OAK_SMALL
				if r < 0.265:
					return Prop.BUSH
				return Prop.NONE
			# Grassland / Mountain / Ocean wooded groves
			if r < 0.11:
				return Prop.OAK_LARGE if (h >> 4) % 2 == 0 else Prop.OAK_SMALL
			if r < 0.15:
				return Prop.PINE
			if r < 0.17:
				return Prop.BUSH
			return Prop.NONE

		Terrain.PLAINS:
			if r < 0.011:
				return Prop.OAK_SMALL
			if r < 0.022:
				return Prop.BUSH
			if r < 0.042:
				return Prop.FLOWERS
			if r < 0.046:
				return Prop.BOULDER
			return Prop.NONE

		Terrain.FERTILE_GRASS:
			if env_type == "Desert":
				if _near_terrain(x, y, Terrain.OASIS_WATER, 2) and r < 0.14:
					return Prop.PALM
				if r < 0.03:
					return Prop.BUSH
				return Prop.NONE
			if r < 0.008:
				return Prop.OAK_LARGE
			if r < 0.020:
				return Prop.BUSH
			if r < 0.052:
				return Prop.FLOWERS
			return Prop.NONE

		Terrain.SAND:
			if env_type == "Desert":
				if r < 0.013:
					return Prop.CACTUS
				if r < 0.020:
					return Prop.BOULDER
				return Prop.NONE
			if env_type == "Ocean" or env_type == "Grassland":
				if r < 0.012 and _near_water(x, y, 2) and _cell_hash(x, y, 5) % 3 == 0:
					return Prop.PALM
			return Prop.NONE

		Terrain.HILLS:
			if r < 0.018:
				return Prop.BOULDER
			if r < 0.026:
				return Prop.ORE_IRON
			if r < 0.030:
				return Prop.ORE_GOLD
			if r < 0.042 and env_type != "Desert":
				return Prop.PINE_SNOW if env_type == "Frozen Land" else Prop.PINE
			return Prop.NONE

		Terrain.MOUNTAIN:
			if r < 0.014:
				return Prop.ORE_IRON
			if r < 0.019:
				return Prop.ORE_GOLD
			return Prop.NONE

		Terrain.MESA:
			if r < 0.015:
				return Prop.BOULDER
			if r < 0.022:
				return Prop.ORE_GOLD
			return Prop.NONE

		Terrain.SNOW:
			if env_type == "Frozen Land":
				if height[y * map_w + x] < 156:
					if r < 0.022:
						return Prop.PINE_SNOW
					if r < 0.028:
						return Prop.BOULDER
			return Prop.NONE

		Terrain.SOIL:
			if r < 0.016:
				return Prop.BOULDER
			if r < 0.026:
				return Prop.BUSH
			return Prop.NONE

		_:
			return Prop.NONE


func paint_circle(cx: int, cy: int, radius: int, brush_terrain: int) -> Dictionary:
	var min_x := maxi(0, cx - radius)
	var max_x := mini(map_w - 1, cx + radius)
	var min_y := maxi(0, cy - radius)
	var max_y := mini(map_h - 1, cy + radius)
	var r2 := float(radius * radius) + 0.35
	var changed := 0

	for y in range(min_y, max_y + 1):
		var dy := float(y - cy)
		for x in range(min_x, max_x + 1):
			var dx := float(x - cx)
			if dx * dx + dy * dy > r2:
				continue
			var idx := y * map_w + x
			var target_h := _default_height_for_terrain(brush_terrain, x, y)
			if terrain[idx] != brush_terrain or abs(int(height[idx]) - target_h) > 12:
				terrain[idx] = brush_terrain
				height[idx] = clampi(int(lerpf(float(height[idx]), float(target_h), 0.72)), 0, 255)
				changed += 1

	if changed > 0:
		edit_count += changed
		# Refresh props in painted area (plus 1 cell border so shore palms/trees stay consistent)
		var p_min_x := maxi(0, min_x - 1)
		var p_max_x := mini(map_w - 1, max_x + 1)
		var p_min_y := maxi(0, min_y - 1)
		var p_max_y := mini(map_h - 1, max_y + 1)
		for py in range(p_min_y, p_max_y + 1):
			for px in range(p_min_x, p_max_x + 1):
				props[py * map_w + px] = _pick_prop_for_cell(px, py)

	var pad := 7
	var d_x := maxi(0, min_x - pad)
	var d_y := maxi(0, min_y - pad)
	var d_w := mini(map_w, max_x + pad + 1) - d_x
	var d_h := mini(map_h, max_y + pad + 1) - d_y
	return {
		"changed": changed,
		"dirty": Rect2i(d_x, d_y, maxi(0, d_w), maxi(0, d_h)),
	}


func _default_height_for_terrain(t: int, x: int, y: int) -> int:
	var jitter := (_cell_hash(x, y, 29) % 15) - 7
	match t:
		Terrain.DEEP_OCEAN:
			return 44 + jitter
		Terrain.CLOSE_OCEAN:
			return 74 + jitter
		Terrain.SHALLOW_WATER:
			return 96 + jitter
		Terrain.OASIS_WATER:
			return 102 + jitter
		Terrain.ICE_SHELF:
			return 104 + jitter
		Terrain.SAND:
			return 112 + jitter
		Terrain.PLAINS:
			return 126 + jitter
		Terrain.FERTILE_GRASS:
			return 128 + jitter
		Terrain.FOREST_FLOOR:
			return 132 + jitter
		Terrain.SOIL:
			return 122 + jitter
		Terrain.HILLS:
			return 166 + jitter * 2
		Terrain.MESA:
			return 182 + jitter * 2
		Terrain.MOUNTAIN:
			return 208 + jitter * 2
		Terrain.SNOW:
			return 236 + jitter
		Terrain.LAVA:
			return 192 + jitter
		_:
			return 124


func stamp_volcano_crater(cx: int, cy: int, rad: int = 5) -> Dictionary:
	var min_x := maxi(0, cx - rad - 3)
	var max_x := mini(map_w - 1, cx + rad + 3)
	var min_y := maxi(0, cy - rad - 3)
	var max_y := mini(map_h - 1, cy + rad + 3)
	var changed := 0
	for y in range(min_y, max_y + 1):
		var dy := float(y - cy)
		for x in range(min_x, max_x + 1):
			var dx := float(x - cx)
			var d := sqrt(dx * dx + dy * dy)
			var idx := y * map_w + x
			if d <= float(rad) * 0.56:
				terrain[idx] = Terrain.LAVA
				height[idx] = 198
				props[idx] = Prop.NONE
				changed += 1
			elif d <= float(rad):
				terrain[idx] = Terrain.MOUNTAIN
				height[idx] = 212
				props[idx] = Prop.NONE
				changed += 1
			elif d <= float(rad) + 1.8 and not is_water(terrain[idx]):
				terrain[idx] = Terrain.SOIL
				height[idx] = maxi(130, height[idx])
				props[idx] = Prop.NONE
				changed += 1
	if changed > 0:
		edit_count += changed
	var pad := 7
	var d_x := maxi(0, min_x - pad)
	var d_y := maxi(0, min_y - pad)
	var d_w := mini(map_w, max_x + pad + 1) - d_x
	var d_h := mini(map_h, max_y + pad + 1) - d_y
	return {"changed": changed, "dirty": Rect2i(d_x, d_y, maxi(0, d_w), maxi(0, d_h))}


func stamp_flood_pool(cx: int, cy: int, rad: int = 6) -> Dictionary:
	var min_x := maxi(0, cx - rad)
	var max_x := mini(map_w - 1, cx + rad)
	var min_y := maxi(0, cy - rad)
	var max_y := mini(map_h - 1, cy + rad)
	var changed := 0
	for y in range(min_y, max_y + 1):
		var dy := float(y - cy)
		for x in range(min_x, max_x + 1):
			var dx := float(x - cx)
			var d := sqrt(dx * dx + dy * dy)
			if d <= float(rad):
				var idx := y * map_w + x
				if terrain[idx] != Terrain.MOUNTAIN and terrain[idx] != Terrain.LAVA:
					terrain[idx] = Terrain.SHALLOW_WATER if d > float(rad) * 0.45 else Terrain.CLOSE_OCEAN
					height[idx] = 90
					props[idx] = Prop.NONE
					changed += 1
	if changed > 0:
		edit_count += changed
	var pad := 7
	var d_x := maxi(0, min_x - pad)
	var d_y := maxi(0, min_y - pad)
	var d_w := mini(map_w, max_x + pad + 1) - d_x
	var d_h := mini(map_h, max_y + pad + 1) - d_y
	return {"changed": changed, "dirty": Rect2i(d_x, d_y, maxi(0, d_w), maxi(0, d_h))}


func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and x < map_w and y >= 0 and y < map_h


func get_terrain(x: int, y: int) -> int:
	if not in_bounds(x, y):
		return Terrain.DEEP_OCEAN
	return terrain[y * map_w + x]


func get_height(x: int, y: int) -> int:
	if not in_bounds(x, y):
		return 32
	return height[y * map_w + x]


static func is_water(t: int) -> bool:
	return (
		t == Terrain.DEEP_OCEAN
		or t == Terrain.CLOSE_OCEAN
		or t == Terrain.SHALLOW_WATER
		or t == Terrain.OASIS_WATER
	)


static func is_highland(t: int) -> bool:
	return t == Terrain.HILLS or t == Terrain.MOUNTAIN or t == Terrain.MESA or t == Terrain.SNOW


func _near_water(x: int, y: int, rad: int) -> bool:
	for dy in range(-rad, rad + 1):
		for dx in range(-rad, rad + 1):
			if in_bounds(x + dx, y + dy) and is_water(terrain[(y + dy) * map_w + (x + dx)]):
				return true
	return false


func _near_terrain(x: int, y: int, target: int, rad: int) -> bool:
	for dy in range(-rad, rad + 1):
		for dx in range(-rad, rad + 1):
			if in_bounds(x + dx, y + dy) and terrain[(y + dy) * map_w + (x + dx)] == target:
				return true
	return false


func _cell_hash(x: int, y: int, salt: int) -> int:
	var n: int = (x * 374761393 + y * 668265263 + map_seed * 1442695041 + salt * 2246822519) & 0x7FFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7FFFFFFF
	return n ^ (n >> 16)
