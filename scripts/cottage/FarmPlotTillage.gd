class_name FarmPlotTillage
extends Node
## Player-tilled dirt overlays on grass maps.
## GameState.farm_tilled is the source of truth. On streamed maps only cells in
## loaded chunks are painted onto the FarmPlots layer; unload clears visuals only.

const LAYER_NAME := &"FarmPlots"
const FARM_PLOTS_TEX := "res://assets/home/craftpix/sprites/farm_plots.png"
## Authored atlas cell in farm_plots.png (32×32 regions).
const SOURCE_ATLAS := Vector2i(5, 7)
const SOURCE_REGION_PX := 32
const MAP_TILE_PX := 16
## Local FarmPlots TileSet uses a single 16×16 source tile.
const LOCAL_SOURCE_ID := 0
const LOCAL_ATLAS := Vector2i(0, 0)

var _map: Node2D
var _scene_id := ""
var _layer: TileMapLayer
var _dirt_tileset: TileSet
## When true, only paint cells for chunks in _loaded_chunks.
var _streaming := false
var _chunk_size := 10
var _loaded_chunks: Dictionary = {} ## Vector2i -> true
## chunk -> Dictionary of cell keys "x,y" -> Vector2i (fast scatter/clear)
var _cells_by_chunk: Dictionary = {}


## streaming_chunk_size > 0 enables chunk streaming (paint only loaded chunks).
## Call scatter_chunk for already-loaded chunks after setup in that mode.
func setup(map: Node2D, scene_id: String, streaming_chunk_size: int = -1) -> void:
	_map = map
	_scene_id = scene_id
	name = "FarmPlotTillage"
	_streaming = streaming_chunk_size > 0
	_chunk_size = maxi(1, streaming_chunk_size) if _streaming else 10
	_loaded_chunks.clear()
	_ensure_layer()
	_rebuild_index_from_save()
	if _streaming:
		if _layer != null:
			_layer.clear()
	else:
		_paint_all_from_index()


func scatter_chunk(chunk: Vector2i, chunk_size_tiles: int = -1) -> void:
	if chunk_size_tiles > 0:
		_chunk_size = chunk_size_tiles
	_ensure_layer()
	if _layer == null:
		return
	_loaded_chunks[chunk] = true
	var cells: Dictionary = _cells_by_chunk.get(chunk, {})
	for cell_v in cells.values():
		var cell: Vector2i = cell_v as Vector2i
		_layer.set_cell(cell, LOCAL_SOURCE_ID, LOCAL_ATLAS, 0)


## Remove painted cells for this chunk. Does not touch GameState.
func clear_chunk(chunk: Vector2i, _chunk_size_tiles: int = -1) -> void:
	_ensure_layer()
	if _layer == null:
		return
	_loaded_chunks.erase(chunk)
	var cells: Dictionary = _cells_by_chunk.get(chunk, {})
	for cell_v in cells.values():
		var cell: Vector2i = cell_v as Vector2i
		_layer.erase_cell(cell)


## Toggle dirt at a map tile. Returns true if dirt is now present.
## Save data always updates; the layer updates only when that chunk is loaded
## (or when not streaming).
func toggle_at_tile(tile: Vector2i) -> bool:
	_ensure_layer()
	if GameState.has_farm_till(_scene_id, tile):
		GameState.clear_farm_till(_scene_id, tile)
		_index_remove(tile)
		if _should_paint_tile(tile) and _layer != null:
			_layer.erase_cell(tile)
		return false
	GameState.set_farm_till(_scene_id, tile)
	_index_add(tile)
	if _should_paint_tile(tile) and _layer != null:
		_layer.set_cell(tile, LOCAL_SOURCE_ID, LOCAL_ATLAS, 0)
	return true


func is_dirt_at(tile: Vector2i) -> bool:
	return GameState.has_farm_till(_scene_id, tile)


func _should_paint_tile(tile: Vector2i) -> bool:
	if not _streaming:
		return true
	return _loaded_chunks.has(_tile_to_chunk(tile))


