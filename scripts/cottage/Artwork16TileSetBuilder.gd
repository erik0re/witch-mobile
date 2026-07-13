class_name Artwork16TileSetBuilder
extends RefCounted

const TILESET_PATH := "res://assets/home/craftpix/artwork16_tileset.tres"
const TILE_SIZE := Vector2i(16, 16)
## Seconds each animation frame is held. Two frames => full loop every 2x this value.
const ANIMATION_FRAME_DURATION := 5.0

const SOURCE_DEFS: Array[Dictionary] = [
	{"id": 0, "name": "artwork16_sheet_0", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_0.png"},
	{"id": 1, "name": "artwork16_sheet_1", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_1.png", "pair_animations": true},
	{"id": 2, "name": "artwork16_sheet_2", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_2.png"},
	{"id": 3, "name": "artwork16_sheet_3", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_3.png"},
	{"id": 4, "name": "artwork16_sheet_4", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_4.png"},
	{"id": 5, "name": "artwork16_sheet_5", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_5.png"},
	{"id": 6, "name": "artwork16_sheet_6", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_6.png"},
	{"id": 7, "name": "artwork16_sheet_7", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_7.png"},
	{"id": 8, "name": "artwork16_sheet_8", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_8.png"},
]

## Left atlas coords for each 2-frame horizontal flower pair on sheet 1.
const SHEET_1_FLOWER_PAIR_STARTS: Array[Vector2i] = [
	Vector2i(6, 2), Vector2i(8, 2),
	Vector2i(6, 3), Vector2i(8, 3),
	Vector2i(6, 4), Vector2i(8, 4),
	Vector2i(6, 5), Vector2i(8, 5),
]


static func build_and_save() -> TileSet:
	var tileset := TileSet.new()
	tileset.tile_size = TILE_SIZE
	for def in SOURCE_DEFS:
		var atlas := _build_atlas(def)
		tileset.add_source(atlas, def.id)
	var err := ResourceSaver.save(tileset, TILESET_PATH)
	if err != OK:
		push_error("Artwork16TileSetBuilder: failed to save tileset (%s)" % err)
	return tileset


static func has_flower_animations(tileset: TileSet) -> bool:
	if tileset == null or not tileset.has_source(1):
		return false
	var atlas := tileset.get_source(1) as TileSetAtlasSource
	if atlas == null or not atlas.has_tile(Vector2i(6, 2)):
		return false
	return atlas.get_tile_animation_frames_count(Vector2i(6, 2)) >= 2


static func _build_atlas(def: Dictionary) -> TileSetAtlasSource:
	var atlas := TileSetAtlasSource.new()
	atlas.resource_name = def.name
	atlas.texture_region_size = TILE_SIZE
	atlas.use_texture_padding = true
	var texture: Texture2D = load(def.path)
	if texture == null:
		push_error("Artwork16TileSetBuilder: missing texture %s" % def.path)
		return atlas
	atlas.texture = texture
	_create_tiles_from_texture(atlas, texture)
	if def.get("pair_animations", false):
		_apply_sheet_flower_pair_animations(atlas)
	return atlas


static func _apply_sheet_flower_pair_animations(atlas: TileSetAtlasSource) -> void:
	for left_coords in SHEET_1_FLOWER_PAIR_STARTS:
		_setup_horizontal_pair_animation(atlas, left_coords)


static func _setup_horizontal_pair_animation(atlas: TileSetAtlasSource, left_coords: Vector2i) -> void:
	var right_coords := left_coords + Vector2i(1, 0)
	if not atlas.has_tile(left_coords) or not atlas.has_tile(right_coords):
		return
	atlas.remove_tile(right_coords)
	atlas.set_tile_animation_frames_count(left_coords, 2)
	atlas.set_tile_animation_columns(left_coords, 2)
	atlas.set_tile_animation_frame_duration(left_coords, 0, ANIMATION_FRAME_DURATION)
	atlas.set_tile_animation_frame_duration(left_coords, 1, ANIMATION_FRAME_DURATION)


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
			if not atlas.has_tile(coords):
				atlas.create_tile(coords)


static func _region_has_pixel(image: Image, cell_x: int, cell_y: int) -> bool:
	var start_x := cell_x * TILE_SIZE.x
	var start_y := cell_y * TILE_SIZE.y
	for y in range(TILE_SIZE.y):
		for x in range(TILE_SIZE.x):
			if image.get_pixel(start_x + x, start_y + y).a > 0.05:
				return true
	return false
