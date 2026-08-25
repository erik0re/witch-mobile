class_name ForestFlowerScatter
extends Node
## Noise-driven forest-floor flora: flowers (1–8) + grass sprouts (9–20).
## Patch noise makes clumps (close together) and sparse stretches (far apart).

const TILE_PX := TileMath.TILE_PX_F
const CONTAINER_NAME := &"FloorFlora"
const BLOCK_LAYER_NAMES: Array[StringName] = [
	&"Paths", &"Buildings", &"Props", &"Foliage 1", &"Foliage 2",
]

const FLOWER_TEXTURES: Array[Texture2D] = [
	preload("res://assets/home/craftpix/sprites/floor_flora/flower_01.png"),
	preload("res://assets/home/craftpix/sprites/floor_flora/flower_02.png"),
	preload("res://assets/home/craftpix/sprites/floor_flora/flower_03.png"),
	preload("res://assets/home/craftpix/sprites/floor_flora/flower_04.png"),
	preload("res://assets/home/craftpix/sprites/floor_flora/flower_05.png"),
	preload("res://assets/home/craftpix/sprites/floor_flora/flower_06.png"),
	preload("res://assets/home/craftpix/sprites/floor_flora/flower_07.png"),
	preload("res://assets/home/craftpix/sprites/floor_flora/flower_08.png"),
]
const GRASS_TEXTURES: Array[Texture2D] = [
	preload("res://assets/home/craftpix/sprites/floor_flora/grass_09.png"),
	preload("res://assets/home/craftpix/sprites/floor_flora/grass_10.png"),
	preload("res://assets/home/craftpix/sprites/floor_flora/grass_11.png"),
	preload("res://assets/home/craftpix/sprites/floor_flora/grass_12.png"),
	preload("res://assets/home/craftpix/sprites/floor_flora/grass_13.png"),
	preload("res://assets/home/craftpix/sprites/floor_flora/grass_14.png"),
	preload("res://assets/home/craftpix/sprites/floor_flora/grass_15.png"),
	preload("res://assets/home/craftpix/sprites/floor_flora/grass_16.png"),
	preload("res://assets/home/craftpix/sprites/floor_flora/grass_17.png"),
	preload("res://assets/home/craftpix/sprites/floor_flora/grass_18.png"),
	preload("res://assets/home/craftpix/sprites/floor_flora/grass_19.png"),
	preload("res://assets/home/craftpix/sprites/floor_flora/grass_20.png"),
]

## Chance a placed sprite is a flower (else grass sprout).
@export_range(0.0, 1.0, 0.01) var flower_chance: float = 0.2
## Sparse floor coverage in low-noise areas.
@export_range(0.0, 0.5, 0.005) var density_min: float = 0.01
## Dense clump coverage in high-noise peaks.
@export_range(0.0, 1.0, 0.005) var density_max: float = 0.22
## Higher = rarer tight clumps, more open ground between them.
@export_range(1.0, 4.0, 0.05) var patch_rarity: float = 2.1
## World-space frequency of the clump field (lower = bigger patches).
@export_range(0.002, 0.08, 0.001) var patch_frequency: float = 0.012
@export_range(1, 4, 1) var cell_step: int = 1
@export_range(0.0, 1.0, 0.05) var position_jitter: float = 0.85
@export_range(0.6, 1.6, 0.05) var scale_min: float = 0.85
@export_range(0.6, 1.6, 0.05) var scale_max: float = 0.85
@export_range(1, 64, 1) var sprites_per_frame: int = 24

var _forest: Node2D
var _container: Node2D
var _seed: int = 17
var _block_layers: Array[TileMapLayer] = []
var _by_chunk: Dictionary = {}
var _spawn_queue: Array[Dictionary] = []
var _pending_spawns: Dictionary = {}
var _patch_noise := FastNoiseLite.new()
var _part_cache: Dictionary = {}


func configure(forest: Node2D, scatter_seed: float = 17.0) -> void:
	_forest = forest
	_seed = int(scatter_seed) ^ 0xF10E44
	_setup_noise()
	_ensure_container()
	_cache_block_layers()
	set_process(true)


