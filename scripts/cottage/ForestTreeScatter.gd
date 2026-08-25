class_name ForestTreeScatter
extends Node
## Seeded layered tree scatter for Forest Home / Forest Two.
## Parts: shared shadow + trunk, one of six canopy color tops.
## Size 100–200%, ~50% horizontal flips. Spawns drain across frames.

const TILE_PX := TileMath.TILE_PX_F
const LAYER_NAME := &"Foliage 2"
const TRUNK_GROUP := &"forest_trunk"
const PIXEL_OUTLINE_FILL := preload("res://shaders/pixel_outline_fill_material.tres")

const SHADOW_TEX: Texture2D = preload("res://assets/home/craftpix/sprites/trees_v2/shadow.png")
const TRUNK_TEX: Texture2D = preload("res://assets/home/craftpix/sprites/trees_v2/trunk.png")
const TOP_TEXTURES: Array[Texture2D] = [
	preload("res://assets/home/craftpix/sprites/trees_v2/top_1.png"),
	preload("res://assets/home/craftpix/sprites/trees_v2/top_2.png"),
	preload("res://assets/home/craftpix/sprites/trees_v2/top_3.png"),
	preload("res://assets/home/craftpix/sprites/trees_v2/top_4.png"),
	preload("res://assets/home/craftpix/sprites/trees_v2/top_5.png"),
	preload("res://assets/home/craftpix/sprites/trees_v2/top_6.png"),
]
## Equal chance per canopy color for now (old forest_tree_* atlases unused).
const TREE_WEIGHTS: Array[int] = [1, 1, 1, 1, 1, 1]

## Trunk texture-pixel anchors (full 256 canvas). Measured from opaque art.
## Canopy sits on the upper branch cluster; shadow pins under the stump.
const TRUNK_CANOPY_ANCHOR_PX := Vector2(113.0, 110.0)
const TRUNK_SHADOW_ANCHOR_PX := Vector2(115.0, 197.0)
## Point on the canopy texture that rests on TRUNK_CANOPY_ANCHOR_PX (visual center).
const TOP_ATTACH_PX := Vector2(219.5, 202.0)
## Point on the shadow texture that sits on TRUNK_SHADOW_ANCHOR_PX (blob centroid).
const SHADOW_ATTACH_PX := Vector2(121.0, 184.0)

const BLOCK_LAYER_NAMES: Array[StringName] = [
	&"Paths", &"Buildings", &"Props", &"Foliage 2",
]

@export_range(0.0, 1.0, 0.005) var density: float = 0.5
@export_range(2, 12, 1) var cell_step: int = 2
@export_range(2, 12, 1) var min_spacing_tiles: int = 4
## Base on-screen scale (1.0 = native 256px).
@export_range(0.15, 1.0, 0.05) var tree_scale: float = 0.5
## Random size multiplier on top of tree_scale.
@export_range(0.5, 2.0, 0.05) var scale_min_mult: float = 1.0
@export_range(0.5, 2.0, 0.05) var scale_max_mult: float = 2.0
@export var trunk_collision_size: Vector2 = Vector2(10.0, 4.0)
@export_range(0.0, 1.0, 0.05) var position_jitter: float = 0.65
@export_range(0, 16, 1) var edge_margin_tiles: int = 2
@export_range(1, 64, 1) var trees_per_frame: int = 12
## Extra alpha multiply on the shadow layer (1 = keep the PNG’s own alpha).
@export_range(0.1, 1.0, 0.05) var shadow_alpha: float = 1.0

var _forest: Node2D
var _tileset_layer: TileMapLayer
var _tile_set: TileSet
var _seed: int = 17
var _block_layers: Array[TileMapLayer] = []
var _occupied: Dictionary = {}
var _trees_by_chunk: Dictionary = {}
var _weight_total: int = 0
var _map_size_tiles: Vector2i = Vector2i.ZERO
var _spawn_queue: Array[Dictionary] = []
var _pending_spawns: Dictionary = {}
## Shared cropped atlases for shadow/trunk (built once).
var _part_cache: Dictionary = {}
var _queue_was_active := false


func configure(forest: Node2D, scatter_seed: float = 17.0) -> void:
	_forest = forest
	_seed = int(scatter_seed) ^ 0x7EE501
	_weight_total = 0
	for w in TREE_WEIGHTS:
		_weight_total += w
	_refresh_map_size()
	_bind_tileset_layer()
	_cache_block_layers()
	_part_cache.clear()
	var legacy := _forest.get_node_or_null("TreeCollision") if _forest != null else null
	if legacy != null:
		legacy.queue_free()
	set_process(true)


func get_layer() -> TileMapLayer:
	return _tileset_layer


