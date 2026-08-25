class_name ForestEdgeBushScatter
extends Node
## Edge canopy ring around Forest Home / Forest Two.
## Uses trees_v2 tops (scaled, upright) so foliage hangs over the border — no
## collision, high z so you walk under any overhang.

const TILE_PX := TileMath.TILE_PX_F
const SHADOW_TEX: Texture2D = preload("res://assets/home/craftpix/sprites/trees_v2/shadow.png")
const TOP_TEXTURES: Array[Texture2D] = [
	preload("res://assets/home/craftpix/sprites/trees_v2/top_1.png"),
	preload("res://assets/home/craftpix/sprites/trees_v2/top_2.png"),
	preload("res://assets/home/craftpix/sprites/trees_v2/top_3.png"),
	preload("res://assets/home/craftpix/sprites/trees_v2/top_4.png"),
	preload("res://assets/home/craftpix/sprites/trees_v2/top_5.png"),
	preload("res://assets/home/craftpix/sprites/trees_v2/top_6.png"),
]
const CANOPY_SHADE_SHADER: Shader = preload("res://shaders/edge_canopy_shade.gdshader")

const SIDE_WEST := 1
const SIDE_EAST := 2
const SIDE_NORTH := 4
const SIDE_SOUTH := 8
## Above walkable forest trees (roots at z=5, tops relative +1) and player/stumps.
const CANOPY_Z_INNER := 10
## Outer-ring ground shadows sit above the inner canopy so they stay visible.
const CANOPY_Z_SHADOW := 11
## Outer ring draws above its shadows.
const CANOPY_Z_OUTER := 12
## Outer ring sits this much farther from the map than the inner ring.
const OUTER_RING_OUTWARD_MULT := 1.5

## Only the outermost tile ring — tops sit on the border and hang inward.
@export_range(1, 8, 1) var edge_depth_tiles: int = 1
## Tile stride along each edge. ~8 ≈ light overlap at 60–80% of 256px tops.
@export_range(1, 24, 1) var cell_step: int = 3
@export_range(0.0, 1.0, 0.01) var density: float = 1.0
@export_range(1, 4, 1) var layers_per_cell_min: int = 1
@export_range(1, 5, 1) var layers_per_cell_max: int = 1
## Tree-top scale (60–80% of native).
@export_range(0.15, 1.0, 0.01) var scale_min: float = 0.7
@export_range(0.15, 1.0, 0.01) var scale_max: float = 0.9
@export_range(0.0, 3.0, 0.05) var position_jitter: float = 0.2
## How far the canopy center sits into walkable space (px).
@export_range(0.0, 48.0, 1.0) var inward_cover_px: float = 0.0
@export_range(0, 8, 1) var gap_pad_tiles: int = 0
## Load in rate
@export_range(1, 48, 1) var bushes_per_frame: int = 10
## Dark shady multiply on edge tops (shader).
@export var canopy_shade_color: Color = Color(0.38, 0.44, 0.36, 1.0)
@export_range(0.0, 1.0, 0.01) var canopy_shade_amount: float = 0.55
## Outer-ring ground shadow (same art as forest trees).
@export_range(0.1, 1.0, 0.05) var shadow_alpha: float = 0.85
## How far to pull the shadow from the outer canopy toward the map edge (1 = on border).
@export_range(0.0, 1.0, 0.01) var shadow_inward_frac: float = 0.72
@export_range(0.5, 1.5, 0.05) var shadow_scale_mult: float = 0.95

var _forest: Node2D
var _seed: int = 91
var _map_size_tiles: Vector2i = Vector2i.ZERO
var _gap_rects: Array[Rect2i] = []
var _bushes_by_chunk: Dictionary = {}
var _spawn_queue: Array[Dictionary] = []
var _pending_spawns: Dictionary = {}
var _part_cache: Dictionary = {}
var _queue_was_active := false
var _shade_material: ShaderMaterial


func configure(forest: Node2D, scatter_seed: float = 91.0) -> void:
	_forest = forest
	_seed = int(scatter_seed) ^ 0xEDB05A
	_refresh_map_size()
	_part_cache.clear()
	_ensure_shade_material()
	set_process(true)