func get_layer() -> TileMapLayer:
	## Legacy TileMap API — flora is sprite-based now.
	return null


func _setup_noise() -> void:
	_patch_noise.seed = _seed
	_patch_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_patch_noise.frequency = patch_frequency
	_patch_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_patch_noise.fractal_octaves = 3


func _process(_delta: float) -> void:
	if _spawn_queue.is_empty():
		return
	var budget := sprites_per_frame
	while budget > 0 and not _spawn_queue.is_empty():
		var job: Dictionary = _spawn_queue.pop_front()
		var chunk: Vector2i = job["chunk"] as Vector2i
		_pending_spawns[chunk] = maxi(0, int(_pending_spawns.get(chunk, 0)) - 1)
		if not _by_chunk.has(chunk):
			continue
		var entry := _spawn_sprite(job)
		if not entry.is_empty():
			(_by_chunk[chunk] as Array).append(entry)
		budget -= 1


func scatter_map(map_size_tiles: Vector2i) -> void:
	clear_all()
	var map_chunk := Vector2i(-1, -1)
	_by_chunk[map_chunk] = []
	for y in range(0, map_size_tiles.y, cell_step):
		for x in range(0, map_size_tiles.x, cell_step):
			_queue_cell(Vector2i(x, y), map_chunk)


