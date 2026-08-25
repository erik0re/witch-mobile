class_name ForestPathGrassOverlay
extends Node
## Mirrors Paths tiles with grass-fringe overlays tinted to match filler ground.

const SHADER := preload("res://shaders/path_grass_overlay.gdshader")
const LAYER_NAME := &"PathGrass"
const PATH_SMALL_SOURCE := 29
const PATH_LARGE_SOURCE := 30
const GRASS_SMALL_SOURCE := 31
const GRASS_LARGE_SOURCE := 32

var _map: Node2D
var _paths: TileMapLayer
var _layer: TileMapLayer
var _filler: ForestFillerGround


func setup(map: Node2D, filler: ForestFillerGround) -> void:
	_map = map
	_filler = filler
	name = "PathGrassCtrl"
	_ensure_layer()
	_apply_material()
	sync_all()


func sync_all() -> void:
	_ensure_layer()
	if _layer == null or _paths == null:
		return
	_layer.clear()
	for cell in _paths.get_used_cells():
		_sync_cell(cell)


func sync_chunk(chunk: Vector2i, chunk_size_tiles: int) -> void:
	_ensure_layer()
	if _layer == null or _paths == null:
		return
	var size := maxi(1, chunk_size_tiles)
	var origin := chunk * size
	for y in range(size):
		for x in range(size):
			_sync_cell(origin + Vector2i(x, y))


func clear_chunk(chunk: Vector2i, chunk_size_tiles: int) -> void:
	if _layer == null:
		return
	var size := maxi(1, chunk_size_tiles)
	var origin := chunk * size
	for y in range(size):
		for x in range(size):
			_layer.erase_cell(origin + Vector2i(x, y))


func _ensure_layer() -> void:
	if _map == null:
		return
	_paths = _map.get_node_or_null("Paths") as TileMapLayer
	_layer = _map.get_node_or_null(String(LAYER_NAME)) as TileMapLayer
	if _layer == null:
		_layer = TileMapLayer.new()
		_layer.name = String(LAYER_NAME)
		_map.add_child(_layer)
		if _paths != null:
			_map.move_child(_layer, _paths.get_index() + 1)
	_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_layer.z_as_relative = false
	_layer.y_sort_enabled = false
	_layer.collision_enabled = false
	if _paths != null:
		_layer.tile_set = _paths.tile_set
		_layer.z_index = _paths.z_index
		_layer.position = _paths.position
	else:
		_layer.z_index = 1


func _apply_material() -> void:
	if _layer == null:
		return
	var mat := _layer.material as ShaderMaterial
	if mat == null or mat.shader != SHADER:
		mat = ShaderMaterial.new()
		mat.shader = SHADER
		_layer.material = mat
	if _filler != null:
		_filler.apply_pattern_to(mat)


func _sync_cell(cell: Vector2i) -> void:
	if _layer == null or _paths == null:
		return
	var sid := _paths.get_cell_source_id(cell)
	var grass_sid := _grass_source_for(sid)
	if grass_sid < 0:
		_layer.erase_cell(cell)
		return
	var tileset := _layer.tile_set
	if tileset == null or not tileset.has_source(grass_sid):
		_layer.erase_cell(cell)
		return
	var atlas := _paths.get_cell_atlas_coords(cell)
	var src := tileset.get_source(grass_sid) as TileSetAtlasSource
	if src == null or not src.has_tile(atlas):
		_layer.erase_cell(cell)
		return
	_layer.set_cell(cell, grass_sid, atlas, _paths.get_cell_alternative_tile(cell))


func _grass_source_for(path_source: int) -> int:
	if path_source == PATH_SMALL_SOURCE:
		return GRASS_SMALL_SOURCE
	if path_source == PATH_LARGE_SOURCE:
		return GRASS_LARGE_SOURCE
	return -1
