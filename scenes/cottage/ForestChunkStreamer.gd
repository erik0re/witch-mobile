class_name ForestChunkStreamer
extends Node
## Streams ground tiles, flowers, trees, plots, and pets around the player.
## Prefers a packed ForestAuthoredStore so ForestTwo.tscn can stay tile-empty.
## Bootstraps a small sync ring under the player; the outer ring streams ahead.

const DEFAULT_CHUNK_SIZE_TILES := 10
const DEFAULT_WORLD_CHUNKS := 40
## Prefetch ring so foliage finishes before it hits the camera edge.
const LOAD_RADIUS_CHUNKS := 3
## Keep unloaded farther out than load so boundary churn doesn't flip trees.
const UNLOAD_RADIUS_CHUNKS := 4
## Sync-load this Chebyshev ring at setup / scene enter (rest streams).
const BOOTSTRAP_RADIUS_CHUNKS := 1
## Columns per frame — high enough that the prefetch ring stays ahead of walk.
const COLUMNS_PER_FRAME := 3

var chunk_size_tiles: int = DEFAULT_CHUNK_SIZE_TILES
var world_chunks: Vector2i = Vector2i(DEFAULT_WORLD_CHUNKS, DEFAULT_WORLD_CHUNKS)

var _forest: Node2D
var _layers: Array[TileMapLayer] = []
var _layers_by_name: Dictionary = {} ## StringName -> TileMapLayer
var _ground: TileMapLayer
var _flower_scatter: ForestFlowerScatter
var _tree_scatter: ForestTreeScatter
var _edge_bush_scatter: ForestEdgeBushScatter
var _plot_manager: ForestPlotManager
var _player: Node2D
var _tile_size := 16
var _current_chunk := Vector2i(99999, 99999)
var _load_radius := LOAD_RADIUS_CHUNKS
var _unload_radius := UNLOAD_RADIUS_CHUNKS
var _loaded: Dictionary = {} ## Vector2i -> true when fully loaded
var _loading: Dictionary = {} ## Vector2i -> next column index to place (0..chunk_size)
var _streamed_cells: Dictionary = {} ## Vector2i chunk -> Array[Dictionary] {layer, cell}
var _ground_palette: Array[Dictionary] = []
## Legacy fallback when no pack is present: layer_name -> { "x,y" -> tile data }
var _authored_by_layer: Dictionary = {}
var _authored_ground_keys: Dictionary = {}
var _queue: Array[Vector2i] = []
var _store: Resource
## chunk -> { local_col(int) -> Array[Dictionary authored entries] }
var _chunk_column_cache: Dictionary = {}
## chunk -> Dictionary cell_key -> true for authored ground
var _chunk_ground_keys: Dictionary = {}

const _STORE_SCRIPT := preload("res://scripts/cottage/ForestAuthoredStore.gd")


