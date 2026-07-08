class_name ForestTileSetBuilder
extends RefCounted

const TILESET_PATH := "res://assets/home/craftpix/forest_tileset.tres"
const TILE_SIZE := Vector2i(16, 16)

const SOURCE_DEFS: Array[Dictionary] = [
	{"id": 0, "name": "grass", "path": "res://assets/home/craftpix/sprites/ground_grass_details.png"},
	{"id": 1, "name": "exterior", "path": "res://assets/home/craftpix/sprites/exterior.png"},
	{"id": 2, "name": "house", "path": "res://assets/home/craftpix/sprites/house_details.png"},
	{"id": 3, "name": "trees", "path": "res://assets/home/craftpix/sprites/trees_animation.png"},
]


static func build_and_save() -> TileSet:
	var tileset := TileSet.new()
	tileset.tile_size = TILE_SIZE
	for def in SOURCE_DEFS:
		var atlas := _build_atlas(def)
		tileset.add_source(atlas, def.id)
	var err := ResourceSaver.save(tileset, TILESET_PATH)
	if err != OK:
		push_error("ForestTileSetBuilder: failed to save tileset (%s)" % err)
	return tileset


static func _build_atlas(def: Dictionary) -> TileSetAtlasSource:
	var atlas := TileSetAtlasSource.new()
	atlas.resource_name = def.name
	atlas.texture_region_size = TILE_SIZE
	atlas.use_texture_padding = true
	var texture: Texture2D = load(def.path)
	if texture == null:
		push_error("ForestTileSetBuilder: missing texture %s" % def.path)
		return atlas
	atlas.texture = texture
	_create_tiles_from_texture(atlas, texture)
	return atlas


static func _create_tiles_from_texture(atlas: TileSetAtlasSource, texture: Texture2D) -> void:
	var image := texture.get_image()
	if image.is_empty():
		return
	if image.is_compressed():
		image.decompress()
	var cols := int(image.get_width() / TILE_SIZE.x)
	var rows := int(image.get_height() / TILE_SIZE.y)
	for cell_y in range(rows):
		for cell_x in range(cols):
			if not _region_has_pixel(image, cell_x, cell_y):
				continue
			var coords := Vector2i(cell_x, cell_y)
			if atlas.get_tile_data(coords, 0) == null:
				atlas.create_tile(coords)


static func _region_has_pixel(image: Image, cell_x: int, cell_y: int) -> bool:
	var start_x := cell_x * TILE_SIZE.x
	var start_y := cell_y * TILE_SIZE.y
	for y in range(TILE_SIZE.y):
		for x in range(TILE_SIZE.x):
			if image.get_pixel(start_x + x, start_y + y).a > 0.05:
				return true
	return false
