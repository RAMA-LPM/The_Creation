extends RefCounted
class_name WorldMapRenderer

## Renders a WorldMapData (Classic 224x136 up to Titanic 512x320 logical cells) into crisp RGBA8 layers:
## 1. terrain_img: organic sub-cell beveled terrain + NW->SE height slope shading + cliff contact rims
## 2. foam_img_a / foam_img_b: 2-frame coastal surf foam hugging shorelines
## 3. props_img: Y-sorted multi-pixel trees, pines, palms, cacti, bushes, flowers, boulders, ores
## 4. minimap_image: compact 1px-per-cell terrain overview for interactive minimap navigation
## Strictly uses only the 42 colors from resources/palettes/world_palette.hex.

const CELL_PX := WorldMapData.CELL_PX

# Locked 42-color palette (RGB triplets) matching resources/palettes/world_palette.hex
const C_ABYSS := Color8(0x0f, 0x2d, 0x59, 255)
const C_DEEP_WATER := Color8(0x15, 0x3b, 0x6b, 255)
const C_CLOSE_WATER := Color8(0x1d, 0x4f, 0x8a, 255)
const C_MID_WATER := Color8(0x28, 0x6a, 0xa8, 255)
const C_SHALLOW_WATER := Color8(0x34, 0x85, 0xbd, 255)
const C_COAST_CYAN := Color8(0x5c, 0xb6, 0xd6, 255)
const C_SURF_FOAM := Color8(0xe3, 0xf4, 0xfc, 255)

const C_OASIS_DEEP := Color8(0x2e, 0xa8, 0xad, 255)
const C_OASIS_LIT := Color8(0x6c, 0xe0, 0xd8, 255)

const C_ICE_SHADOW := Color8(0x6c, 0xa5, 0xbf, 255)
const C_ICE_MID := Color8(0x9f, 0xd1, 0xe6, 255)
const C_SNOW_SHADE := Color8(0xc9, 0xdf, 0xee, 255)
const C_SNOW_LIT := Color8(0xf0, 0xf7, 0xfc, 255)

const C_SAND_DARK := Color8(0xbf, 0x9a, 0x54, 255)
const C_SAND_MID := Color8(0xd4, 0xb1, 0x66, 255)
const C_SAND_LIT := Color8(0xe0, 0xc1, 0x78, 255)
const C_DUNE_SHADE := Color8(0xc2, 0x7b, 0x3c, 255)
const C_DUNE_LIT := Color8(0xe8, 0xae, 0x64, 255)

const C_SOIL_DARK := Color8(0x59, 0x3e, 0x28, 255)
const C_SOIL_MID := Color8(0x7a, 0x59, 0x3a, 255)
const C_MESA_DARK := Color8(0x73, 0x3f, 0x28, 255)
const C_MESA_MID := Color8(0xa6, 0x5e, 0x3b, 255)
const C_MESA_LIT := Color8(0xcf, 0x80, 0x54, 255)

const C_FOREST_FLOOR := Color8(0x3f, 0x85, 0x38, 255)
const C_GRASS_SHADE := Color8(0x4a, 0x94, 0x3e, 255)
const C_GRASS_MID := Color8(0x58, 0xab, 0x49, 255)
const C_GRASS_LIT := Color8(0x78, 0xc7, 0x5e, 255)
const C_GRASS_BRIGHT := Color8(0x82, 0xd1, 0x59, 255)
const C_STEPPE_SHADE := Color8(0x7e, 0xa8, 0x44, 255)
const C_STEPPE_LIT := Color8(0x9c, 0xc4, 0x5a, 255)

const C_CANOPY_DEEP := Color8(0x19, 0x3d, 0x24, 255)
const C_CANOPY_DARK := Color8(0x26, 0x5c, 0x31, 255)
const C_CANOPY_MID := Color8(0x35, 0x7a, 0x3c, 255)
const C_CANOPY_LIT := Color8(0x5a, 0xb0, 0x52, 255)
const C_TRUNK := Color8(0x69, 0x43, 0x29, 255)

const C_CLIFF_DARK := Color8(0x32, 0x3a, 0x44, 255)
const C_ROCK_DARK := Color8(0x40, 0x49, 0x54, 255)
const C_ROCK_MID := Color8(0x5f, 0x6b, 0x78, 255)
const C_ROCK_LIT := Color8(0x84, 0x91, 0x9e, 255)
const C_TUNDRA := Color8(0x6e, 0x85, 0x8f, 255)

