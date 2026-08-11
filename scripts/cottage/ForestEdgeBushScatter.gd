class_name ForestEdgeBushScatter
extends Node
## Layered edge bushes around Forest Home / Forest Two map borders.
## Leaves gaps at exit / entry zones. Chunk-aware for Forest Two streaming.

const TILE_PX := 16.0
const BUSH_TEXTURES: Array[Texture2D] = [
	preload("res://assets/home/craftpix/sprites/edge_bushes/edge_bush_1.png"),
	preload("res://assets/home/craftpix/sprites/edge_bushes/edge_bush_2.png"),
]

const SIDE_WEST := 1
const SIDE_EAST := 2
const SIDE_NORTH := 4
const SIDE_SOUTH := 8

## Only the outermost tile ring — bushes are then pushed outward so their
## inner edge just kisses the walkable / unwalkable map border.
@export_range(1, 8, 1) var edge_depth_tiles: int = 1
@export_range(1, 4, 1) var cell_step: int = 1
@export_range(0.0, 1.0, 0.01) var density: float = 0.70
@export_range(1, 4, 1) var layers_per_cell_min: int = 1
@export_range(1, 5, 1) var layers_per_cell_max: int = 1
@export_range(0.5, 1.5, 0.05) var scale_min: float = 0.7
@export_range(0.5, 1.5, 0.05) var scale_max: float = 1.0
@export_range(0.0, 3.0, 0.05) var position_jitter: float = 1.0
## How far the bush's inner edge pokes into walkable space (px).
@export_range(0.0, 48.0, 1.0) var inward_cover_px: float = 6.0
@export_range(0, 8, 1) var gap_pad_tiles: int = 2
@export_range(1, 48, 1) var bushes_per_frame: int = 16

var _forest: Node2D
var _seed: int = 91
var _map_size_tiles: Vector2i = Vector2i.ZERO
var _gap_rects: Array[Rect2i] = []
var _bushes_by_chunk: Dictionary = {}
var _spawn_queue: Array[Dictionary] = []
var _pending_spawns: Dictionary = {}
var _part_cache: Dictionary = {}
var _queue_was_active := false


func configure(forest: Node2D, scatter_seed: float = 91.0) -> void:
	_forest = forest
	_seed = int(scatter_seed) ^ 0xEDB05A
	_refresh_map_size()
	_part_cache.clear()
	set_process(true)


func set_gap_rects(rects: Array) -> void:
	_gap_rects.clear()
	for item in rects:
		if item is Rect2i:
			_gap_rects.append(item as Rect2i)


func _process(_delta: float) -> void:
	if _spawn_queue.is_empty():
		_queue_was_active = false
		return
	_queue_was_active = true
	var budget := bushes_per_frame
	while budget > 0 and not _spawn_queue.is_empty():
		var job: Dictionary = _spawn_queue.pop_front()
		var chunk: Vector2i = job["chunk"] as Vector2i
		_pending_spawns[chunk] = maxi(0, int(_pending_spawns.get(chunk, 0)) - 1)
		if not _bushes_by_chunk.has(chunk):
			continue
		var entry := _spawn_bush(job)
		if not entry.is_empty():
			(_bushes_by_chunk[chunk] as Array).append(entry)
		budget -= 1


func await_spawn_queue_idle() -> void:
	var guard := 2400
	while guard > 0 and not _spawn_queue.is_empty():
		await get_tree().process_frame
		guard -= 1


func scatter_map(map_size_tiles: Vector2i) -> void:
	clear_all()
	_map_size_tiles = Vector2i(maxi(0, map_size_tiles.x), maxi(0, map_size_tiles.y))
	var map_chunk := Vector2i(-1, -1)
	_bushes_by_chunk[map_chunk] = []
	for y in range(0, map_size_tiles.y, cell_step):
		for x in range(0, map_size_tiles.x, cell_step):
			_queue_cell(Vector2i(x, y), map_chunk)