func _ensure_shade_material() -> void:
	if _shade_material == null:
		_shade_material = ShaderMaterial.new()
		_shade_material.shader = CANOPY_SHADE_SHADER
	_shade_material.set_shader_parameter("shade_color", canopy_shade_color)
	_shade_material.set_shader_parameter("shade_amount", canopy_shade_amount)


func set_gap_rects(_rects: Array) -> void:
	## Call-site compat — canopy stays continuous through exits/entries.
	_gap_rects.clear()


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
		var entry := _spawn_canopy(job)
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
	_queue_edge_ring(map_chunk, Vector2i(-1, -1), 0)


func scatter_chunk(chunk: Vector2i, chunk_size: int) -> void:
	if _bushes_by_chunk.has(chunk):
		return
	_refresh_map_size()
	if not _chunk_touches_edge(chunk, chunk_size):
		_bushes_by_chunk[chunk] = []
		return
	_bushes_by_chunk[chunk] = []
	_queue_edge_ring(chunk, chunk, chunk_size)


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


func _stride_indices(length: int) -> Array[int]:
	## Even spacing along an edge; always include both endpoints so corners seal.
	var step := maxi(1, cell_step)
	var out: Array[int] = []
	if length <= 0:
		return out
	var i := 0
	while i < length:
		out.append(i)
		i += step
	if out[out.size() - 1] != length - 1:
		out.append(length - 1)
	return out


func _cell_in_chunk(cell: Vector2i, chunk: Vector2i, chunk_size: int) -> bool:
	if chunk_size <= 0:
		return true
	var origin := chunk * chunk_size
	return (
		cell.x >= origin.x
		and cell.y >= origin.y
		and cell.x < origin.x + chunk_size
		and cell.y < origin.y + chunk_size
	)


func _queue_edge_ring(store_chunk: Vector2i, filter_chunk: Vector2i, chunk_size: int) -> void:
	## Place along each border with cell_step spacing (light overlap, no clumps).
	var w := _map_size_tiles.x
	var h := _map_size_tiles.y
	if w <= 0 or h <= 0:
		return
	for x in _stride_indices(w):
		_queue_placement(Vector2i(x, 0), store_chunk, filter_chunk, chunk_size, SIDE_NORTH)
		_queue_placement(Vector2i(x, h - 1), store_chunk, filter_chunk, chunk_size, SIDE_SOUTH)
	## West/east skip corners — north/south already own those cells.
	for y in _stride_indices(h):
		if y == 0 or y == h - 1:
			continue
		_queue_placement(Vector2i(0, y), store_chunk, filter_chunk, chunk_size, SIDE_WEST)
		_queue_placement(Vector2i(w - 1, y), store_chunk, filter_chunk, chunk_size, SIDE_EAST)


func _queue_placement(
	cell: Vector2i,
	store_chunk: Vector2i,
	filter_chunk: Vector2i,
	chunk_size: int,
	side: int
) -> void:
	if _forest == null:
		return
	if cell.x < 0 or cell.y < 0:
		return
	if cell.x >= _map_size_tiles.x or cell.y >= _map_size_tiles.y:
		return
	if chunk_size > 0 and not _cell_in_chunk(cell, filter_chunk, chunk_size):
		return
	if density < 1.0 and _hash01(cell, 3) >= density:
		return
	var layer_count := layers_per_cell_min + int(
		floor(_hash01(cell, 13) * float(layers_per_cell_max - layers_per_cell_min + 1))
	)
	layer_count = clampi(layer_count, 1, layers_per_cell_max)
	## Inner ring (0) + outer ring (1) 50% farther out / higher z.
	for ring in range(2):
		for layer_i in range(layer_count):
			_spawn_queue.append({
				"cell": cell,
				"chunk": store_chunk,
				"layer_i": layer_i,
				"ring": ring,
				"side": side,
				"type_i": int(
					floor(
						_hash01(cell, 19 + layer_i * 7 + side * 11 + ring * 31)
						* float(TOP_TEXTURES.size())
					)
				),
			})
			_pending_spawns[store_chunk] = int(_pending_spawns.get(store_chunk, 0)) + 1