const C_FLOWER_GOLD := Color8(0xf5, 0xe2, 0x5d, 255)
const C_FLOWER_PINK := Color8(0xed, 0x8a, 0xa8, 255)
const C_LAVA_DARK := Color8(0xcc, 0x2e, 0x14, 255)
const C_LAVA_MID := Color8(0xff, 0x62, 0x1f, 255)
const C_LAVA_LIT := Color8(0xff, 0xad, 0x33, 255)
const C_SHADOW_PROP := Color8(0x19, 0x3d, 0x24, 145)

var _w: int = WorldMapData.MAP_W
var _h: int = WorldMapData.MAP_H
var _art_w: int = WorldMapData.ART_W
var _art_h: int = WorldMapData.ART_H

var _terrain_bytes: PackedByteArray = PackedByteArray()
var _foam_bytes_a: PackedByteArray = PackedByteArray()
var _foam_bytes_b: PackedByteArray = PackedByteArray()
var _props_bytes: PackedByteArray = PackedByteArray()
var _minimap_bytes: PackedByteArray = PackedByteArray()

var terrain_image: Image
var foam_image_a: Image
var foam_image_b: Image
var props_image: Image
var minimap_image: Image

var terrain_texture: ImageTexture
var foam_texture_a: ImageTexture
var foam_texture_b: ImageTexture
var props_texture: ImageTexture
var minimap_texture: ImageTexture

var _prop_images: Dictionary = {}
var _prop_bytes_cache: Dictionary = {}
var _prop_w_cache: Dictionary = {}
var _prop_h_cache: Dictionary = {}
var _prop_foot_y: Dictionary = {}
var _prop_shadow_w: Dictionary = {}


func _ensure_prop_sprites() -> void:
	if not _prop_images.is_empty():
		return
	var map_paths := {
		WorldMapData.Prop.OAK_SMALL: "res://assets/sprites/props/oak_small.png",
		WorldMapData.Prop.OAK_LARGE: "res://assets/sprites/props/oak_large.png",
		WorldMapData.Prop.PINE: "res://assets/sprites/props/pine.png",
		WorldMapData.Prop.PINE_SNOW: "res://assets/sprites/props/pine_snow.png",
		WorldMapData.Prop.PALM: "res://assets/sprites/props/palm.png",
		WorldMapData.Prop.CACTUS: "res://assets/sprites/props/cactus.png",
		WorldMapData.Prop.BUSH: "res://assets/sprites/props/bush.png",
		WorldMapData.Prop.FLOWERS: "res://assets/sprites/props/flowers_gold.png",
		WorldMapData.Prop.BOULDER: "res://assets/sprites/props/boulder.png",
		WorldMapData.Prop.ORE_IRON: "res://assets/sprites/props/ore_iron.png",
		WorldMapData.Prop.ORE_GOLD: "res://assets/sprites/props/ore_gold.png",
		1001: "res://assets/sprites/props/bush_berry.png",
		1002: "res://assets/sprites/props/flowers_pink.png",
	}
	var shadows := {
		WorldMapData.Prop.OAK_SMALL: 5,
		WorldMapData.Prop.OAK_LARGE: 7,
		WorldMapData.Prop.PINE: 5,
		WorldMapData.Prop.PINE_SNOW: 5,
		WorldMapData.Prop.PALM: 4,
		WorldMapData.Prop.CACTUS: 3,
		WorldMapData.Prop.BUSH: 4,
		WorldMapData.Prop.BOULDER: 5,
		WorldMapData.Prop.ORE_IRON: 5,
		WorldMapData.Prop.ORE_GOLD: 5,
	}
	for k in map_paths.keys():
		var path: String = String(map_paths[k])
		if not ResourceLoader.exists(path):
			continue
		var tex := load(path) as Texture2D
		if tex == null:
			continue
		var img := tex.get_image()
		if img == null:
			continue
		img.convert(Image.FORMAT_RGBA8)
		var max_y := 0
		for py in range(img.get_height()):
			for px in range(img.get_width()):
				if img.get_pixel(px, py).a8 > 0:
					max_y = py
		_prop_images[k] = img
		_prop_bytes_cache[k] = img.get_data()
		_prop_w_cache[k] = img.get_width()
		_prop_h_cache[k] = img.get_height()
		_prop_foot_y[k] = max_y
		_prop_shadow_w[k] = int(shadows.get(k, 0))