func _process(_delta: float) -> void:
	if _spawn_queue.is_empty():
		if _queue_was_active:
			_queue_was_active = false
			_notify_nav_obstacles_changed()
		return
	_queue_was_active = true
	var budget := trees_per_frame
	while budget > 0 and not _spawn_queue.is_empty():
		var job: Dictionary = _spawn_queue.pop_front()
		var chunk: Vector2i = job["chunk"] as Vector2i
		var cell: Vector2i = job["cell"] as Vector2i
		_pending_spawns[chunk] = maxi(0, int(_pending_spawns.get(chunk, 0)) - 1)
		if not _trees_by_chunk.has(chunk):
			_occupied.erase(cell)
			continue
		var entry := _spawn_tree(cell, int(job["type_i"]), chunk)
		if not entry.is_empty():
			(_trees_by_chunk[chunk] as Array).append(entry)
		budget -= 1
	if _spawn_queue.is_empty():
		_queue_was_active = false
		_notify_nav_obstacles_changed()


func await_chunk_spawns(chunk: Vector2i) -> void:
	var guard := 900
	while guard > 0:
		if _trees_by_chunk.has(chunk) and int(_pending_spawns.get(chunk, 0)) <= 0:
			return
		await get_tree().process_frame
		guard -= 1


func await_spawn_queue_idle() -> void:
	var guard := 1800
	while guard > 0 and not _spawn_queue.is_empty():
		await get_tree().process_frame
		guard -= 1


func scatter_map(map_size_tiles: Vector2i) -> void:
	clear_all()
	_map_size_tiles = Vector2i(maxi(0, map_size_tiles.x), maxi(0, map_size_tiles.y))
	var map_chunk := Vector2i(-1, -1)
	_trees_by_chunk[map_chunk] = []
	for y in range(0, map_size_tiles.y, cell_step):
		for x in range(0, map_size_tiles.x, cell_step):
			_queue_spawn_at(Vector2i(x, y), map_chunk)


func scatter_chunk(chunk: Vector2i, chunk_size: int) -> void:
	if _trees_by_chunk.has(chunk):
		return
	_refresh_map_size()
	_trees_by_chunk[chunk] = []
	var origin := chunk * chunk_size
	for ly in range(0, chunk_size, cell_step):
		for lx in range(0, chunk_size, cell_step):
			_queue_spawn_at(Vector2i(origin.x + lx, origin.y + ly), chunk)


func clear_chunk(chunk: Vector2i) -> void:
	if not _trees_by_chunk.has(chunk):
		return
	var kept: Array[Dictionary] = []
	for job in _spawn_queue:
		if (job["chunk"] as Vector2i) != chunk:
			kept.append(job)
	_spawn_queue = kept
	_pending_spawns.erase(chunk)
	var spawned: Array = _trees_by_chunk[chunk]
	for entry_v in spawned:
		_free_tree_entry(entry_v as Dictionary)
	_trees_by_chunk.erase(chunk)
	_notify_nav_obstacles_changed()


func clear_all() -> void:
	_spawn_queue.clear()
	_pending_spawns.clear()
	for chunk_v in _trees_by_chunk.keys():
		var spawned: Array = _trees_by_chunk[chunk_v]
		for entry_v in spawned:
			_free_tree_entry(entry_v as Dictionary)
	_trees_by_chunk.clear()
	_occupied.clear()


func _bind_tileset_layer() -> void:
	_tileset_layer = null
	_tile_set = null
	if _forest == null:
		return
	_tileset_layer = _forest.get_node_or_null(String(LAYER_NAME)) as TileMapLayer
	if _tileset_layer != null and _tileset_layer.tile_set != null:
		_tile_set = _tileset_layer.tile_set
	else:
		for child in _forest.get_children():
			if child is TileMapLayer and (child as TileMapLayer).tile_set != null:
				_tile_set = (child as TileMapLayer).tile_set
				break
	if _tile_set != null:
		Artwork16TileSetBuilder.ensure_physics_layer(_tile_set)


func _cache_block_layers() -> void:
	_block_layers.clear()
	if _forest == null:
		return
	for layer_name in BLOCK_LAYER_NAMES:
		var layer := _forest.get_node_or_null(String(layer_name)) as TileMapLayer
		if layer != null:
			_block_layers.append(layer)


func _refresh_map_size() -> void:
	if _forest != null and _forest.has_method("get_map_size_tiles"):
		var size: Vector2i = _forest.call("get_map_size_tiles")
		_map_size_tiles = Vector2i(maxi(0, size.x), maxi(0, size.y))
	elif _forest != null and "map_size_tiles" in _forest:
		var size2: Vector2i = _forest.get("map_size_tiles") as Vector2i
		_map_size_tiles = Vector2i(maxi(0, size2.x), maxi(0, size2.y))