func scatter_chunk(chunk: Vector2i, chunk_size: int) -> void:
	if _bushes_by_chunk.has(chunk):
		return
	_refresh_map_size()
	if not _chunk_touches_edge(chunk, chunk_size):
		_bushes_by_chunk[chunk] = []
		return
	_bushes_by_chunk[chunk] = []
	var origin := chunk * chunk_size
	for ly in range(0, chunk_size, cell_step):
		for lx in range(0, chunk_size, cell_step):
			_queue_cell(Vector2i(origin.x + lx, origin.y + ly), chunk)


func clear_chunk(chunk: Vector2i) -> void:
	if not _bushes_by_chunk.has(chunk):
		return
	var kept: Array[Dictionary] = []
	for job in _spawn_queue:
		if (job["chunk"] as Vector2i) != chunk:
			kept.append(job)
	_spawn_queue = kept
	_pending_spawns.erase(chunk)
	var spawned: Array = _bushes_by_chunk[chunk]
	for entry_v in spawned:
		_free_entry(entry_v as Dictionary)
	_bushes_by_chunk.erase(chunk)


func clear_all() -> void:
	_spawn_queue.clear()
	_pending_spawns.clear()
	for chunk_v in _bushes_by_chunk.keys():
		var spawned: Array = _bushes_by_chunk[chunk_v]
		for entry_v in spawned:
			_free_entry(entry_v as Dictionary)
	_bushes_by_chunk.clear()


func _refresh_map_size() -> void:
	if _forest != null and _forest.has_method("get_map_size_tiles"):
		var size: Vector2i = _forest.call("get_map_size_tiles")
		_map_size_tiles = Vector2i(maxi(0, size.x), maxi(0, size.y))
	elif _forest != null and "map_size_tiles" in _forest:
		var size2: Vector2i = _forest.get("map_size_tiles") as Vector2i
		_map_size_tiles = Vector2i(maxi(0, size2.x), maxi(0, size2.y))


func _chunk_touches_edge(chunk: Vector2i, chunk_size: int) -> bool:
	if _map_size_tiles.x <= 0 or _map_size_tiles.y <= 0:
		return false
	var origin := chunk * chunk_size
	var x0 := origin.x
	var y0 := origin.y
	var x1 := origin.x + chunk_size - 1
	var y1 := origin.y + chunk_size - 1
	var d := edge_depth_tiles
	return (
		x0 < d
		or y0 < d
		or x1 >= _map_size_tiles.x - d
		or y1 >= _map_size_tiles.y - d
	)


func _is_edge_cell(cell: Vector2i) -> bool:
	return _cell_edge_mask(cell) != 0


func _cell_edge_mask(cell: Vector2i) -> int:
	if _map_size_tiles.x <= 0 or _map_size_tiles.y <= 0:
		return 0
	var d := edge_depth_tiles
	var mask := 0
	if cell.x < d:
		mask |= SIDE_WEST
	if cell.x >= _map_size_tiles.x - d:
		mask |= SIDE_EAST
	if cell.y < d:
		mask |= SIDE_NORTH
	if cell.y >= _map_size_tiles.y - d:
		mask |= SIDE_SOUTH
	return mask


func _rect_touching_map_edges(rect: Rect2i) -> int:
	## Which map borders the unpadded zone sits on (ignores pad — pad must not
	## spill a side-exit gap onto a perpendicular edge / corner).
	if _map_size_tiles.x <= 0 or _map_size_tiles.y <= 0:
		return 0
	var d := edge_depth_tiles
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.position.x + maxi(rect.size.x, 1) - 1
	var y1 := rect.position.y + maxi(rect.size.y, 1) - 1
	var mask := 0
	if x0 < d:
		mask |= SIDE_WEST
	if x1 >= _map_size_tiles.x - d:
		mask |= SIDE_EAST
	if y0 < d:
		mask |= SIDE_NORTH
	if y1 >= _map_size_tiles.y - d:
		mask |= SIDE_SOUTH
	return mask