func _get_part(tex: Texture2D, rim_pad: int = 0) -> Dictionary:
	var key := "%s:%d" % [tex.resource_path if tex != null else "", rim_pad]
	if _part_cache.has(key):
		return _part_cache[key] as Dictionary
	var region := SpriteRegionUtil.opaque_region(tex)
	if region.size == Vector2i.ZERO and tex != null:
		region = Rect2i(0, 0, tex.get_width(), tex.get_height())
	region = SpriteRegionUtil.padded_region(tex, region, rim_pad)
	var atlas := SpriteRegionUtil.make_atlas(tex, region) if tex != null else null
	var part := {
		"tex": tex,
		"region": region,
		"atlas": atlas,
	}
	_part_cache[key] = part
	return part


func _spawn_canopy(job: Dictionary) -> Dictionary:
	var cell: Vector2i = job["cell"] as Vector2i
	var chunk: Vector2i = job["chunk"] as Vector2i
	var layer_i: int = int(job["layer_i"])
	var ring: int = clampi(int(job.get("ring", 0)), 0, 1)
	var side: int = int(job.get("side", SIDE_WEST))
	var type_i: int = clampi(int(job["type_i"]), 0, TOP_TEXTURES.size() - 1)
	var part := _get_part(TOP_TEXTURES[type_i], 1)
	if part["atlas"] == null:
		return {}
	var region: Rect2i = part["region"] as Rect2i
	var scale_factor := lerpf(
		scale_min, scale_max, _hash01(cell, 41 + layer_i * 3 + side + ring * 17)
	)
	## Keep the art's left edge intact — rotate that rim to face inward.
	var facing := _inward_rotation(side)
	var radius := (
		maxf(float(region.size.x), float(region.size.y)) * 0.5 * scale_factor
	)
	var map_w := float(_map_size_tiles.x) * TILE_PX
	var map_h := float(_map_size_tiles.y) * TILE_PX
	var along_jitter := TILE_PX * position_jitter
	## Slight outward/inward nudge per overlay layer so they stack, not clone.
	var layer_out := float(layer_i) * (radius * 0.18)
	var layer_along := float(layer_i - 1) * 5.0
	## Outer ring is staggered along the edge so it doesn't clone the inner ring.
	var ring_along := float(ring) * (TILE_PX * float(cell_step) * 0.5)
	var cell_center := Vector2(
		(float(cell.x) + 0.5) * TILE_PX,
		(float(cell.y) + 0.5) * TILE_PX,
	)
	var corner_mask := _cell_edge_mask(cell)
	var jitter := (
		(_hash01(cell, 7 + layer_i + side + ring * 3) - 0.5) * along_jitter
		+ layer_along
		+ ring_along
	)
	## Center sits just outside the border; foliage hangs inward over walkable ground.
	var hang := radius * 0.42 + inward_cover_px
	var ground := cell_center
	match side:
		SIDE_WEST:
			ground.x = -radius + hang - layer_out
			if (corner_mask & SIDE_SOUTH) != 0:
				ground.y = map_h + radius * 0.15 - hang
			elif (corner_mask & SIDE_NORTH) != 0:
				ground.y = -radius * 0.15 + hang
			else:
				ground.y = clampf(cell_center.y + jitter, 0.0, map_h)
		SIDE_EAST:
			ground.x = map_w + radius - hang + layer_out
			if (corner_mask & SIDE_SOUTH) != 0:
				ground.y = map_h + radius * 0.15 - hang
			elif (corner_mask & SIDE_NORTH) != 0:
				ground.y = -radius * 0.15 + hang
			else:
				ground.y = clampf(cell_center.y + jitter, 0.0, map_h)
		SIDE_NORTH:
			ground.y = -radius + hang - layer_out
			if (corner_mask & SIDE_WEST) != 0:
				ground.x = -radius * 0.2 + hang
			elif (corner_mask & SIDE_EAST) != 0:
				ground.x = map_w + radius * 0.2 - hang
			else:
				ground.x = clampf(cell_center.x + jitter, 0.0, map_w)
		SIDE_SOUTH:
			ground.y = map_h + radius - hang + layer_out
			if (corner_mask & SIDE_WEST) != 0:
				ground.x = -radius * 0.2 + hang
			elif (corner_mask & SIDE_EAST) != 0:
				ground.x = map_w + radius * 0.2 - hang
			else:
				ground.x = clampf(cell_center.x + jitter, 0.0, map_w)
		_:
			return {}

	## Push outer ring 50% farther outside the map than the inner ring.
	if ring == 1:
		match side:
			SIDE_WEST:
				ground.x *= OUTER_RING_OUTWARD_MULT
			SIDE_EAST:
				ground.x = map_w + (ground.x - map_w) * OUTER_RING_OUTWARD_MULT
			SIDE_NORTH:
				ground.y *= OUTER_RING_OUTWARD_MULT
			SIDE_SOUTH:
				ground.y = map_h + (ground.y - map_h) * OUTER_RING_OUTWARD_MULT

	var canopy_z := CANOPY_Z_OUTER if ring == 1 else CANOPY_Z_INNER
	var root := Node2D.new()
	root.name = "EdgeCanopy_%d_%d_%d_r%d_%d" % [type_i + 1, cell.x, cell.y, ring, side]
	root.position = ground
	root.z_index = canopy_z
	root.z_as_relative = false
	root.y_sort_enabled = false
	## Decorative only — never a walk blocker.
	root.set_meta("no_collision", true)
	root.add_to_group("forest_edge_canopy")

	_ensure_shade_material()
	var sprite := Sprite2D.new()
	sprite.name = "Top"
	sprite.texture = part["atlas"] as AtlasTexture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = true
	sprite.flip_h = false
	sprite.scale = Vector2(scale_factor, scale_factor)
	sprite.rotation = facing
	sprite.z_index = 0
	sprite.material = _shade_material
	root.add_child(sprite)
	_forest.add_child(root)

	var shadow_root: Node2D = null
	## Outer ring only — tree shadow peeks inward under the canopy.
	if ring == 1:
		shadow_root = _spawn_outer_shadow(
			ground, side, scale_factor, facing, map_w, map_h, cell, type_i
		)

	return {
		"root": root,
		"shadow": shadow_root,
		"chunk": chunk,
		"cell": cell,
	}