func _is_near_map_edge(cell: Vector2i) -> bool:
	if edge_margin_tiles <= 0 or _map_size_tiles.x <= 0 or _map_size_tiles.y <= 0:
		return false
	var m := edge_margin_tiles
	return (
		cell.x < m
		or cell.y < m
		or cell.x >= _map_size_tiles.x - m
		or cell.y >= _map_size_tiles.y - m
	)


func _queue_spawn_at(cell: Vector2i, chunk: Vector2i) -> void:
	if _forest == null:
		return
	if _is_near_map_edge(cell):
		return
	if _forest.has_method("blocks_tree_at_cell") and bool(_forest.call("blocks_tree_at_cell", cell)):
		return
	if _is_blocked(cell):
		return
	if not _passes_declump(cell):
		return
	_occupied[cell] = true
	_spawn_queue.append({
		"cell": cell,
		"type_i": _pick_tree_type(cell),
		"chunk": chunk,
	})
	_pending_spawns[chunk] = int(_pending_spawns.get(chunk, 0)) + 1


func _passes_declump(cell: Vector2i) -> bool:
	var n := _hash01(cell, 3)
	if n >= density:
		return false
	var span := maxi(min_spacing_tiles, cell_step)
	for oy in range(-span, span + 1, cell_step):
		for ox in range(-span, span + 1, cell_step):
			if ox == 0 and oy == 0:
				continue
			if ox * ox + oy * oy > span * span:
				continue
			var other := cell + Vector2i(ox, oy)
			var n2 := _hash01(other, 3)
			if n2 >= density:
				continue
			if n2 < n:
				return false
			if is_equal_approx(n2, n) and (
				other.x < cell.x or (other.x == cell.x and other.y < cell.y)
			):
				return false
	return true


func _pick_tree_type(cell: Vector2i) -> int:
	var roll := int(floor(_hash01(cell, 19) * float(_weight_total)))
	roll = clampi(roll, 0, _weight_total - 1)
	var acc := 0
	for i in range(TREE_WEIGHTS.size()):
		acc += TREE_WEIGHTS[i]
		if roll < acc:
			return i
	return TREE_WEIGHTS.size() - 1


func _get_part(tex: Texture2D, rim_pad: int = 0) -> Dictionary:
	var key := "%s:%d" % [tex.resource_path if tex != null else "", rim_pad]
	if _part_cache.has(key):
		return _part_cache[key] as Dictionary
	var region := SpriteRegionUtil.opaque_region(tex)
	if region.size == Vector2i.ZERO and tex != null:
		region = Rect2i(0, 0, tex.get_width(), tex.get_height())
	region = SpriteRegionUtil.padded_region(tex, region, rim_pad)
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


