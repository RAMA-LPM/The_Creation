extends SceneTree

## Headless utility to generate res://resources/tilesets/world_biome_tileset.tres
## Run: godot --headless --path . --script res://tools/make_world_tileset.gd

const TEXTURE_PATH := "res://assets/tiles/world_biome_tiles.png"
const OUTPUT_PATH := "res://resources/tilesets/world_biome_tileset.tres"
const TILE_SIZE := Vector2i(16, 16)
const COLS := 8
const ROWS := 2


func _initialize() -> void:
	var tex := load(TEXTURE_PATH) as Texture2D
	if tex == null:
		push_error("Failed to load tile atlas texture: " + TEXTURE_PATH)
		quit(1)
		return

	var tile_set := TileSet.new()
	tile_set.tile_size = TILE_SIZE

	var atlas := TileSetAtlasSource.new()
	atlas.texture = tex
	atlas.texture_region_size = TILE_SIZE
	tile_set.add_source(atlas, 0)

	for y in range(ROWS):
		for x in range(COLS):
			atlas.create_tile(Vector2i(x, y))

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://resources/tilesets"))
	var err := ResourceSaver.save(tile_set, OUTPUT_PATH)
	print("Saved tileset %s: %s" % [OUTPUT_PATH, error_string(err)])
	quit(0 if err == OK else 1)