func _init() -> void:
	_allocate_buffers(WorldMapData.MAP_W, WorldMapData.MAP_H)


func _allocate_buffers(w: int, h: int) -> void:
	_w = w
	_h = h
	_art_w = w * CELL_PX
	_art_h = h * CELL_PX
	var byte_len := _art_w * _art_h * 4
	_terrain_bytes.resize(byte_len)
	_foam_bytes_a.resize(byte_len)
	_foam_bytes_b.resize(byte_len)
	_props_bytes.resize(byte_len)
	_minimap_bytes.resize(_w * _h * 4)


func render_all(map: WorldMapData) -> void:
	if map == null:
		return
	if map.map_w != _w or map.map_h != _h or _terrain_bytes.size() != map.get_art_w() * map.get_art_h() * 4:
		_allocate_buffers(map.map_w, map.map_h)

	_foam_bytes_a.fill(0)
	_foam_bytes_b.fill(0)
	_props_bytes.fill(0)

	var full_rect := Rect2i(0, 0, _w, _h)
	_write_terrain_and_foam(map, full_rect)
	_write_props(map, full_rect)

	terrain_image = Image.create_from_data(_art_w, _art_h, false, Image.FORMAT_RGBA8, _terrain_bytes)
	foam_image_a = Image.create_from_data(_art_w, _art_h, false, Image.FORMAT_RGBA8, _foam_bytes_a)
	foam_image_b = Image.create_from_data(_art_w, _art_h, false, Image.FORMAT_RGBA8, _foam_bytes_b)
	props_image = Image.create_from_data(_art_w, _art_h, false, Image.FORMAT_RGBA8, _props_bytes)
	minimap_image = Image.create_from_data(_w, _h, false, Image.FORMAT_RGBA8, _minimap_bytes)

	terrain_texture = ImageTexture.create_from_image(terrain_image)
	foam_texture_a = ImageTexture.create_from_image(foam_image_a)
	foam_texture_b = ImageTexture.create_from_image(foam_image_b)
	props_texture = ImageTexture.create_from_image(props_image)
	minimap_texture = ImageTexture.create_from_image(minimap_image)


func render_dirty_rect(map: WorldMapData, cell_rect: Rect2i) -> void:
	if map == null:
		return
	if terrain_texture == null or map.map_w != _w or map.map_h != _h:
		render_all(map)
		return
	var clamped := cell_rect.intersection(Rect2i(0, 0, _w, _h))
	if clamped.size.x <= 0 or clamped.size.y <= 0:
		return

	_clear_overlay_rect(_foam_bytes_a, clamped)
	_clear_overlay_rect(_foam_bytes_b, clamped)
	_clear_overlay_rect(_props_bytes, clamped)

	_write_terrain_and_foam(map, clamped)
	_write_props(map, clamped)

	terrain_image.set_data(_art_w, _art_h, false, Image.FORMAT_RGBA8, _terrain_bytes)
	foam_image_a.set_data(_art_w, _art_h, false, Image.FORMAT_RGBA8, _foam_bytes_a)
	foam_image_b.set_data(_art_w, _art_h, false, Image.FORMAT_RGBA8, _foam_bytes_b)
	props_image.set_data(_art_w, _art_h, false, Image.FORMAT_RGBA8, _props_bytes)
	minimap_image.set_data(_w, _h, false, Image.FORMAT_RGBA8, _minimap_bytes)

	terrain_texture.update(terrain_image)
	foam_texture_a.update(foam_image_a)
	foam_texture_b.update(foam_image_b)
	props_texture.update(props_image)
	minimap_texture.update(minimap_image)


func _clear_overlay_rect(buf: PackedByteArray, cell_rect: Rect2i) -> void:
	var px0 := cell_rect.position.x * CELL_PX
	var py0 := cell_rect.position.y * CELL_PX
	var px1 := mini(_art_w, (cell_rect.position.x + cell_rect.size.x) * CELL_PX)
	var py1 := mini(_art_h, (cell_rect.position.y + cell_rect.size.y) * CELL_PX)
	for py in range(py0, py1):
		var row_base := py * _art_w * 4
		for px in range(px0, px1):
			var idx := row_base + px * 4
			buf[idx] = 0
			buf[idx + 1] = 0
			buf[idx + 2] = 0
			buf[idx + 3] = 0


