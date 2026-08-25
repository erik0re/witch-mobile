class_name Artwork16TileSetBuilder
extends RefCounted

const TILESET_PATH := "res://assets/home/craftpix/artwork16_tileset.tres"
const TILE_SIZE := Vector2i(TileMath.TILE_PX, TileMath.TILE_PX)

const SOURCE_DEFS: Array[Dictionary] = [
	{"id": 0, "name": "artwork16_sheet_0", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_0.png"},
	{"id": 1, "name": "artwork16_sheet_1", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_1.png"},
	{"id": 2, "name": "artwork16_sheet_2", "path": "res://assets/home/craftpix/sprites/artwork16_sheet_2.png"},
	## Sheets 3–8 intentionally omitted (unused; kept source IDs free for props).
]

## Extra atlases appended without rebuilding the hand-authored field sheets.
## Paint these from Forest Home / Forest Two TileMap layers in the editor.
const EXTRA_SOURCE_DEFS: Array[Dictionary] = [
	{"id": 9, "name": "interior_tiles_a", "path": "res://assets/home/craftpix/sprites/interior_tiles_a.png"},
	{"id": 10, "name": "interior_tiles_b", "path": "res://assets/home/craftpix/sprites/interior_tiles_b.png"},
	{
		"id": 11,
		"name": "mushroom_house",
		"path": "res://assets/home/craftpix/sprites/mushroom_house.png",
		"replace_existing": true,
	},
	{
		"id": 12,
		"name": "hobbit_house_1",
		"path": "res://assets/home/craftpix/sprites/hobbit_house_1.png",
		"replace_existing": true,
	},
	## Transparent dirt path overlay (32×32 cells on 256 sheet). Map grid stays 16×16.
	{
		"id": 13,
		"name": "paths",
		"path": "res://assets/home/craftpix/sprites/paths.png",
		"region_size": Vector2i(32, 32),
		"replace_existing": true,
	},
	## Transparent farm-plot dirt patches (same cell size as paths).
	{
		"id": 26,
		"name": "farm plots",
		"path": "res://assets/home/craftpix/sprites/farm_plots.png",
		"region_size": Vector2i(32, 32),
		"replace_existing": true,
	},
	{
		"id": 14,
		"name": "hobbit_house_2",
		"path": "res://assets/home/craftpix/sprites/hobbit_house_2.png",
		"replace_existing": true,
	},
	{
		"id": 15,
		"name": "hobbit_house_3",
		"path": "res://assets/home/craftpix/sprites/hobbit_house_3.png",
		"replace_existing": true,
	},
	{
		"id": 16,
		"name": "forest_tree_1",
		"path": "res://assets/home/craftpix/sprites/forest_tree_1.png",
		"replace_existing": true,
	},
	{
		"id": 17,
		"name": "forest_tree_2",
		"path": "res://assets/home/craftpix/sprites/forest_tree_2.png",
		"replace_existing": true,
	},
	{
		"id": 18,
		"name": "forest_tree_3",
		"path": "res://assets/home/craftpix/sprites/forest_tree_3.png",
		"replace_existing": true,
	},
	{
		"id": 19,
		"name": "forest_tree_4",
		"path": "res://assets/home/craftpix/sprites/forest_tree_4.png",
		"replace_existing": true,
	},
	{
		"id": 20,
		"name": "forest_tree_1_shadow",
		"path": "res://assets/home/craftpix/sprites/forest_tree_1_shadow.png",
		"replace_existing": true,
	},
	{
		"id": 21,
		"name": "forest_tree_2_shadow",
		"path": "res://assets/home/craftpix/sprites/forest_tree_2_shadow.png",
		"replace_existing": true,
	},
	{
		"id": 22,
		"name": "forest_tree_3_shadow",
		"path": "res://assets/home/craftpix/sprites/forest_tree_3_shadow.png",
		"replace_existing": true,
	},
	{
		"id": 23,
		"name": "forest_tree_4_shadow",
		"path": "res://assets/home/craftpix/sprites/forest_tree_4_shadow.png",
		"replace_existing": true,
	},
	{
		"id": 24,
		"name": "forest_tree_5",
		"path": "res://assets/home/craftpix/sprites/forest_tree_5.png",
		"replace_existing": true,
	},
	{
		"id": 25,
		"name": "forest_tree_5_shadow",
		"path": "res://assets/home/craftpix/sprites/forest_tree_5_shadow.png",
		"replace_existing": true,
	},
	{
		"id": 27,
		"name": "stump_house",
		"path": "res://assets/home/craftpix/sprites/stump_house.png",
		"replace_existing": true,
	},
	{
		"id": 28,
		"name": "acorn_house",
		"path": "res://assets/home/craftpix/sprites/acorn_house.png",
		"replace_existing": true,
	},
	## New dirt paths (32×32 cells on 256 sheet). Old `paths` atlas stays for existing paint.
	{
		"id": 29,
		"name": "paths_small",
		"path": "res://assets/home/craftpix/sprites/paths_small.png",
		## Native 16×16 cells (art is ~1/4 the large path). Map cell = 1:1, no 50% downscale.
		"region_size": Vector2i(16, 16),
		"replace_existing": true,
	},
	{
		"id": 30,
		"name": "paths_large",
		"path": "res://assets/home/craftpix/sprites/paths_large.png",
		## 32×32 slices of the 256 sheet, shown at 50% (16×16) on the 16px map.
		"region_size": Vector2i(16, 16),
		"replace_existing": true,
	},
	## Grass fringe overlays for path tiles (same 32×32 atlas layout).
	{
		"id": 31,
		"name": "path_grass_small",
		"path": "res://assets/home/craftpix/sprites/path_grass_small.png",
		"region_size": Vector2i(32, 32),
		"replace_existing": true,
	},
	{
		"id": 32,
		"name": "path_grass_large",
		"path": "res://assets/home/craftpix/sprites/path_grass_large.png",
		"region_size": Vector2i(32, 32),
		"replace_existing": true,
	},
]

## Flower atlas cells on sheet 1 (also used to restore tiles after stripping anims).
const SHEET_1_FLOWER_TILES: Array[Vector2i] = [
	Vector2i(9, 2), Vector2i(9, 3), Vector2i(9, 4), Vector2i(9, 5),
	Vector2i(9, 6), Vector2i(9, 7), Vector2i(9, 8), Vector2i(9, 9),
	Vector2i(8, 2), Vector2i(8, 3), Vector2i(8, 4), Vector2i(8, 5),
	Vector2i(8, 6), Vector2i(8, 7), Vector2i(8, 8), Vector2i(8, 9),
	Vector2i(7, 2), Vector2i(7, 3), Vector2i(7, 4), Vector2i(7, 5),
	Vector2i(6, 2), Vector2i(6, 3), Vector2i(6, 4), Vector2i(6, 5),
]


## Load-or-build the shared tileset and assign it to every TileMapLayer child
## of `map`. Prefers the hand-authored .tres; only generates as a last resort
## because rebuilding wipes y-sort origins and other hand-tuned tile data.
static func ensure_map_tileset(map: Node2D, repair_field_animations: bool = false) -> TileSet:
	var tileset: TileSet = null
	if ResourceLoader.exists(TILESET_PATH):
		tileset = load(TILESET_PATH) as TileSet
	if tileset == null or tileset.get_source_count() == 0:
		tileset = _find_map_layer_tileset(map)
	if tileset == null or tileset.get_source_count() == 0:
		tileset = build_and_save()
	else:
		## Append interior / house prop atlases if missing (safe; no wipe).
		tileset = ensure_additional_sources(tileset)
		if repair_field_animations:
			repair_sheet1_field_animations(tileset)
	for child in map.get_children():
		if child is TileMapLayer:
			(child as TileMapLayer).tile_set = tileset
	return tileset


static func _find_map_layer_tileset(map: Node2D) -> TileSet:
	for child in map.get_children():
		if child is TileMapLayer:
			var layer := child as TileMapLayer
			if layer.tile_set != null:
				return layer.tile_set
	return null


static func build_and_save() -> TileSet:
	var tileset := TileSet.new()
	tileset.tile_size = TILE_SIZE
	ensure_physics_layer(tileset)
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
## Pass force_replace=true from the CLI after updating PNGs so atlases rebuild.
static func ensure_additional_sources(tileset: TileSet = null, force_replace: bool = false) -> TileSet:
	if tileset == null:
		if ResourceLoader.exists(TILESET_PATH):
			tileset = load(TILESET_PATH) as TileSet
		if tileset == null:
			return build_and_save()
	var changed := ensure_physics_layer(tileset)
	var added := _add_extra_sources(tileset, force_replace)
	if changed or added > 0:
		var err := ResourceSaver.save(tileset, TILESET_PATH)
		if err != OK:
			push_error("Artwork16TileSetBuilder: failed to save tileset (%s)" % err)
		else:
			print(
				"Artwork16TileSetBuilder: physics=%s, added/updated %d atlas source(s)"
				% ["ok" if changed else "kept", added]
			)
	return tileset


## Physics layer 0 — required for TileSet editor collision painting + ForestTileCollision.
static func ensure_physics_layer(tileset: TileSet) -> bool:
	if tileset == null:
		return false
	if tileset.get_physics_layers_count() > 0:
		return false
	tileset.add_physics_layer()
	tileset.set_physics_layer_collision_layer(0, 1)
	tileset.set_physics_layer_collision_mask(0, 1)
	return true


static func _add_extra_sources(tileset: TileSet, force_replace: bool = false) -> int:
	if tileset == null:
		return 0
	var added := 0
	for def in EXTRA_SOURCE_DEFS:
		var source_id: int = int(def.id)
		var replace_existing: bool = bool(def.get("replace_existing", false))
		var physics_snap: Dictionary = {}
		if tileset.has_source(source_id):
			if not replace_existing:
				continue
			if not force_replace:
				var existing := tileset.get_source(source_id) as TileSetAtlasSource
				var want_size: Vector2i = TILE_SIZE
				if def.has("region_size"):
					want_size = def["region_size"] as Vector2i
				var texture_path := ""
				if existing != null and existing.texture != null:
					texture_path = str(existing.texture.resource_path)
				if (
					existing != null
					and existing.texture_region_size == want_size
					and str(existing.resource_name) == str(def.name)
					and texture_path == str(def.path)
				):
					continue
			physics_snap = _snapshot_atlas_physics(tileset, source_id)
			tileset.remove_source(source_id)
		var atlas := _build_atlas(def)
		tileset.add_source(atlas, source_id)
		_restore_atlas_physics(tileset, source_id, physics_snap)
		added += 1
	return added


static func _snapshot_atlas_physics(tileset: TileSet, source_id: int) -> Dictionary:
	## atlas_coords -> Array[PackedVector2Array] polygons on physics layer 0.
	var out: Dictionary = {}
	if tileset == null or tileset.get_physics_layers_count() <= 0:
		return out
	var atlas := tileset.get_source(source_id) as TileSetAtlasSource
	if atlas == null:
		return out
	for i in range(atlas.get_tiles_count()):
		var coords := atlas.get_tile_id(i)
		var td := atlas.get_tile_data(coords, 0)
		if td == null:
			continue
		var poly_count := td.get_collision_polygons_count(0)
		if poly_count <= 0:
			continue
		var polys: Array = []
		for pi in range(poly_count):
			polys.append(td.get_collision_polygon_points(0, pi))
		out[coords] = polys
	return out


static func _restore_atlas_physics(tileset: TileSet, source_id: int, snap: Dictionary) -> void:
	if snap.is_empty() or tileset == null or tileset.get_physics_layers_count() <= 0:
		return
	var atlas := tileset.get_source(source_id) as TileSetAtlasSource
	if atlas == null:
		return
	for coords_v in snap.keys():
		var coords: Vector2i = coords_v as Vector2i
		if not atlas.has_tile(coords):
			continue
		var td := atlas.get_tile_data(coords, 0)
		if td == null:
			continue
		var polys: Array = snap[coords_v] as Array
		## Clear any default polys, then restore authored ones.
		while td.get_collision_polygons_count(0) > 0:
			td.remove_collision_polygon(0, 0)
		for poly_v in polys:
			var poly: PackedVector2Array = poly_v as PackedVector2Array
			td.add_collision_polygon(0)
			td.set_collision_polygon_points(0, td.get_collision_polygons_count(0) - 1, poly)


static func has_flower_animations(tileset: TileSet) -> bool:
	## Legacy name: true if any sheet-1 tile still has a multi-frame animation.
	return _sheet1_has_animations(tileset)


static func _sheet1_has_animations(tileset: TileSet) -> bool:
	if tileset == null or not tileset.has_source(1):
		return false
	var atlas := tileset.get_source(1) as TileSetAtlasSource
	if atlas == null:
		return false
	for i in range(atlas.get_tiles_count()):
		if atlas.get_tile_animation_frames_count(atlas.get_tile_id(i)) > 1:
			return true
	return false


## Strips every animation on sheet 1 and restores flower atlas cells. Saves if changed.
static func repair_sheet1_field_animations(tileset: TileSet) -> bool:
	if tileset == null or not tileset.has_source(1):
		return false
	var atlas := tileset.get_source(1) as TileSetAtlasSource
	if atlas == null:
		return false
	var changed := false
	## Snapshot ids first — frame-count changes can affect atlas layout.
	var coords_list: Array[Vector2i] = []
	for i in range(atlas.get_tiles_count()):
		coords_list.append(atlas.get_tile_id(i))
	for coords in coords_list:
		if atlas.get_tile_animation_frames_count(coords) > 1:
			atlas.set_tile_animation_frames_count(coords, 1)
			changed = true
	for flower in SHEET_1_FLOWER_TILES:
		if not atlas.has_tile(flower):
			atlas.create_tile(flower)
			changed = true
	if not changed:
		return false
	var err := ResourceSaver.save(tileset, TILESET_PATH)
	if err != OK:
		push_error("Artwork16TileSetBuilder: failed to save stripped sheet-1 anims (%s)" % err)
		return false
	return true


static func _build_atlas(def: Dictionary) -> TileSetAtlasSource:
	var atlas := TileSetAtlasSource.new()
	atlas.resource_name = def.name
	var region_size: Vector2i = TILE_SIZE
	if def.has("region_size"):
		region_size = def["region_size"] as Vector2i
	atlas.texture_region_size = region_size
	atlas.use_texture_padding = true
	var texture := _load_texture(str(def.path))
	if texture == null:
		push_error("Artwork16TileSetBuilder: missing texture %s" % def.path)
		return atlas
	atlas.texture = texture
	_create_tiles_from_texture(atlas, texture, region_size)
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


static func _create_tiles_from_texture(
	atlas: TileSetAtlasSource,
	texture: Texture2D,
	region_size: Vector2i = TILE_SIZE,
) -> void:
	var image := texture.get_image()
	if image.is_empty():
		return
	if image.is_compressed():
		image.decompress()
	var cols := int(float(image.get_width()) / float(region_size.x))
	var rows := int(float(image.get_height()) / float(region_size.y))
	for cell_y in range(rows):
		for cell_x in range(cols):
			if not _region_has_pixel(image, cell_x, cell_y, region_size):
				continue
			var coords := Vector2i(cell_x, cell_y)
			if not atlas.has_tile(coords):
				atlas.create_tile(coords)


static func _region_has_pixel(
	image: Image,
	cell_x: int,
	cell_y: int,
	region_size: Vector2i = TILE_SIZE,
) -> bool:
	var start_x := cell_x * region_size.x
	var start_y := cell_y * region_size.y
	for y in range(region_size.y):
		for x in range(region_size.x):
			if image.get_pixel(start_x + x, start_y + y).a > 0.05:
				return true
	return false
