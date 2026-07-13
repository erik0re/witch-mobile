class_name ForestTileSetBuilder
extends RefCounted

const TILESET_PATH := "res://assets/home/craftpix/forest_tileset.tres"
## Map / Craftpix grid size. Custom sheets may use a different atlas region size.
const TILE_SIZE := Vector2i(16, 16)

const SOURCE_DEFS: Array[Dictionary] = [
	{"id": 0, "name": "grass", "path": "res://assets/home/craftpix/sprites/ground_grass_details.png"},
	{"id": 1, "name": "exterior", "path": "res://assets/home/craftpix/sprites/exterior.png"},
	{"id": 2, "name": "house", "path": "res://assets/home/craftpix/sprites/house_details.png"},
	{"id": 3, "name": "trees", "path": "res://assets/home/craftpix/sprites/trees_animation.png"},
	{"id": 4, "name": "custom_ground", "path": "res://assets/home/craftpix/sprites/custom_ground.png", "region": Vector2i(10, 10)},
	{"id": 5, "name": "custom_trees", "path": "res://assets/home/craftpix/sprites/custom_trees.png", "region": Vector2i(10, 10)},
	{"id": 6, "name": "custom_bushes_wall", "path": "res://assets/home/craftpix/sprites/custom_bushes_wall.png", "region": Vector2i(10, 10)},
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


static func _region_size(def: Dictionary) -> Vector2i:
	if def.has("region"):
		return def.region
	return TILE_SIZE


static func _build_atlas(def: Dictionary) -> TileSetAtlasSource:
	var region := _region_size(def)
	var atlas := TileSetAtlasSource.new()
	atlas.resource_name = def.name
	atlas.texture_region_size = region
	atlas.use_texture_padding = true
	var texture: Texture2D = load(def.path)
	if texture == null:
		push_error("ForestTileSetBuilder: missing texture %s" % def.path)
		return atlas
	atlas.texture = texture
	_create_tiles_from_texture(atlas, texture, region)
	return atlas


static func _create_tiles_from_texture(atlas: TileSetAtlasSource, texture: Texture2D, region: Vector2i) -> void:
	var image := texture.get_image()
	if image.is_empty():
		return
	if image.is_compressed():
		image.decompress()
	var cols := int(image.get_width() / region.x)
	var rows := int(image.get_height() / region.y)
	for cell_y in range(rows):
		for cell_x in range(cols):
			if not _region_has_pixel(image, cell_x, cell_y, region):
				continue
			var coords := Vector2i(cell_x, cell_y)
			if not atlas.has_tile(coords):
				atlas.create_tile(coords)


static func _region_has_pixel(image: Image, cell_x: int, cell_y: int, region: Vector2i) -> bool:
	var start_x := cell_x * region.x
	var start_y := cell_y * region.y
	for y in range(region.y):
		for x in range(region.x):
			if image.get_pixel(start_x + x, start_y + y).a > 0.05:
				return true
	return false