func _write_terrain_and_foam(map: WorldMapData, cell_rect: Rect2i) -> void:
	var y0 := cell_rect.position.y
	var y1 := cell_rect.position.y + cell_rect.size.y
	var x0 := cell_rect.position.x
	var x1 := cell_rect.position.x + cell_rect.size.x

	for cy in range(y0, y1):
		var ay := cy * CELL_PX
		for cx in range(x0, x1):
			var ax := cx * CELL_PX
			var t := map.get_terrain(cx, cy)
			var base_col := _color_for_cell(map, cx, cy, t)

			# Precompute orthogonal neighbor terrain for crisp organic sub-cell corner beveling
			var t_n := map.get_terrain(cx, cy - 1)
			var t_s := map.get_terrain(cx, cy + 1)
			var t_w := map.get_terrain(cx - 1, cy)
			var t_e := map.get_terrain(cx + 1, cy)

			var c_tl := base_col
			var c_tr := base_col
			var c_bl := base_col
			var c_br := base_col

			if t_n == t_w and t_n != t and _can_bevel_over(t, t_n):
				c_tl = _color_for_cell(map, cx - 1, cy - 1, t_n)
			if t_n == t_e and t_n != t and _can_bevel_over(t, t_n):
				c_tr = _color_for_cell(map, cx + 1, cy - 1, t_n)
			if t_s == t_w and t_s != t and _can_bevel_over(t, t_s):
				c_bl = _color_for_cell(map, cx - 1, cy + 1, t_s)
			if t_s == t_e and t_s != t and _can_bevel_over(t, t_s):
				c_br = _color_for_cell(map, cx + 1, cy + 1, t_s)

			# Crisp 1-px cliff contact shadow on south/east face where highland drops to lower ground
			if WorldMapData.is_highland(t):
				if not WorldMapData.is_highland(t_s):
					var rim_col := C_MESA_DARK if t == WorldMapData.Terrain.MESA else C_CLIFF_DARK
					c_bl = rim_col
					c_br = rim_col
				if not WorldMapData.is_highland(t_e):
					var rim_col_e := C_MESA_DARK if t == WorldMapData.Terrain.MESA else C_CLIFF_DARK
					c_tr = rim_col_e
					c_br = rim_col_e
			elif not WorldMapData.is_water(t) and WorldMapData.is_highland(t_n):
				# Soft cast shadow onto grass/sand directly below a cliff face
				c_tl = _darken_for_cliff_shadow(t)
				c_tr = _darken_for_cliff_shadow(t)

			_put_subcell(_terrain_bytes, ax, ay, c_tl)
			_put_subcell(_terrain_bytes, ax + 2, ay, c_tr)
			_put_subcell(_terrain_bytes, ax, ay + 2, c_bl)
			_put_subcell(_terrain_bytes, ax + 2, ay + 2, c_br)

			# Sync crisp 1px-per-cell minimap overview pixel
			var mm_idx := (cy * _w + cx) * 4
			_minimap_bytes[mm_idx] = base_col.r8
			_minimap_bytes[mm_idx + 1] = base_col.g8
			_minimap_bytes[mm_idx + 2] = base_col.b8
			_minimap_bytes[mm_idx + 3] = 255

			# Animated 2-frame coastal surf foam hugging land/sand/ice edges (2x2 crisp art sub-pixels)
			if WorldMapData.is_water(t):
				var touch_n := not WorldMapData.is_water(t_n)
				var touch_s := not WorldMapData.is_water(t_s)
				var touch_w := not WorldMapData.is_water(t_w)
				var touch_e := not WorldMapData.is_water(t_e)
				if touch_n or touch_s or touch_w or touch_e:
					var fhash := _fast_hash(cx, cy, map.map_seed)
					if touch_n:
						_put_subcell(_foam_bytes_a, ax, ay, C_SURF_FOAM if fhash % 3 != 0 else C_COAST_CYAN)
						if fhash % 2 == 0:
							_put_subcell(_foam_bytes_a, ax + 2, ay, C_COAST_CYAN)
						_put_subcell(_foam_bytes_b, ax + 2, ay, C_SURF_FOAM if fhash % 3 != 1 else C_COAST_CYAN)
					if touch_s:
						_put_subcell(_foam_bytes_a, ax + 2, ay + 2, C_SURF_FOAM if fhash % 3 != 0 else C_COAST_CYAN)
						if fhash % 2 == 0:
							_put_subcell(_foam_bytes_b, ax, ay + 2, C_COAST_CYAN)
					if touch_w:
						_put_subcell(_foam_bytes_a, ax, ay + 2, C_COAST_CYAN if fhash % 3 == 0 else C_SURF_FOAM)
						_put_subcell(_foam_bytes_b, ax, ay, C_COAST_CYAN)
					if touch_e:
						_put_subcell(_foam_bytes_a, ax + 2, ay, C_COAST_CYAN if fhash % 3 == 0 else C_SURF_FOAM)
						_put_subcell(_foam_bytes_b, ax + 2, ay + 2, C_COAST_CYAN)
				elif t == WorldMapData.Terrain.DEEP_OCEAN or t == WorldMapData.Terrain.CLOSE_OCEAN:
					var wh := _fast_hash(cx, cy, map.map_seed + 91)
					if wh % 103 == 0 and cx + 1 < _w:
						_put_subcell(_foam_bytes_a, ax, ay, C_COAST_CYAN)
						_put_subcell(_foam_bytes_a, ax + 2, ay, C_COAST_CYAN)
					elif wh % 103 == 51 and cx + 1 < _w:
						_put_subcell(_foam_bytes_b, ax, ay + 2, C_COAST_CYAN)
						_put_subcell(_foam_bytes_b, ax + 2, ay + 2, C_COAST_CYAN)