func _in_gap(cell: Vector2i) -> bool:
	var cell_edges := _cell_edge_mask(cell)
	if cell_edges == 0:
		return false
	var pad := gap_pad_tiles
	for rect in _gap_rects:
		var zone_edges := _rect_touching_map_edges(rect)
		if zone_edges == 0:
			continue
		## Only clear cells that share a border with the exit/entry itself.
		if (cell_edges & zone_edges) == 0:
			continue
		var expanded := Rect2i(
			rect.position - Vector2i(pad, pad),
			rect.size + Vector2i(pad * 2, pad * 2)
		)
		if expanded.has_point(cell):
			return true
	return false


func _sides_for_cell(cell: Vector2i) -> Array[int]:
	var mask := _cell_edge_mask(cell)
	var sides: Array[int] = []
	if (mask & SIDE_WEST) != 0:
		sides.append(SIDE_WEST)
	if (mask & SIDE_EAST) != 0:
		sides.append(SIDE_EAST)
	if (mask & SIDE_NORTH) != 0:
		sides.append(SIDE_NORTH)
	if (mask & SIDE_SOUTH) != 0:
		sides.append(SIDE_SOUTH)
	return sides


func _queue_cell(cell: Vector2i, chunk: Vector2i) -> void:
	if _forest == null:
		return
	if cell.x < 0 or cell.y < 0:
		return
	if cell.x >= _map_size_tiles.x or cell.y >= _map_size_tiles.y:
		return
	var sides := _sides_for_cell(cell)
	if sides.is_empty():
		return
	if _in_gap(cell):
		return
	var is_corner := sides.size() >= 2
	## Corners always spawn (both edges) so density never leaves a hole there.
	if not is_corner and _hash01(cell, 3) >= density:
		return
	var layer_count := layers_per_cell_min + int(
		floor(_hash01(cell, 13) * float(layers_per_cell_max - layers_per_cell_min + 1))
	)
	layer_count = clampi(layer_count, layers_per_cell_min, layers_per_cell_max)
	if is_corner:
		layer_count = maxi(layer_count, 1)
	for side in sides:
		for layer_i in range(layer_count):
			_spawn_queue.append({
				"cell": cell,
				"chunk": chunk,
				"layer_i": layer_i,
				"side": side,
				"type_i": int(
					floor(
						_hash01(cell, 19 + layer_i * 7 + side * 11)
						* float(BUSH_TEXTURES.size())
					)
				),
			})
			_pending_spawns[chunk] = int(_pending_spawns.get(chunk, 0)) + 1


func _get_part(tex: Texture2D) -> Dictionary:
	var key := tex.resource_path if tex != null else ""
	if _part_cache.has(key):
		return _part_cache[key] as Dictionary
	var region := SpriteRegionUtil.opaque_region(tex)
	if region.size == Vector2i.ZERO and tex != null:
		region = Rect2i(0, 0, tex.get_width(), tex.get_height())
	var atlas := SpriteRegionUtil.make_atlas(tex, region) if tex != null else null
	var bottom := SpriteRegionUtil.opaque_bottom_row(tex, region) if tex != null else 0
	var part := {
		"tex": tex,
		"region": region,
		"atlas": atlas,
		"bottom_row": bottom,
	}
	_part_cache[key] = part
	return part