func _spawn_tree(cell: Vector2i, type_i: int, chunk: Vector2i) -> Dictionary:
	if type_i < 0 or type_i >= TOP_TEXTURES.size():
		_occupied.erase(cell)
		return {}
	var trunk_part := _get_part(TRUNK_TEX)
	var top_part := _get_part(TOP_TEXTURES[type_i], 1)
	var shadow_part := _get_part(SHADOW_TEX)
	if trunk_part["atlas"] == null or top_part["atlas"] == null:
		_occupied.erase(cell)
		return {}

	var size_mult := lerpf(scale_min_mult, scale_max_mult, _hash01(cell, 41))
	var scale_factor := tree_scale * size_mult
	var flip := _hash01(cell, 57) < 0.5
	var flip_sign := -1.0 if flip else 1.0

	var jitter_span := TILE_PX * float(cell_step) * position_jitter
	var ground := Vector2(
		(float(cell.x) + 0.5) * TILE_PX + (_hash01(cell, 7) - 0.5) * jitter_span,
		(float(cell.y) + 0.85) * TILE_PX + (_hash01(cell, 11) - 0.5) * jitter_span,
	)

	var root := Node2D.new()
	root.name = "Tree_v2_%d_%d_%d" % [type_i + 1, cell.x, cell.y]
	root.position = ground
	root.y_sort_enabled = false
	root.z_index = 5
	root.add_to_group(String(TRUNK_GROUP))

	## Local space: stump feet at (0,0). Anchors convert trunk tex → local px.
	var trunk_feet_tex := TRUNK_SHADOW_ANCHOR_PX
	var canopy_local := _tex_to_local(TRUNK_CANOPY_ANCHOR_PX, trunk_feet_tex, scale_factor, flip_sign)
	var shadow_local := _tex_to_local(TRUNK_SHADOW_ANCHOR_PX, trunk_feet_tex, scale_factor, flip_sign)

	if shadow_part["atlas"] != null:
		var shadow := _make_layer_sprite("Shadow", shadow_part, scale_factor, flip)
		shadow.z_index = -1
		shadow.modulate = Color(1.0, 1.0, 1.0, shadow_alpha)
		shadow.position = _sprite_pos_for_attach(
			shadow_part, SHADOW_ATTACH_PX, shadow_local, scale_factor, flip_sign
		)
		root.add_child(shadow)

	var trunk := _make_layer_sprite("Trunk", trunk_part, scale_factor, flip)
	trunk.z_index = 0
	trunk.position = _sprite_pos_for_attach(
		trunk_part, trunk_feet_tex, Vector2.ZERO, scale_factor, flip_sign
	)
	root.add_child(trunk)

	## Markers so canopy/shadow anchors are visible while debugging a tree instance.
	var canopy_marker := Marker2D.new()
	canopy_marker.name = "CanopyAnchor"
	canopy_marker.position = canopy_local
	root.add_child(canopy_marker)
	var shadow_marker := Marker2D.new()
	shadow_marker.name = "ShadowAnchor"
	shadow_marker.position = shadow_local
	root.add_child(shadow_marker)

	var top := _make_layer_sprite("Top", top_part, scale_factor, flip)
	top.z_index = 1
	top.material = PIXEL_OUTLINE_FILL
	top.position = _sprite_pos_for_attach(
		top_part, TOP_ATTACH_PX, canopy_local, scale_factor, flip_sign
	)
	root.add_child(top)

	var stump := trunk_collision_size * size_mult
	root.set_meta("trunk_half_extents", stump * 0.5)
	root.set_meta("trunk_offset", Vector2(0.0, -stump.y * 0.5))

	_forest.add_child(root)
	var placed: Array[Vector2i] = [cell]
	return {
		"root": root,
		"cells": placed,
		"chunk": chunk,
		"cell": cell,
		"type": type_i,
	}


func _make_layer_sprite(layer_name: String, part: Dictionary, scale_factor: float, flip: bool) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = layer_name
	sprite.y_sort_enabled = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = false
	sprite.texture = part["atlas"] as AtlasTexture
	sprite.scale = Vector2(scale_factor, scale_factor)
	sprite.flip_h = flip
	return sprite


func _tex_to_local(tex_px: Vector2, feet_tex: Vector2, scale_factor: float, flip_sign: float) -> Vector2:
	## Convert a full-texture pixel to root-local pixels (feet at origin).
	return Vector2((tex_px.x - feet_tex.x) * scale_factor * flip_sign, (tex_px.y - feet_tex.y) * scale_factor)


func _sprite_pos_for_attach(
	part: Dictionary,
	attach_tex_px: Vector2,
	anchor_local: Vector2,
	scale_factor: float,
	flip_sign: float,
) -> Vector2:
	## Place sprite so attach_tex_px lands on anchor_local in root space.
	var region: Rect2i = part["region"] as Rect2i
	var ax := attach_tex_px.x - float(region.position.x)
	var ay := attach_tex_px.y - float(region.position.y)
	if flip_sign < 0.0:
		## flip_h mirrors around the left edge of the atlas draw rect.
		ax = float(region.size.x) - ax
	return Vector2(
		anchor_local.x - ax * scale_factor,
		anchor_local.y - ay * scale_factor,
	)


func _free_tree_entry(entry: Dictionary) -> void:
	var root := entry.get("root", null) as Node2D
	if root != null and is_instance_valid(root):
		root.queue_free()
	for cell_v in entry.get("cells", []):
		_occupied.erase(cell_v as Vector2i)


func _notify_nav_obstacles_changed() -> void:
	if _forest != null and _forest.has_method("notify_nav_obstacles_changed"):
		_forest.call("notify_nav_obstacles_changed")


func _is_blocked(cell: Vector2i) -> bool:
	if _occupied.has(cell):
		return true
	for oy in range(-1, 2):
		for ox in range(-1, 2):
			if ox == 0 and oy == 0:
				continue
			if _occupied.has(cell + Vector2i(ox, oy)):
				return true
	for layer in _block_layers:
		if layer.get_cell_source_id(cell) >= 0:
			return true
		for oy2 in range(-1, 2):
			for ox2 in range(-1, 2):
				if ox2 == 0 and oy2 == 0:
					continue
				if layer.get_cell_source_id(cell + Vector2i(ox2, oy2)) >= 0:
					return true
	return false


func _hash01(cell: Vector2i, salt: int) -> float:
	var h := int(hash(Vector3i(cell.x, cell.y, _seed ^ salt)))
	return float(h & 0x7fffffff) / float(0x7fffffff)