func _can_bevel_over(self_t: int, neighbor_t: int) -> bool:
	# Allow rounding corners cleanly across major elevation/water transitions
	if WorldMapData.is_water(self_t) and not WorldMapData.is_water(neighbor_t):
		return true
	if not WorldMapData.is_water(self_t) and WorldMapData.is_water(neighbor_t):
		return true
	if self_t == WorldMapData.Terrain.SAND and not WorldMapData.is_water(neighbor_t):
		return false
	if neighbor_t == WorldMapData.Terrain.SAND:
		return true
	if self_t == WorldMapData.Terrain.FOREST_FLOOR or neighbor_t == WorldMapData.Terrain.FOREST_FLOOR:
		return true
	if WorldMapData.is_highland(self_t) != WorldMapData.is_highland(neighbor_t):
		return true
	return true


func _darken_for_cliff_shadow(t: int) -> Color:
	match t:
		WorldMapData.Terrain.SAND:
			return C_SAND_DARK
		WorldMapData.Terrain.SNOW:
			return C_SNOW_SHADE
		_:
			return C_GRASS_SHADE


func _color_for_cell(map: WorldMapData, cx: int, cy: int, t: int) -> Color:
	var h := map.get_height(cx, cy)
	var m := map.moisture[cy * _w + cx] if map.in_bounds(cx, cy) else 128
	var band := ((cx >> 2) * 31 + (cy >> 2) * 17 + map.map_seed) & 7

	match t:
		WorldMapData.Terrain.DEEP_OCEAN:
			return C_ABYSS if h < 42 else C_DEEP_WATER
		WorldMapData.Terrain.CLOSE_OCEAN:
			return C_CLOSE_WATER
		WorldMapData.Terrain.SHALLOW_WATER:
			return C_SHALLOW_WATER if h > 90 else C_MID_WATER
		WorldMapData.Terrain.OASIS_WATER:
			return C_OASIS_LIT if h > 100 else C_OASIS_DEEP
		WorldMapData.Terrain.ICE_SHELF:
			return C_SNOW_SHADE if band < 2 else C_ICE_MID
		WorldMapData.Terrain.SAND:
			if map.env_type == "Desert":
				# Sweeping wind-ripple dune contour lines using low-frequency height + diag wave
				var dune := (cx + cy * 2 + (h >> 2)) & 7
				if dune == 0:
					return C_DUNE_SHADE
				return C_DUNE_LIT if dune <= 4 else C_SAND_LIT
			if h < 110:
				return C_SAND_DARK
			return C_SAND_LIT if band > 2 else C_SAND_MID
		WorldMapData.Terrain.PLAINS:
			if h > 142 and band < 3:
				return C_GRASS_BRIGHT
			if m > 165 and band < 2:
				return C_GRASS_SHADE
			return C_GRASS_LIT if h > 130 else C_GRASS_MID
		WorldMapData.Terrain.FERTILE_GRASS:
			if band < 2:
				return C_GRASS_BRIGHT
			if h > 134 and band > 5:
				return C_STEPPE_LIT
			return C_STEPPE_SHADE if band == 3 else C_GRASS_LIT
		WorldMapData.Terrain.FOREST_FLOOR:
			if map.env_type == "Frozen Land":
				return C_TUNDRA if band < 4 else C_SNOW_SHADE
			return C_CANOPY_DARK if (h > 136 and band < 2) else C_FOREST_FLOOR
		WorldMapData.Terrain.SOIL:
			return C_SOIL_DARK if band < 3 else C_SOIL_MID
		WorldMapData.Terrain.HILLS:
			var slope_h := _nw_slope(map, cx, cy)
			if slope_h >= 6:
				return C_ROCK_LIT
			if slope_h <= -6:
				return C_ROCK_DARK
			return C_ROCK_MID
		WorldMapData.Terrain.MOUNTAIN:
			var slope_m := _nw_slope(map, cx, cy)
			if map.env_type != "Desert" and h >= 224 and slope_m >= -2:
				return C_SNOW_LIT if slope_m >= 4 else C_SNOW_SHADE
			if slope_m >= 8:
				return C_ROCK_LIT
			if slope_m <= -6:
				return C_CLIFF_DARK
			if slope_m <= -2:
				return C_ROCK_DARK
			return C_ROCK_MID
		WorldMapData.Terrain.MESA:
			var slope_ms := _nw_slope(map, cx, cy)
			if slope_ms >= 6:
				return C_MESA_LIT
			if slope_ms <= -5:
				return C_MESA_DARK
			return C_MESA_MID
		WorldMapData.Terrain.SNOW:
			var slope_s := _nw_slope(map, cx, cy)
			if slope_s <= -8:
				return C_ICE_SHADOW
			if slope_s <= -2:
				return C_SNOW_SHADE
			return C_SNOW_LIT
		WorldMapData.Terrain.LAVA:
			var lh := (cx * 7 + cy * 13 + map.map_seed) & 7
			if lh == 0 or lh == 3:
				return C_LAVA_LIT
			return C_LAVA_DARK if lh >= 6 else C_LAVA_MID
		_:
			return C_GRASS_MID