func _spawn_bush(job: Dictionary) -> Dictionary:
	var cell: Vector2i = job["cell"] as Vector2i
	var chunk: Vector2i = job["chunk"] as Vector2i
	var layer_i: int = int(job["layer_i"])
	var side: int = int(job.get("side", SIDE_WEST))
	var type_i: int = clampi(int(job["type_i"]), 0, BUSH_TEXTURES.size() - 1)
	var part := _get_part(BUSH_TEXTURES[type_i])
	if part["atlas"] == null:
		return {}
	var region: Rect2i = part["region"] as Rect2i
	var scale_factor := lerpf(scale_min, scale_max, _hash01(cell, 41 + layer_i * 3 + side))
	var flip := _hash01(cell, 57 + layer_i * 5 + side) < 0.5
	var half_w := float(region.size.x) * 0.5 * scale_factor
	var bush_h := float(region.size.y) * scale_factor
	var map_w := float(_map_size_tiles.x) * TILE_PX
	var map_h := float(_map_size_tiles.y) * TILE_PX
	var along_jitter := TILE_PX * position_jitter
	var layer_nudge := float(layer_i - 1) * 4.0
	var cell_center := Vector2(
		(float(cell.x) + 0.5) * TILE_PX,
		(float(cell.y) + 0.5) * TILE_PX,
	)
	var corner_mask := _cell_edge_mask(cell)
	var jitter := (_hash01(cell, 7 + layer_i + side) - 0.5) * along_jitter + layer_nudge
	## One job per side so corner cells cover both edges instead of collapsing
	## to a single placement that leaves a hole on the other edge.
	var ground := cell_center
	match side:
		SIDE_WEST:
			ground.x = -half_w + inward_cover_px
			if (corner_mask & SIDE_SOUTH) != 0:
				## Drop into the SW exterior so west foliage meets the south row.
				ground.y = map_h - inward_cover_px + bush_h * 0.45
			elif (corner_mask & SIDE_NORTH) != 0:
				ground.y = inward_cover_px + bush_h * 0.2
			else:
				ground.y = clampf(cell_center.y + jitter, 0.0, map_h)
		SIDE_EAST:
			ground.x = map_w + half_w - inward_cover_px
			if (corner_mask & SIDE_SOUTH) != 0:
				ground.y = map_h - inward_cover_px + bush_h * 0.45
			elif (corner_mask & SIDE_NORTH) != 0:
				ground.y = inward_cover_px + bush_h * 0.2
			else:
				ground.y = clampf(cell_center.y + jitter, 0.0, map_h)
		SIDE_NORTH:
			## Foliage grows upward (negative Y) from feet — park feet just inside
			## so most of the bush sits outside the north border.
			ground.y = inward_cover_px
			if (corner_mask & SIDE_WEST) != 0:
				ground.x = -half_w * 0.55 + inward_cover_px
			elif (corner_mask & SIDE_EAST) != 0:
				ground.x = map_w + half_w * 0.55 - inward_cover_px
			else:
				ground.x = clampf(cell_center.x + jitter, 0.0, map_w)
		SIDE_SOUTH:
			## Park feet south of the map so foliage reaches up to just cover the border.
			ground.y = map_h - inward_cover_px + bush_h
			if (corner_mask & SIDE_WEST) != 0:
				## Pull into the SW exterior — don't leave a hole outside the corner.
				ground.x = -half_w * 0.55 + inward_cover_px
			elif (corner_mask & SIDE_EAST) != 0:
				ground.x = map_w + half_w * 0.55 - inward_cover_px
			else:
				ground.x = clampf(cell_center.x + jitter, 0.0, map_w)
		_:
			return {}
	var root := Node2D.new()
	root.name = "EdgeBush_%d_%d_%d_%d_%d" % [type_i + 1, cell.x, cell.y, layer_i, side]
	root.position = ground
	root.z_index = 5
	root.y_sort_enabled = false
	var sprite := Sprite2D.new()
	sprite.name = "Bush"
	sprite.texture = part["atlas"] as AtlasTexture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = false
	sprite.flip_h = flip
	sprite.scale = Vector2(scale_factor, scale_factor)
	## Plant feet at opaque bottom-center.
	var feet_x := float(region.size.x) * 0.5
	var feet_y := float(part["bottom_row"]) - float(region.position.y) + 1.0
	if flip:
		feet_x = float(region.size.x) - feet_x
	sprite.position = Vector2(-feet_x * scale_factor, -feet_y * scale_factor)
	root.add_child(sprite)
	_forest.add_child(root)
	return {
		"root": root,
		"chunk": chunk,
		"cell": cell,
	}


func _free_entry(entry: Dictionary) -> void:
	var root := entry.get("root", null) as Node2D
	if root != null and is_instance_valid(root):
		root.queue_free()


func _hash01(cell: Vector2i, salt: int) -> float:
	var h := int(hash(Vector3i(cell.x, cell.y, _seed ^ salt)))
	return float(h & 0x7fffffff) / float(0x7fffffff)