## Kept for streamer compatibility; places one map column.
func scatter_column(x: int, y0: int, height: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var chunk := Vector2i(x, y0)
	if not _by_chunk.has(chunk):
		_by_chunk[chunk] = []
	for local_y in range(0, height, cell_step):
		var cell := Vector2i(x, y0 + local_y)
		if _queue_cell(cell, chunk):
			out.append(cell)
	return out


func scatter_chunk(chunk: Vector2i, chunk_size: int) -> void:
	if _by_chunk.has(chunk):
		return
	_by_chunk[chunk] = []
	var origin := chunk * chunk_size
	for ly in range(0, chunk_size, cell_step):
		for lx in range(0, chunk_size, cell_step):
			_queue_cell(Vector2i(origin.x + lx, origin.y + ly), chunk)


func clear_chunk(chunk: Vector2i) -> void:
	if not _by_chunk.has(chunk):
		return
	var kept: Array[Dictionary] = []
	for job in _spawn_queue:
		if (job["chunk"] as Vector2i) != chunk:
			kept.append(job)
	_spawn_queue = kept
	_pending_spawns.erase(chunk)
	for entry_v in _by_chunk[chunk] as Array:
		_free_entry(entry_v as Dictionary)
	_by_chunk.erase(chunk)


func clear_all() -> void:
	_spawn_queue.clear()
	_pending_spawns.clear()
	for chunk_v in _by_chunk.keys():
		for entry_v in _by_chunk[chunk_v] as Array:
			_free_entry(entry_v as Dictionary)
	_by_chunk.clear()
	if _container != null:
		for child in _container.get_children():
			child.queue_free()


func _ensure_container() -> void:
	if _forest == null:
		return
	_container = _forest.get_node_or_null(String(CONTAINER_NAME)) as Node2D
	if _container == null:
		_container = Node2D.new()
		_container.name = String(CONTAINER_NAME)
		_forest.add_child(_container)
		var paths := _forest.get_node_or_null("Paths")
		if paths != null:
			_forest.move_child(_container, paths.get_index())
		else:
			_forest.move_child(_container, mini(1, _forest.get_child_count() - 1))
	_container.z_index = 1
	_container.z_as_relative = false
	_container.y_sort_enabled = false
	_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _cache_block_layers() -> void:
	_block_layers.clear()
	if _forest == null:
		return
	for layer_name in BLOCK_LAYER_NAMES:
		var layer := _forest.get_node_or_null(String(layer_name)) as TileMapLayer
		if layer != null:
			_block_layers.append(layer)


func _queue_cell(cell: Vector2i, chunk: Vector2i) -> bool:
	if _forest == null or _container == null:
		return false
	if _is_blocked(cell):
		return false
	var map_px := Vector2((float(cell.x) + 0.5) * TILE_PX, (float(cell.y) + 0.5) * TILE_PX)
	var patch := _patch_strength(map_px)
	var local_density := lerpf(density_min, density_max, patch)
	if _hash01(cell, 7) >= local_density:
		return false
	## One sprite per tile — never stack overlaps on the same cell.
	var is_flower := _hash01(cell, 19) < flower_chance
	var textures := FLOWER_TEXTURES if is_flower else GRASS_TEXTURES
	if textures.is_empty():
		return false
	var type_i := int(floor(_hash01(cell, 29) * float(textures.size())))
	type_i = clampi(type_i, 0, textures.size() - 1)
	_spawn_queue.append({
		"cell": cell,
		"chunk": chunk,
		"is_flower": is_flower,
		"type_i": type_i,
		"patch": patch,
	})
	_pending_spawns[chunk] = int(_pending_spawns.get(chunk, 0)) + 1
	return true


func _spawn_sprite(job: Dictionary) -> Dictionary:
	var cell: Vector2i = job["cell"] as Vector2i
	var chunk: Vector2i = job["chunk"] as Vector2i
	var is_flower: bool = bool(job["is_flower"])
	var type_i: int = int(job["type_i"])
	var textures := FLOWER_TEXTURES if is_flower else GRASS_TEXTURES
	if type_i < 0 or type_i >= textures.size():
		return {}
	var tex := textures[type_i]
	var atlas := _get_atlas(tex)
	if atlas == null:
		return {}
	var scale_factor := lerpf(scale_min, scale_max, _hash01(cell, 41))
	## Grass sprouts render at half the flower scale.
	if not is_flower:
		scale_factor *= 0.5
	var jitter_span := TILE_PX * float(cell_step) * position_jitter
	var ox := (_hash01(cell, 53) - 0.5) * jitter_span
	var oy := (_hash01(cell, 59) - 0.5) * jitter_span
	var pos := Vector2(
		(float(cell.x) + 0.5) * TILE_PX + ox,
		(float(cell.y) + 0.5) * TILE_PX + oy,
	)
	var sprite := Sprite2D.new()
	var kind := "Flower" if is_flower else "Grass"
	sprite.name = "%s_%d_%d_%d" % [kind, type_i + 1, cell.x, cell.y]
	sprite.texture = atlas
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = true
	sprite.position = pos
	sprite.scale = Vector2(scale_factor, scale_factor)
	sprite.flip_h = _hash01(cell, 71) < 0.5
	if not is_flower:
		sprite.modulate = Color(1.0, 1.0, 1.0, 0.5)
	sprite.z_index = 0
	sprite.z_as_relative = true
	_container.add_child(sprite)
	return {"sprite": sprite, "chunk": chunk, "cell": cell}


func _get_atlas(tex: Texture2D) -> Texture2D:
	var key := tex.resource_path if tex != null else ""
	if _part_cache.has(key):
		return _part_cache[key] as Texture2D
	if tex == null:
		return null
	var region := SpriteRegionUtil.opaque_region(tex)
	var atlas: Texture2D = tex
	if region.size != Vector2i.ZERO:
		var cropped := SpriteRegionUtil.make_atlas(tex, region)
		if cropped != null:
			atlas = cropped
	_part_cache[key] = atlas
	return atlas


func _patch_strength(map_px: Vector2) -> float:
	## 0..1 patch field — peaks become dense clumps after rarity curve.
	var n := _patch_noise.get_noise_2d(map_px.x, map_px.y)
	var patch := clampf((n + 1.0) * 0.5, 0.0, 1.0)
	return pow(patch, maxf(patch_rarity, 1.0))


func _is_blocked(cell: Vector2i) -> bool:
	for layer in _block_layers:
		if layer.get_cell_source_id(cell) >= 0:
			return true
	return false


func _free_entry(entry: Dictionary) -> void:
	var sprite := entry.get("sprite", null) as Sprite2D
	if sprite != null and is_instance_valid(sprite):
		sprite.queue_free()


func _hash01(cell: Vector2i, salt: int) -> float:
	var h := int(hash(Vector3i(cell.x, cell.y, _seed ^ salt)))
	return float(h & 0x7fffffff) / float(0x7fffffff)