func _nw_slope(map: WorldMapData, cx: int, cy: int) -> int:
	# Positive when NW side is higher or pixel faces the top-left sun; negative on SE shadow face
	var h_nw := map.get_height(cx - 1, cy - 1)
	var h_n := map.get_height(cx, cy - 1)
	var h_w := map.get_height(cx - 1, cy)
	var h_se := map.get_height(cx + 1, cy + 1)
	var h_s := map.get_height(cx, cy + 1)
	var h_e := map.get_height(cx + 1, cy)
	var h_c := map.get_height(cx, cy)
	return (h_c * 2 - h_se - h_e) + (h_c - h_s) - (h_nw + h_n + h_w - h_c * 3) / 2


func _write_props(map: WorldMapData, cell_rect: Rect2i) -> void:
	_ensure_prop_sprites()
	# Expand read range so tall 20-24px crowns overlapping into dirty_rect redraw completely
	var x0 := maxi(0, cell_rect.position.x - 6)
	var x1 := mini(_w, cell_rect.position.x + cell_rect.size.x + 6)
	var y0 := maxi(0, cell_rect.position.y - 6)
	var y1 := mini(_h, cell_rect.position.y + cell_rect.size.y + 8)

	var clip_x0 := cell_rect.position.x * CELL_PX
	var clip_y0 := cell_rect.position.y * CELL_PX
	var clip_x1 := mini(_art_w, (cell_rect.position.x + cell_rect.size.x) * CELL_PX)
	var clip_y1 := mini(_art_h, (cell_rect.position.y + cell_rect.size.y) * CELL_PX)

	# Y-sorted loop guarantees closer/lower trees properly overlap trees behind them
	for cy in range(y0, y1):
		var row := cy * _w
		for cx in range(x0, x1):
			var p := map.props[row + cx]
			if p == WorldMapData.Prop.NONE:
				continue
			var jh := _fast_hash(cx, cy, map.map_seed + 411)
			var jx := (jh % 3) - 1
			var jy := ((jh >> 2) % 2)
			var foot_x := cx * CELL_PX + 2 + jx
			var foot_y := cy * CELL_PX + 2 + jy
			_draw_prop(p, foot_x, foot_y, jh, clip_x0, clip_y0, clip_x1, clip_y1)


func _span_clip(x: int, y: int, length: int, col: Color, cx0: int, cy0: int, cx1: int, cy1: int) -> void:
	for i in range(length):
		_p_clip(x + i, y, col, cx0, cy0, cx1, cy1)