func setup(forest: Node2D, player: Node2D, tile_size: int = 16) -> void:
	_forest = forest
	_player = player
	_tile_size = tile_size
	_collect_layers()
	_ground = forest.get_node_or_null("Ground") as TileMapLayer
	_flower_scatter = forest.get_node_or_null("FlowerScatterCtrl") as ForestFlowerScatter
	if _flower_scatter != null:
		## Layer must exist before clear/stream so it participates in unload.
		_flower_scatter.configure(forest, float(forest.get("filler_ground_seed")) if "filler_ground_seed" in forest else 17.0)
		_collect_layers()
	_tree_scatter = forest.get_node_or_null("TreeScatterCtrl") as ForestTreeScatter
	if _tree_scatter != null:
		_tree_scatter.configure(forest, float(forest.get("filler_ground_seed")) if "filler_ground_seed" in forest else 17.0)
	_edge_bush_scatter = forest.get_node_or_null("EdgeBushScatterCtrl") as ForestEdgeBushScatter
	if _edge_bush_scatter != null:
		_edge_bush_scatter.configure(forest, float(forest.get("filler_ground_seed")) if "filler_ground_seed" in forest else 17.0)
	_plot_manager = forest.get_node_or_null("PlotManager") as ForestPlotManager
	if "chunk_size_tiles" in forest:
		chunk_size_tiles = maxi(1, int(forest.get("chunk_size_tiles")))
	if "world_chunks" in forest:
		var wc: Vector2i = forest.get("world_chunks") as Vector2i
		world_chunks = Vector2i(maxi(1, wc.x), maxi(1, wc.y))
	elif "world_chunk_count" in forest:
		var n := maxi(1, int(forest.get("world_chunk_count")))
		world_chunks = Vector2i(n, n)
	_apply_world_size()
	if not _load_authored_store():
		_capture_authored_cells()
		_build_ground_palette_from_capture()
	if _plot_manager != null:
		_plot_manager.rebind_chunk_size(chunk_size_tiles)
		_plot_manager.set_chunk_loaded_checker(is_chunk_loaded)
	_clear_all_layers()
	_restore_out_of_world_authored()
	_load_radius = LOAD_RADIUS_CHUNKS
	_unload_radius = maxi(UNLOAD_RADIUS_CHUNKS, LOAD_RADIUS_CHUNKS)
	## Sync-load a tight ring under the player; stream the outer prefetch ring.
	if _player != null:
		var center := _tile_to_chunk(_world_to_tile(_player.position))
		_current_chunk = center
		for dy in range(-BOOTSTRAP_RADIUS_CHUNKS, BOOTSTRAP_RADIUS_CHUNKS + 1):
			for dx in range(-BOOTSTRAP_RADIUS_CHUNKS, BOOTSTRAP_RADIUS_CHUNKS + 1):
				var c := center + Vector2i(dx, dy)
				if _chunk_in_world(c):
					_instant_load_chunk(c)
	_sync_chunks(true)
	set_process(true)


func is_chunk_loaded(chunk: Vector2i) -> bool:
	return _loaded.has(chunk)


func is_chunk_in_world(chunk: Vector2i) -> bool:
	return _chunk_in_world(chunk)


func get_current_chunk() -> Vector2i:
	return _current_chunk


func get_loaded_chunks() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for key in _loaded.keys():
		out.append(key as Vector2i)
	return out


func get_world_size_tiles() -> Vector2i:
	return Vector2i(world_chunks.x * chunk_size_tiles, world_chunks.y * chunk_size_tiles)


func uses_authored_store() -> bool:
	return _store != null


func _collect_layers() -> void:
	_layers.clear()
	_layers_by_name.clear()
	if _forest == null:
		return
	for child in _forest.get_children():
		if child is TileMapLayer:
			var layer := child as TileMapLayer
			## Player-tilled dirt overlays persist outside the authored stream.
			if layer.name == "FarmPlots":
				continue
			_layers.append(layer)
			_layers_by_name[StringName(layer.name)] = layer


func _apply_world_size() -> void:
	if _forest == null:
		return
	var size := get_world_size_tiles()
	if "map_size_tiles" in _forest:
		_forest.set("map_size_tiles", size)


func _load_authored_store() -> bool:
	_store = _STORE_SCRIPT.load_store()
	if _store == null:
		push_warning(
			"ForestChunkStreamer: no authored pack at %s — falling back to live TileMap capture."
			% _STORE_SCRIPT.STORE_PATH
		)
		return false
	if int(_store.get("chunk_size_tiles")) > 0:
		chunk_size_tiles = int(_store.get("chunk_size_tiles"))
	world_chunks = _STORE_SCRIPT.resolve_world_chunks(_store)
	_apply_world_size()
	_ground_palette = _store.call("iter_ground_palette") as Array
	if _ground_palette.is_empty():
		_ground_palette.append({"source": 13, "atlas": Vector2i(0, 0), "alt": 0})
		_ground_palette.append({"source": 0, "atlas": Vector2i(0, 0), "alt": 0})
	print(
		"ForestChunkStreamer: loaded authored pack (%d cells, %d chunks, world=%dx%d)"
		% [
			int(_store.get("cell_count")),
			(_store.get("chunks") as Dictionary).size(),
			world_chunks.x,
			world_chunks.y,
		]
	)
	return true


