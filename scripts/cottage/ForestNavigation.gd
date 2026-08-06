class_name ForestNavigation
extends Node2D
## Chunk-scoped NavigationRegion2D for forest NPCs.
## Walkable = loaded chunks; holes = tree trunks + house bases (simple boxes).
## Bakes async from pure geometry data — no SceneTree parse hitch.

const TRUNK_GROUP := &"forest_trunk"
const HOUSE_GROUP := &"forest_house"
## Inflates obstacles during bake so feet-radius actors clear trunks.
const AGENT_RADIUS := 7.0
## Raster cell size — large keeps bake cheap on big maps (Godot tip: fewer polys).
const CELL_SIZE := 16.0
const BAKE_DEBOUNCE_SEC := 0.4
const OBSTACLE_PAD := 3.0
## Grow chunk walkable rects so adjacent regions fuse cleanly.
const CHUNK_OVERLAP_PX := 4.0

var _forest: Node2D
var _region: NavigationRegion2D
var _chunk_size_px := 160.0
var _loaded_chunks: Callable = Callable() ## () -> Array
var _dirty := false
var _bake_cooldown := 0.0
var _baking := false
var _pending_poly: NavigationPolygon


func configure(forest: Node2D, loaded_chunks_getter: Callable, chunk_size_tiles: int, tile_px: float = 16.0) -> void:
	_forest = forest
	_loaded_chunks = loaded_chunks_getter
	_chunk_size_px = float(maxi(1, chunk_size_tiles)) * tile_px
	position = Vector2.ZERO
	z_index = -20
	y_sort_enabled = false
	if _region == null:
		_region = NavigationRegion2D.new()
		_region.name = "NavigationRegion"
		add_child(_region)
	## cell_size on the map must match the baked NavigationPolygon.
	var map_rid := _region.get_navigation_map()
	if map_rid.is_valid():
		NavigationServer2D.map_set_cell_size(map_rid, CELL_SIZE)
	mark_dirty()
	set_process(true)


func mark_dirty() -> void:
	_dirty = true
	_bake_cooldown = BAKE_DEBOUNCE_SEC


func _process(delta: float) -> void:
	if _forest == null or _region == null:
		return
	if _baking:
		return
	if not _dirty:
		return
	_bake_cooldown -= delta
	if _bake_cooldown > 0.0:
		return
	_start_bake()


func _start_bake() -> void:
	_dirty = false
	var chunks: Array = []
	if _loaded_chunks.is_valid():
		chunks = _loaded_chunks.call() as Array
	var source := NavigationMeshSourceGeometryData2D.new()
	if chunks.is_empty():
		## Still publish an empty/minimal mesh so agents don't keep stale holes.
		_apply_empty_mesh()
		return
	for chunk_v in chunks:
		var chunk: Vector2i = chunk_v as Vector2i
		var origin := Vector2(float(chunk.x) * _chunk_size_px, float(chunk.y) * _chunk_size_px)
		var rect := Rect2(origin, Vector2(_chunk_size_px, _chunk_size_px)).grow(CHUNK_OVERLAP_PX)
		source.add_traversable_outline(PackedVector2Array([
			rect.position,
			rect.position + Vector2(rect.size.x, 0.0),
			rect.end,
			rect.position + Vector2(0.0, rect.size.y),
		]))
	for child in _forest.get_children():
		if child is not Node2D:
			continue
		var node := child as Node2D
		var is_blocker := (
			node.is_in_group(String(TRUNK_GROUP)) or node.is_in_group(String(HOUSE_GROUP))
		)
		if not is_blocker:
			continue
		var outline := _blocker_box_outline(node)
		if outline.size() >= 3:
			source.add_obstruction_outline(outline)

	var poly := NavigationPolygon.new()
	poly.agent_radius = AGENT_RADIUS
	poly.cell_size = CELL_SIZE
	_pending_poly = poly
	_baking = true
	NavigationServer2D.bake_from_source_geometry_data_async(
		poly,
		source,
		Callable(self, "_on_bake_finished"),
	)


func _on_bake_finished() -> void:
	_baking = false
	if not is_instance_valid(_region) or _pending_poly == null:
		return
	_region.navigation_polygon = _pending_poly
	_pending_poly = null
	## Obstacles changed while baking — schedule another pass.
	if _dirty:
		_bake_cooldown = BAKE_DEBOUNCE_SEC


func _apply_empty_mesh() -> void:
	var poly := NavigationPolygon.new()
	poly.agent_radius = AGENT_RADIUS
	poly.cell_size = CELL_SIZE
	_region.navigation_polygon = poly
	_baking = false


func _blocker_box_outline(blocker: Node2D) -> PackedVector2Array:
	## Prefer a simple AABB — round/complex outlines explode navmesh edge count.
	var min_v := Vector2(INF, INF)
	var max_v := Vector2(-INF, -INF)
	var found := false
	var poly_meta := ""
	if blocker.has_meta("house_polygons"):
		poly_meta = "house_polygons"
	elif blocker.has_meta("trunk_polygons"):
		poly_meta = "trunk_polygons"
	if not poly_meta.is_empty():
		var polys: Array = blocker.get_meta(poly_meta) as Array
		for poly_v in polys:
			var local_poly: PackedVector2Array = poly_v as PackedVector2Array
			for p in local_poly:
				var w := blocker.position + p
				min_v.x = minf(min_v.x, w.x)
				min_v.y = minf(min_v.y, w.y)
				max_v.x = maxf(max_v.x, w.x)
				max_v.y = maxf(max_v.y, w.y)
				found = true
	elif blocker.has_meta("trunk_half_extents"):
		var half: Vector2 = blocker.get_meta("trunk_half_extents", Vector2(5.0, 2.0)) as Vector2
		var offset: Vector2 = blocker.get_meta("trunk_offset", Vector2(0.0, -2.0)) as Vector2
		var center := blocker.position + offset
		min_v = center - half
		max_v = center + half
		found = true
	if not found:
		return PackedVector2Array()
	min_v -= Vector2(OBSTACLE_PAD, OBSTACLE_PAD)
	max_v += Vector2(OBSTACLE_PAD, OBSTACLE_PAD)
	## Keep a usable walk gap — never inflate past a ridiculous box.
	if max_v.x - min_v.x < 2.0 or max_v.y - min_v.y < 2.0:
		return PackedVector2Array()
	return PackedVector2Array([
		Vector2(min_v.x, min_v.y),
		Vector2(max_v.x, min_v.y),
		Vector2(max_v.x, max_v.y),
		Vector2(min_v.x, max_v.y),
	])