func _inward_rotation(side: int) -> float:
	## Art's left rim faces -X at rotation 0; turn that rim toward map center.
	match side:
		SIDE_WEST:
			return PI
		SIDE_EAST:
			return 0.0
		SIDE_NORTH:
			return -PI * 0.5
		SIDE_SOUTH:
			return PI * 0.5
		_:
			return 0.0


func _spawn_outer_shadow(
	canopy_ground: Vector2,
	side: int,
	scale_factor: float,
	facing: float,
	map_w: float,
	map_h: float,
	cell: Vector2i,
	type_i: int,
) -> Node2D:
	var shadow_part := _get_part(SHADOW_TEX)
	if shadow_part["atlas"] == null:
		return null
	var shadow_scale := scale_factor * shadow_scale_mult
	## Pull from outer canopy toward the map border so the blob sits under the overhang.
	var border := canopy_ground
	match side:
		SIDE_WEST:
			border.x = 0.0
		SIDE_EAST:
			border.x = map_w
		SIDE_NORTH:
			border.y = 0.0
		SIDE_SOUTH:
			border.y = map_h
	var shadow_pos := canopy_ground.lerp(border, clampf(shadow_inward_frac, 0.0, 1.0))
	var shadow_root := Node2D.new()
	shadow_root.name = "EdgeCanopyShadow_%d_%d_%d" % [type_i + 1, cell.x, cell.y]
	shadow_root.position = shadow_pos
	shadow_root.z_index = CANOPY_Z_SHADOW
	shadow_root.z_as_relative = false
	shadow_root.y_sort_enabled = false
	shadow_root.set_meta("no_collision", true)
	var shadow := Sprite2D.new()
	shadow.name = "Shadow"
	shadow.texture = shadow_part["atlas"] as AtlasTexture
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shadow.centered = true
	shadow.flip_h = false
	shadow.scale = Vector2(shadow_scale, shadow_scale)
	shadow.rotation = facing
	shadow.modulate = Color(1.0, 1.0, 1.0, shadow_alpha)
	shadow.z_index = 0
	shadow_root.add_child(shadow)
	_forest.add_child(shadow_root)
	return shadow_root


func _free_entry(entry: Dictionary) -> void:
	var root := entry.get("root", null) as Node2D
	if root != null and is_instance_valid(root):
		root.queue_free()
	var shadow := entry.get("shadow", null) as Node2D
	if shadow != null and is_instance_valid(shadow):
		shadow.queue_free()


func _hash01(cell: Vector2i, salt: int) -> float:
	var h := int(hash(Vector3i(cell.x, cell.y, _seed ^ salt)))
	return float(h & 0x7fffffff) / float(0x7fffffff)