func _capture_authored_cells() -> void:
	_authored_by_layer.clear()
	_authored_ground_keys.clear()
	for layer in _layers:
		var layer_key := _layer_key(layer)
		var cells: Dictionary = {}
		for cell in layer.get_used_cells():
			var sid := layer.get_cell_source_id(cell)
			if sid < 0:
				continue
			var key := _cell_key(cell)
			cells[key] = {
				"source": sid,
				"atlas": layer.get_cell_atlas_coords(cell),
				"alt": layer.get_cell_alternative_tile(cell),
			}
			if layer == _ground:
				_authored_ground_keys[key] = true
		_authored_by_layer[layer_key] = cells


func _build_ground_palette_from_capture() -> void:
	_ground_palette.clear()
	var seen: Dictionary = {}
	var ground_key := _layer_key(_ground) if _ground else StringName()
	var authored: Dictionary = _authored_by_layer.get(ground_key, {})
	for _cell_k in authored.keys():
		var data: Dictionary = authored[_cell_k]
		var sid: int = int(data.source)
		var atlas: Vector2i = data.atlas as Vector2i
		var alt: int = int(data.alt)
		var key := "%d:%d,%d:%d" % [sid, atlas.x, atlas.y, alt]
		if seen.has(key):
			continue
		seen[key] = true
		_ground_palette.append({"source": sid, "atlas": atlas, "alt": alt})
	if _ground_palette.is_empty():
		_ground_palette.append({"source": 13, "atlas": Vector2i(0, 0), "alt": 0})
		_ground_palette.append({"source": 0, "atlas": Vector2i(0, 0), "alt": 0})


func _clear_all_layers() -> void:
	for layer in _layers:
		layer.clear()


func _restore_out_of_world_authored() -> void:
	if _store != null:
		for entry_v in _store.call("iter_out_of_world_cells") as Array:
			var entry: Dictionary = entry_v as Dictionary
			var layer := _find_layer(StringName(str(entry.layer)))
			if layer == null:
				continue
			layer.set_cell(
				entry.cell as Vector2i,
				int(entry.source),
				entry.atlas as Vector2i,
				int(entry.alt)
			)
		return
	for layer in _layers:
		var layer_key := _layer_key(layer)
		var authored: Dictionary = _authored_by_layer.get(layer_key, {})
		for cell_k in authored.keys():
			var cell := _parse_cell_key(cell_k)
			if _chunk_in_world(_tile_to_chunk(cell)):
				continue
			var data: Dictionary = authored[cell_k]
			layer.set_cell(cell, int(data.source), data.atlas as Vector2i, int(data.alt))


func _parse_cell_key(cell_k: StringName) -> Vector2i:
	var parts := String(cell_k).split(",")
	if parts.size() < 2:
		return Vector2i.ZERO
	return Vector2i(int(parts[0]), int(parts[1]))


func _process(_delta: float) -> void:
	if _forest == null or _player == null or _layers.is_empty():
		return
	_sync_chunks(false)
	_advance_loading()


func _sync_chunks(force: bool) -> void:
	var tile := _world_to_tile(_player.position)
	var chunk := _tile_to_chunk(tile)
	if not force and chunk == _current_chunk:
		return
	_current_chunk = chunk
	var needed: Dictionary = {}
	var to_enqueue: Array[Vector2i] = []
	for dy in range(-_load_radius, _load_radius + 1):
		for dx in range(-_load_radius, _load_radius + 1):
			var c := chunk + Vector2i(dx, dy)
			if not _chunk_in_world(c):
				continue
			needed[c] = true
			if _loaded.has(c) or _loading.has(c):
				continue
			_loading[c] = 0
			_streamed_cells[c] = []
			to_enqueue.append(c)
	## Near chunks first so content fills around the player sooner.
	to_enqueue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := absi(a.x - chunk.x) + absi(a.y - chunk.y)
		var db := absi(b.x - chunk.x) + absi(b.y - chunk.y)
		return da < db
	)
	for c in to_enqueue:
		_queue.append(c)
	## Unload uses a wider ring so chunks don't thrash at the load boundary.
	var keep: Dictionary = {}
	for dy in range(-_unload_radius, _unload_radius + 1):
		for dx in range(-_unload_radius, _unload_radius + 1):
			var c := chunk + Vector2i(dx, dy)
			if _chunk_in_world(c):
				keep[c] = true
	var to_unload: Array[Vector2i] = []
	for c in _loaded.keys():
		if not keep.has(c):
			to_unload.append(c)
	for c in _loading.keys():
		if not keep.has(c) and not to_unload.has(c):
			to_unload.append(c)
	for c in to_unload:
		_unload_chunk(c)


