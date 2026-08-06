class_name ForestAuthoredStore
extends Resource
## Packed authored tiles for Forest Two streaming.
## Cells are stored per chunk so runtime can load without scanning a full TileMap.

const STORE_PATH := "res://assets/home/craftpix/forest_two_authored.tres"
const LEGACY_STORE_PATH := "res://assets/home/craftpix/forest_two_authored.res"
## Each authored cell: layer_index, x, y, source, atlas_x, atlas_y, alt
const INTS_PER_CELL := 7

@export var chunk_size_tiles: int = 10
## Square legacy field — prefer world_chunks when non-zero.
@export var world_chunk_count: int = 40
## World size in chunks (width × height). Supports tall maps (e.g. 40×80).
@export var world_chunks: Vector2i = Vector2i(40, 40)
## TileMapLayer node names in paint order (index used in packed cell data).
@export var layer_names: PackedStringArray = PackedStringArray()
## "cx,cy" -> PackedInt32Array of authored cells in that chunk.
@export var chunks: Dictionary = {}
## Cells whose chunk falls outside the streamed world grid (return path, etc.).
@export var out_of_world: PackedInt32Array = PackedInt32Array()
## Unique ground tiles for procedural fill: source, atlas_x, atlas_y, alt (repeating).
@export var ground_palette: PackedInt32Array = PackedInt32Array()
@export var ground_layer_name: String = "Ground"
@export var cell_count: int = 0


static func store_exists() -> bool:
	return ResourceLoader.exists(STORE_PATH) or ResourceLoader.exists(LEGACY_STORE_PATH)


static func load_store() -> Resource:
	if ResourceLoader.exists(STORE_PATH):
		return load(STORE_PATH)
	if ResourceLoader.exists(LEGACY_STORE_PATH):
		return load(LEGACY_STORE_PATH)
	return null


static func resolve_world_chunks(store: Resource) -> Vector2i:
	if store == null:
		return Vector2i(40, 40)
	var wc := Vector2i.ZERO
	if store.get("world_chunks") != null:
		wc = store.get("world_chunks") as Vector2i
	if wc.x > 0 and wc.y > 0:
		return wc
	var n := maxi(1, int(store.get("world_chunk_count")))
	return Vector2i(n, n)


static func bake_from_forest(forest: Node2D) -> Resource:
	var store := new()
	if forest == null:
		return store
	store.chunk_size_tiles = maxi(1, int(forest.get("chunk_size_tiles")) if "chunk_size_tiles" in forest else 10)
	var wc := Vector2i(40, 40)
	if "world_chunks" in forest:
		wc = forest.get("world_chunks") as Vector2i
	elif "world_chunk_count" in forest:
		var n := maxi(1, int(forest.get("world_chunk_count")))
		wc = Vector2i(n, n)
	wc = Vector2i(maxi(1, wc.x), maxi(1, wc.y))
	store.world_chunks = wc
	store.world_chunk_count = maxi(wc.x, wc.y)
	var layers: Array[TileMapLayer] = []
	for child in forest.get_children():
		if child is TileMapLayer:
			layers.append(child as TileMapLayer)
			store.layer_names.append(child.name)
	var ground: TileMapLayer = forest.get_node_or_null("Ground") as TileMapLayer
	if ground != null:
		store.ground_layer_name = ground.name
	var ground_seen: Dictionary = {}
	var total := 0
	for layer_index in layers.size():
		var layer := layers[layer_index]
		for cell in layer.get_used_cells():
			var sid := layer.get_cell_source_id(cell)
			if sid < 0:
				continue
			var atlas := layer.get_cell_atlas_coords(cell)
			var alt := layer.get_cell_alternative_tile(cell)
			var chunk := _tile_to_chunk(cell, store.chunk_size_tiles)
			var packed := PackedInt32Array([
				layer_index, cell.x, cell.y, sid, atlas.x, atlas.y, alt,
			])
			if _chunk_in_world(chunk, store.world_chunks):
				var key := _chunk_key(chunk)
				if not store.chunks.has(key):
					store.chunks[key] = PackedInt32Array()
				var bucket: PackedInt32Array = store.chunks[key]
				bucket.append_array(packed)
				store.chunks[key] = bucket
			else:
				var oob := store.out_of_world
				oob.append_array(packed)
				store.out_of_world = oob
			total += 1
			if layer == ground:
				var gkey := "%d:%d,%d:%d" % [sid, atlas.x, atlas.y, alt]
				if not ground_seen.has(gkey):
					ground_seen[gkey] = true
					var palette := store.ground_palette
					palette.append_array(PackedInt32Array([sid, atlas.x, atlas.y, alt]))
					store.ground_palette = palette
	store.cell_count = total
	if store.ground_palette.is_empty():
		store.ground_palette = PackedInt32Array([13, 0, 0, 0, 0, 0, 0, 0])
	return store


func save(path: String = STORE_PATH) -> Error:
	return ResourceSaver.save(self, path)


func layer_index_of(layer_name: String) -> int:
	for i in layer_names.size():
		if layer_names[i] == layer_name:
			return i
	return -1


func has_chunk(chunk: Vector2i) -> bool:
	return chunks.has(_chunk_key(chunk))


## Returns dictionaries: { "layer": String, "cell": Vector2i, "source": int, "atlas": Vector2i, "alt": int }
func iter_chunk_cells(chunk: Vector2i) -> Array[Dictionary]:
	return _decode_bucket(chunks.get(_chunk_key(chunk), PackedInt32Array()) as PackedInt32Array)


func iter_out_of_world_cells() -> Array[Dictionary]:
	return _decode_bucket(out_of_world)


func iter_ground_palette() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var i := 0
	while i + 3 < ground_palette.size():
		out.append({
			"source": ground_palette[i],
			"atlas": Vector2i(ground_palette[i + 1], ground_palette[i + 2]),
			"alt": ground_palette[i + 3],
		})
		i += 4
	return out


func _decode_bucket(bucket: PackedInt32Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var i := 0
	while i + INTS_PER_CELL - 1 < bucket.size():
		var li := bucket[i]
		var layer_name := layer_names[li] if li >= 0 and li < layer_names.size() else ""
		out.append({
			"layer": layer_name,
			"cell": Vector2i(bucket[i + 1], bucket[i + 2]),
			"source": bucket[i + 3],
			"atlas": Vector2i(bucket[i + 4], bucket[i + 5]),
			"alt": bucket[i + 6],
		})
		i += INTS_PER_CELL
	return out


static func _chunk_key(chunk: Vector2i) -> StringName:
	return StringName("%d,%d" % [chunk.x, chunk.y])


static func _tile_to_chunk(tile: Vector2i, chunk_size: int) -> Vector2i:
	var size := float(maxi(1, chunk_size))
	return Vector2i(int(floor(float(tile.x) / size)), int(floor(float(tile.y) / size)))


static func _chunk_in_world(chunk: Vector2i, world: Variant) -> bool:
	var wc := Vector2i(40, 40)
	if world is Vector2i:
		wc = world as Vector2i
	elif world is int:
		var n := maxi(1, world as int)
		wc = Vector2i(n, n)
	return chunk.x >= 0 and chunk.y >= 0 and chunk.x < wc.x and chunk.y < wc.y