func _tile_to_chunk(tile: Vector2i) -> Vector2i:
	var size := float(_chunk_size)
	return Vector2i(
		int(floor(float(tile.x) / size)),
		int(floor(float(tile.y) / size)),
	)


func _cell_key(cell: Vector2i) -> StringName:
	return StringName("%d,%d" % [cell.x, cell.y])


func _rebuild_index_from_save() -> void:
	_cells_by_chunk.clear()
	for cell in GameState.get_farm_tilled_cells(_scene_id):
		_index_add(cell)


func _index_add(tile: Vector2i) -> void:
	var chunk := _tile_to_chunk(tile)
	if not _cells_by_chunk.has(chunk):
		_cells_by_chunk[chunk] = {}
	(_cells_by_chunk[chunk] as Dictionary)[_cell_key(tile)] = tile


func _index_remove(tile: Vector2i) -> void:
	var chunk := _tile_to_chunk(tile)
	if not _cells_by_chunk.has(chunk):
		return
	var cells: Dictionary = _cells_by_chunk[chunk]
	cells.erase(_cell_key(tile))
	if cells.is_empty():
		_cells_by_chunk.erase(chunk)


func _paint_all_from_index() -> void:
	_ensure_layer()
	if _layer == null:
		return
	_layer.clear()
	for cells_v in _cells_by_chunk.values():
		var cells: Dictionary = cells_v as Dictionary
		for cell_v in cells.values():
			var cell: Vector2i = cell_v as Vector2i
			_layer.set_cell(cell, LOCAL_SOURCE_ID, LOCAL_ATLAS, 0)


func _ensure_layer() -> void:
	if _map == null:
		return
	if _layer != null and is_instance_valid(_layer):
		if _layer.tile_set == null:
			_layer.tile_set = _get_dirt_tileset()
		return
	_layer = _map.get_node_or_null(String(LAYER_NAME)) as TileMapLayer
	if _layer == null:
		_layer = TileMapLayer.new()
		_layer.name = String(LAYER_NAME)
		_layer.z_index = 1
		_layer.y_sort_enabled = false
		_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_map.add_child(_layer)
		var donor := _map.get_node_or_null("Paths") as TileMapLayer
		if donor == null:
			donor = _map.get_node_or_null("Ground") as TileMapLayer
		if donor != null:
			_map.move_child(_layer, donor.get_index() + 1)
	_layer.tile_set = _get_dirt_tileset()
	_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _get_dirt_tileset() -> TileSet:
	if _dirt_tileset != null:
		return _dirt_tileset
	_dirt_tileset = _build_dirt_tileset()
	return _dirt_tileset


func _build_dirt_tileset() -> TileSet:
	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(MAP_TILE_PX, MAP_TILE_PX)
	var full := load(FARM_PLOTS_TEX) as Texture2D
	if full == null:
		push_warning("FarmPlotTillage: missing farm_plots texture")
		return tileset
	var img := full.get_image()
	if img == null:
		push_warning("FarmPlotTillage: could not read farm_plots image")
		return tileset
	if img.is_compressed():
		img.decompress()
	var region := Rect2i(
		SOURCE_ATLAS.x * SOURCE_REGION_PX,
		SOURCE_ATLAS.y * SOURCE_REGION_PX,
		SOURCE_REGION_PX,
		SOURCE_REGION_PX,
	)
	if not Rect2i(Vector2i.ZERO, img.get_size()).encloses(region):
		push_warning("FarmPlotTillage: atlas %s out of bounds" % SOURCE_ATLAS)
		return tileset
	var dirt := img.get_region(region)
	dirt.resize(MAP_TILE_PX, MAP_TILE_PX, Image.INTERPOLATE_NEAREST)
	var tex := ImageTexture.create_from_image(dirt)
	var src := TileSetAtlasSource.new()
	src.texture = tex
	src.texture_region_size = Vector2i(MAP_TILE_PX, MAP_TILE_PX)
	src.create_tile(LOCAL_ATLAS)
	tileset.add_source(src, LOCAL_SOURCE_ID)
	return tileset
