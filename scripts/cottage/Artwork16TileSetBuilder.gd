class_name Artwork16TileSetBuilder
extends RefCounted

const TILESET_PATH := "res://assets/home/craftpix/artwork16_tileset.tres"
const TILE_SIZE := Vector2i(16, 16)
## Seconds each animation frame is held. Two frames => full loop every 2x this value.
const ANIMATION_FRAME_DURATION := 1.0

const SOURCE_DEFS: Array[Dictionary] = [
	{"id": 0, "name": "artwork16_sheet_0", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_0.png"},
	{"id": 1, "name": "artwork16_sheet_1", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_1.png", "field_animations": true},
	{"id": 2, "name": "artwork16_sheet_2", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_2.png"},
	{"id": 3, "name": "artwork16_sheet_3", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_3.png"},
	{"id": 4, "name": "artwork16_sheet_4", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_4.png"},
	{"id": 5, "name": "artwork16_sheet_5", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_5.png"},
	{"id": 6, "name": "artwork16_sheet_6", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_6.png"},
	{"id": 7, "name": "artwork16_sheet_7", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_7.png"},
	{"id": 8, "name": "artwork16_sheet_8", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_8.png"},
]

## Extra atlases appended without rebuilding the hand-authored field sheets.
## Paint these from Forest Home / Forest Two TileMap layers in the editor.
const EXTRA_SOURCE_DEFS: Array[Dictionary] = [
	{"id": 9, "name": "interior_tiles_a", "path": "res://assets/home/craftpix/sprites/interior_tiles_a.png"},
	{"id": 10, "name": "interior_tiles_b", "path": "res://assets/home/craftpix/sprites/interior_tiles_b.png"},
	{"id": 11, "name": "mushroom_house", "path": "res://assets/home/craftpix/sprites/mushroom_house.png"},
	{"id": 12, "name": "hobbit_houses", "path": "res://assets/home/craftpix/sprites/hobbit_houses.png"},
]

## Atlas coords on sheet 1 that sway with a vertical 2-frame loop (frame below).
const SHEET_1_FIELD_ANIM_TILES: Array[Vector2i] = [
	Vector2i(2, 6), Vector2i(3, 6), Vector2i(4, 6), Vector2i(5, 6), Vector2i(6, 6), Vector2i(7, 6), Vector2i(8, 6), Vector2i(9, 6),
	Vector2i(2, 7), Vector2i(3, 7), Vector2i(4, 7), Vector2i(5, 7), Vector2i(6, 7), Vector2i(7, 7), Vector2i(8, 7), Vector2i(9, 7),
	Vector2i(6, 2), Vector2i(7, 2), Vector2i(8, 2), Vector2i(9, 2),
	Vector2i(6, 3), Vector2i(7, 3), Vector2i(8, 3), Vector2i(9, 3),
]


static func build_and_save() -> TileSet:
	var tileset := TileSet.new()
	tileset.tile_size = TILE_SIZE
	for def in SOURCE_DEFS:
		var atlas := _build_atlas(def)
		tileset.add_source(atlas, def.id)
	_add_extra_sources(tileset)
	var err := ResourceSaver.save(tileset, TILESET_PATH)
	if err != OK:
		push_error("Artwork16TileSetBuilder: failed to save tileset (%s)" % err)
	return tileset


## Adds interior / house prop atlases to an existing tileset without wiping
## hand-tuned y-sort data on sheets 0–8.
static func ensure_additional_sources(tileset: TileSet = null) -> TileSet:
	if tileset == null:
		if ResourceLoader.exists(TILESET_PATH):
			tileset = load(TILESET_PATH) as TileSet
		if tileset == null:
			return build_and_save()
	var added := _add_extra_sources(tileset)
	if added > 0:
		var err := ResourceSaver.save(tileset, TILESET_PATH)
		if err != OK:
			push_error("Artwork16TileSetBuilder: failed to save tileset (%s)" % err)
		else:
			print("Artwork16TileSetBuilder: added %d atlas source(s)" % added)
	return tileset


static func _add_extra_sources(tileset: TileSet) -> int:
	if tileset == null:
		return 0
	var added := 0
	for def in EXTRA_SOURCE_DEFS:
		var source_id: int = int(def.id)
		if tileset.has_source(source_id):
			continue
		var atlas := _build_atlas(def)
		tileset.add_source(atlas, source_id)
		added += 1
	return added


static func has_flower_animations(tileset: TileSet) -> bool:
	## True when field grass/flower tiles use the vertical 2-frame sway setup.
	if tileset == null or not tileset.has_source(1):
		return false
	var atlas := tileset.get_source(1) as TileSetAtlasSource
	if atlas == null or not atlas.has_tile(Vector2i(6, 2)):
		return false
	if atlas.get_tile_animation_frames_count(Vector2i(6, 2)) < 2:
		return false
	if atlas.get_tile_animation_columns(Vector2i(6, 2)) != 1:
		return false
	return atlas.get_tile_animation_separation(Vector2i(6, 2)) == Vector2i(0, 1)


static func _build_atlas(def: Dictionary) -> TileSetAtlasSource:
	var atlas := TileSetAtlasSource.new()
	atlas.resource_name = def.name
	atlas.texture_region_size = TILE_SIZE
	atlas.use_texture_padding = true
	var texture := _load_texture(str(def.path))
	if texture == null:
		push_error("Artwork16TileSetBuilder: missing texture %s" % def.path)
		return atlas
	atlas.texture = texture
	_create_tiles_from_texture(atlas, texture)
	if def.get("field_animations", false):
		_apply_sheet_field_animations(atlas)
	return atlas


static func _load_texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var loaded := load(path) as Texture2D
		if loaded != null:
			return loaded
	## Fallback before Godot has imported the PNG (headless / fresh clone).
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var image := Image.load_from_file(abs_path)
		if image != null and not image.is_empty():
			return ImageTexture.create_from_image(image)
	return null


static func _apply_sheet_field_animations(atlas: TileSetAtlasSource) -> void:
	for coords in SHEET_1_FIELD_ANIM_TILES:
		_setup_vertical_pair_animation(atlas, coords)


static func _setup_vertical_pair_animation(atlas: TileSetAtlasSource, coords: Vector2i) -> void:
	var below := coords + Vector2i(0, 1)
	if not atlas.has_tile(coords) or not atlas.has_tile(below):
		return
	atlas.set_tile_animation_frames_count(coords, 2)
	atlas.set_tile_animation_columns(coords, 1)
	atlas.set_tile_animation_separation(coords, Vector2i(0, 1))
	atlas.set_tile_animation_mode(
		coords,
		TileSetAtlasSource.TILE_ANIMATION_MODE_RANDOM_START_TIMES
	)
	atlas.set_tile_animation_frame_duration(coords, 0, ANIMATION_FRAME_DURATION)
	atlas.set_tile_animation_frame_duration(coords, 1, ANIMATION_FRAME_DURATION)


static func _create_tiles_from_texture(atlas: TileSetAtlasSource, texture: Texture2D) -> void:
	var image := texture.get_image()
	if image.is_empty():
		return
	if image.is_compressed():
		image.decompress()
	var cols := image.get_width() / TILE_SIZE.x
	var rows := image.get_height() / TILE_SIZE.y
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
