extends RefCounted
class_name SurfaceGenerator

## Pure deterministic 2D biome map generator (56x34 tiles) for World View.
## 56x34 x 16px = 896x544px fits 1280x720 MapViewport at exact 1x integer pixel zoom.
## Separate from rendering so seeds can be swept and verified headlessly.

const MAP_WIDTH := 56
const MAP_HEIGHT := 34

# Atlas tile coordinates matching assets/tiles/world_biome_tiles.png (8x2 grid, 16x16 px)
const TILE_DEEP_OCEAN := Vector2i(0, 0)
const TILE_SHALLOW_WATER := Vector2i(1, 0)
const TILE_SAND := Vector2i(2, 0)
const TILE_GRASS := Vector2i(3, 0)
const TILE_FOREST := Vector2i(4, 0)
const TILE_MOUNTAIN := Vector2i(5, 0)
const TILE_SNOW := Vector2i(6, 0)
const TILE_ICE_SHELF := Vector2i(7, 0)

const TILE_DESERT_SAND := Vector2i(0, 1)
const TILE_MESA := Vector2i(1, 1)
const TILE_FLOWER_MEADOW := Vector2i(2, 1)
const TILE_PINE_FOREST := Vector2i(3, 1)
const TILE_SNOW_PEAK := Vector2i(4, 1)
const TILE_OASIS := Vector2i(5, 1)
const TILE_FERTILE_PLAINS := Vector2i(6, 1)
const TILE_TUNDRA := Vector2i(7, 1)


static func generate_map(seed_value: int, env_type: String) -> Array[Vector2i]:
	var elev_noise := FastNoiseLite.new()
	elev_noise.seed = seed_value
	elev_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	elev_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	elev_noise.fractal_octaves = 4
	elev_noise.frequency = 0.068

	var moist_noise := FastNoiseLite.new()
	moist_noise.seed = seed_value + 7919
	moist_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	moist_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	moist_noise.fractal_octaves = 3
	moist_noise.frequency = 0.085

	var detail_rng := RandomNumberGenerator.new()
	detail_rng.seed = seed_value + 31337

	var sea_bias := 0.0
	var island_falloff := 1.05
	match env_type:
		"Ocean":
			sea_bias = -0.16
			island_falloff = 0.72
		"Desert":
			sea_bias = 0.06
			island_falloff = 1.02
		"Mountain":
			sea_bias = 0.09
			island_falloff = 1.08
		"Frozen Land":
			sea_bias = 0.03
			island_falloff = 1.02
		"Forest":
			sea_bias = 0.05
			island_falloff = 1.06
		_:
			sea_bias = 0.04
			island_falloff = 1.05

	var cells: Array[Vector2i] = []
	cells.resize(MAP_WIDTH * MAP_HEIGHT)

	for y in range(MAP_HEIGHT):
		var ny := (float(y) / float(MAP_HEIGHT - 1)) * 2.0 - 1.0
		for x in range(MAP_WIDTH):
			var nx := (float(x) / float(MAP_WIDTH - 1)) * 2.0 - 1.0
			var dist := sqrt(nx * nx * 0.96 + ny * ny * 1.12)
			var mask := clampf(1.0 - pow(dist, 2.15) * island_falloff, -0.85, 1.0)
			var elev := elev_noise.get_noise_2d(float(x), float(y)) * 0.56 + mask * 0.42 + sea_bias
			var moist := moist_noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var roll := detail_rng.randf()

			cells[y * MAP_WIDTH + x] = _pick_tile(env_type, elev, moist, roll)

	return cells


static func _pick_tile(env_type: String, elev: float, moist: float, roll: float) -> Vector2i:
	match env_type:
		"Desert":
			if elev < -0.02:
				return TILE_DEEP_OCEAN if elev < -0.14 else TILE_SHALLOW_WATER
			if elev < 0.05:
				return TILE_SAND
			if elev > 0.44:
				return TILE_MESA
			if elev > 0.34 and moist < 0.42:
				return TILE_MESA
			if moist > 0.72 and elev < 0.20:
				return TILE_OASIS
			return TILE_DESERT_SAND if roll > 0.20 else TILE_SAND

		"Frozen Land":
			if elev < -0.12:
				return TILE_DEEP_OCEAN
			if elev < 0.0:
				return TILE_ICE_SHELF if moist > 0.40 else TILE_SHALLOW_WATER
			if elev < 0.09:
				return TILE_TUNDRA
			if elev > 0.58 or (elev > 0.48 and roll > 0.80):
				return TILE_SNOW_PEAK
			if elev > 0.38:
				return TILE_MOUNTAIN
			if moist > 0.55 and elev < 0.28:
				return TILE_PINE_FOREST
			return TILE_SNOW if roll > 0.28 else TILE_TUNDRA

		"Mountain":
			if elev < -0.12:
				return TILE_DEEP_OCEAN
			if elev < -0.01:
				return TILE_SHALLOW_WATER
			if elev < 0.05:
				return TILE_SAND
			if elev > 0.56 or (elev > 0.44 and roll > 0.78):
				return TILE_SNOW_PEAK
			if elev > 0.27:
				return TILE_MOUNTAIN
			if moist > 0.56:
				return TILE_PINE_FOREST
			return TILE_FERTILE_PLAINS if roll > 0.35 else TILE_GRASS

		"Forest":
			if elev < -0.12:
				return TILE_DEEP_OCEAN
			if elev < -0.01:
				return TILE_SHALLOW_WATER
			if elev < 0.06:
				return TILE_SAND
			if elev > 0.58 or (elev > 0.48 and roll > 0.80):
				return TILE_SNOW_PEAK
			if elev > 0.37:
				return TILE_MOUNTAIN
			if moist > 0.38:
				return TILE_FOREST if roll > 0.32 else TILE_PINE_FOREST
			return TILE_GRASS if roll > 0.25 else TILE_FLOWER_MEADOW

		"Ocean":
			if elev < -0.08:
				return TILE_DEEP_OCEAN
			if elev < 0.04:
				return TILE_SHALLOW_WATER
			if elev < 0.11:
				return TILE_SAND
			if elev > 0.36:
				return TILE_MOUNTAIN
			if moist > 0.56:
				return TILE_FOREST
			return TILE_GRASS if roll > 0.22 else TILE_FLOWER_MEADOW

		_:  # Grassland
			if elev < -0.12:
				return TILE_DEEP_OCEAN
			if elev < -0.01:
				return TILE_SHALLOW_WATER
			if elev < 0.06:
				return TILE_SAND
			if elev > 0.58 or (elev > 0.48 and roll > 0.80):
				return TILE_SNOW_PEAK
			if elev > 0.38:
				return TILE_MOUNTAIN
			if moist > 0.62:
				return TILE_FOREST
			if moist > 0.42:
				return TILE_GRASS if roll > 0.16 else TILE_FLOWER_MEADOW
			return TILE_FERTILE_PLAINS