func _p_clip(x: int, y: int, col: Color, cx0: int, cy0: int, cx1: int, cy1: int) -> void:
	if x < cx0 or x >= cx1 or y < cy0 or y >= cy1:
		return
	var idx := (y * _art_w + x) * 4
	if col.a8 == 255:
		_props_bytes[idx] = col.r8
		_props_bytes[idx + 1] = col.g8
		_props_bytes[idx + 2] = col.b8
		_props_bytes[idx + 3] = 255
	elif _props_bytes[idx + 3] == 0:
		_props_bytes[idx] = col.r8
		_props_bytes[idx + 1] = col.g8
		_props_bytes[idx + 2] = col.b8
		_props_bytes[idx + 3] = col.a8


func _put_subcell(buf: PackedByteArray, x: int, y: int, col: Color) -> void:
	_put_px(buf, x, y, col)
	_put_px(buf, x + 1, y, col)
	_put_px(buf, x, y + 1, col)
	_put_px(buf, x + 1, y + 1, col)


func _draw_prop(prop: int, fx: int, fy: int, jh: int, cx0: int, cy0: int, cx1: int, cy1: int) -> void:
	# Blit lush 1:1 handcrafted pixel-art prop PNGs using pre-cached byte arrays!
	var key := prop
	if prop == WorldMapData.Prop.BUSH and jh % 3 == 0:
		key = 1001  # berry bush variant
	elif prop == WorldMapData.Prop.FLOWERS and jh % 2 == 1:
		key = 1002  # pink blossom variant

	if not _prop_bytes_cache.has(key):
		return
	var data: PackedByteArray = _prop_bytes_cache[key]
	var iw: int = int(_prop_w_cache[key])
	var ih: int = int(_prop_h_cache[key])

	var sh_w: int = int(_prop_shadow_w.get(prop, 0))
	if sh_w > 0:
		_span_clip(fx + 1, fy, sh_w, C_SHADOW_PROP, cx0, cy0, cx1, cy1)
		if sh_w >= 5:
			_span_clip(fx + 2, fy + 1, sh_w - 2, C_SHADOW_PROP, cx0, cy0, cx1, cy1)

	var foot_row: int = int(_prop_foot_y.get(key, ih - 1))
	var dst_x0 := fx - (iw >> 1)
	var dst_y0 := fy - foot_row

	for sy in range(ih):
		var dy := dst_y0 + sy
		if dy < cy0 or dy >= cy1:
			continue
		var s_row := sy * iw * 4
		var d_row := dy * _art_w * 4
		for sx in range(iw):
			var s_idx := s_row + sx * 4
			if data[s_idx + 3] == 0:
				continue
			var dx := dst_x0 + sx
			if dx < cx0 or dx >= cx1:
				continue
			var d_idx := d_row + dx * 4
			_props_bytes[d_idx] = data[s_idx]
			_props_bytes[d_idx + 1] = data[s_idx + 1]
			_props_bytes[d_idx + 2] = data[s_idx + 2]
			_props_bytes[d_idx + 3] = 255


func _b2(x: int, y: int, col: Color, cx0: int, cy0: int, cx1: int, cy1: int) -> void:
	_p_clip(x, y, col, cx0, cy0, cx1, cy1)
	_p_clip(x + 1, y, col, cx0, cy0, cx1, cy1)
	_p_clip(x, y + 1, col, cx0, cy0, cx1, cy1)
	_p_clip(x + 1, y + 1, col, cx0, cy0, cx1, cy1)


func _span2(x: int, y: int, count: int, col: Color, cx0: int, cy0: int, cx1: int, cy1: int) -> void:
	for i in range(count):
		_b2(x + i * 2, y, col, cx0, cy0, cx1, cy1)


func _put_px(buf: PackedByteArray, x: int, y: int, col: Color) -> void:
	if x < 0 or x >= _art_w or y < 0 or y >= _art_h:
		return
	var idx := (y * _art_w + x) * 4
	buf[idx] = col.r8
	buf[idx + 1] = col.g8
	buf[idx + 2] = col.b8
	buf[idx + 3] = col.a8


func _fast_hash(x: int, y: int, seed_val: int) -> int:
	var n: int = (x * 374761393 + y * 668265263 + seed_val * 1442695041) & 0x7FFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7FFFFFFF
	return n ^ (n >> 16)