func _instant_load_chunk(chunk: Vector2i) -> void:
	if _loaded.has(chunk):
		return
	_loading.erase(chunk)
	var qi := _queue.find(chunk)
	if qi >= 0:
		_queue.remove_at(qi)
	_streamed_cells[chunk] = []
	for col in range(chunk_size_tiles):
		_place_chunk_column(chunk, col)
	_loaded[chunk] = true
	_on_chunk_fully_loaded(chunk)


func _advance_loading() -> void:
	var columns_left := COLUMNS_PER_FRAME
	while columns_left > 0 and not _queue.is_empty():
		var chunk: Vector2i = _queue[0]
		if not _loading.has(chunk):
			_queue.pop_front()
			continue
		var col: int = int(_loading[chunk])
		if col >= chunk_size_tiles:
			_loading.erase(chunk)
			_loaded[chunk] = true
			_on_chunk_fully_loaded(chunk)
			_queue.pop_front()
			continue
		_place_chunk_column(chunk, col)
		_loading[chunk] = col + 1
		columns_left -= 1
		if col + 1 >= chunk_size_tiles:
			_loading.erase(chunk)
			_loaded[chunk] = true
			_on_chunk_fully_loaded(chunk)
			_queue.pop_front()


func _on_chunk_fully_loaded(chunk: Vector2i) -> void:
	if _tree_scatter != null:
		_tree_scatter.scatter_chunk(chunk, chunk_size_tiles)
	if _edge_bush_scatter != null:
		_edge_bush_scatter.scatter_chunk(chunk, chunk_size_tiles)
	if _plot_manager != null:
		_plot_manager.scatter_chunk(chunk, chunk_size_tiles)
	if _forest != null and _forest.has_method("on_forest_chunk_loaded"):
		_forest.call("on_forest_chunk_loaded", chunk)


func _place_chunk_column(chunk: Vector2i, local_col: int) -> void:
	var placed: Array = _streamed_cells.get(chunk, [])
	var origin := chunk * chunk_size_tiles
	var x := origin.x + local_col
	## Empty ground cells stay transparent so ForestFillerGround shows through.
	for entry in _authored_entries_for_column(chunk, local_col):
		var layer := _find_layer(StringName(str(entry.layer)))
		if layer == null:
			continue
		var cell: Vector2i = entry.cell as Vector2i
		layer.set_cell(cell, int(entry.source), entry.atlas as Vector2i, int(entry.alt))
		placed.append({"layer": _layer_key(layer), "cell": cell})
	if _flower_scatter != null:
		var flower_layer := _flower_scatter.get_layer()
		var flower_key := _layer_key(flower_layer)
		for cell in _flower_scatter.scatter_column(x, origin.y, chunk_size_tiles):
			placed.append({"layer": flower_key, "cell": cell})
	_streamed_cells[chunk] = placed


func _authored_entries_for_column(chunk: Vector2i, local_col: int) -> Array:
	if _store != null:
		var by_col: Dictionary = _ensure_chunk_column_cache(chunk)
		return by_col.get(local_col, []) as Array
	## Legacy capture path.
	var origin := chunk * chunk_size_tiles
	var x := origin.x + local_col
	var out: Array = []
	for local_row in range(chunk_size_tiles):
		var cell := Vector2i(x, origin.y + local_row)
		var cell_k := _cell_key(cell)
		for layer in _layers:
			var layer_key := _layer_key(layer)
			var authored: Dictionary = _authored_by_layer.get(layer_key, {})
			if not authored.has(cell_k):
				continue
			var data: Dictionary = authored[cell_k]
			out.append({
				"layer": String(layer_key),
				"cell": cell,
				"source": int(data.source),
				"atlas": data.atlas as Vector2i,
				"alt": int(data.alt),
			})
	return out


func _ensure_chunk_column_cache(chunk: Vector2i) -> Dictionary:
	if _chunk_column_cache.has(chunk):
		return _chunk_column_cache[chunk] as Dictionary
	var by_col: Dictionary = {}
	var ground_keys: Dictionary = {}
	var origin := chunk * chunk_size_tiles
	for entry_v in _store.call("iter_chunk_cells", chunk) as Array:
		var entry: Dictionary = entry_v as Dictionary
		var cell: Vector2i = entry.cell as Vector2i
		var local_col := cell.x - origin.x
		if local_col < 0 or local_col >= chunk_size_tiles:
			continue
		if not by_col.has(local_col):
			by_col[local_col] = []
		(by_col[local_col] as Array).append(entry)
		if str(entry.layer) == str(_store.get("ground_layer_name")):
			ground_keys[_cell_key(cell)] = true
	_chunk_column_cache[chunk] = by_col
	_chunk_ground_keys[chunk] = ground_keys
	return by_col


func _ensure_chunk_ground_keys(chunk: Vector2i) -> Dictionary:
	if _store != null:
		_ensure_chunk_column_cache(chunk)
		return _chunk_ground_keys.get(chunk, {}) as Dictionary
	return _authored_ground_keys


func _unload_chunk(chunk: Vector2i) -> void:
	var placed: Array = _streamed_cells.get(chunk, [])
	for entry_v in placed:
		var entry: Dictionary = entry_v as Dictionary
		var layer := _find_layer(entry.get("layer", StringName()))
		if layer == null:
			continue
		var cell: Vector2i = entry.cell as Vector2i
		layer.erase_cell(cell)
	_streamed_cells.erase(chunk)
	_loaded.erase(chunk)
	_loading.erase(chunk)
	_chunk_column_cache.erase(chunk)
	_chunk_ground_keys.erase(chunk)
	if _tree_scatter != null:
		_tree_scatter.clear_chunk(chunk)
	if _edge_bush_scatter != null:
		_edge_bush_scatter.clear_chunk(chunk)
	if _plot_manager != null:
		_plot_manager.clear_chunk(chunk)
	if _forest != null and _forest.has_method("on_forest_chunk_unloaded"):
		_forest.call("on_forest_chunk_unloaded", chunk)
	var qi := _queue.find(chunk)
	if qi >= 0:
		_queue.remove_at(qi)


func _pick_tile(cell: Vector2i) -> Dictionary:
	if _ground_palette.is_empty():
		return {"source": 0, "atlas": Vector2i.ZERO, "alt": 0}
	var h := int(hash(cell) ^ hash(chunk_size_tiles))
	var idx := posmod(h, _ground_palette.size())
	return _ground_palette[idx]


func _chunk_in_world(chunk: Vector2i) -> bool:
	return (
		chunk.x >= 0 and chunk.y >= 0
		and chunk.x < world_chunks.x and chunk.y < world_chunks.y
	)


func _tile_to_chunk(tile: Vector2i) -> Vector2i:
	return Vector2i(
		int(floor(float(tile.x) / float(chunk_size_tiles))),
		int(floor(float(tile.y) / float(chunk_size_tiles)))
	)


func _world_to_tile(world_pos: Vector2) -> Vector2i:
	return Vector2i(
		int(floor(world_pos.x / float(_tile_size))),
		int(floor(world_pos.y / float(_tile_size)))
	)


func _cell_key(cell: Vector2i) -> StringName:
	return StringName("%d,%d" % [cell.x, cell.y])


func _layer_key(layer: TileMapLayer) -> StringName:
	if layer == null:
		return StringName()
	return StringName(layer.name)


func _find_layer(layer_key: StringName) -> TileMapLayer:
	if _layers_by_name.has(layer_key):
		return _layers_by_name[layer_key] as TileMapLayer
	for layer in _layers:
		if _layer_key(layer) == layer_key:
			return layer
	return null
