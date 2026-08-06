class_name ForestFlowerScatter
extends Node
## Seeded scatter of artwork16 sheet-1 flower tiles onto a dedicated TileMapLayer.
## Density follows the same patch noise as procedural grass, at lower frequency.

const SOURCE_ID := 1
const LAYER_NAME := &"FlowerScatter"
const TILE_PX := 16.0
const FLOWER_SHADER := preload("res://shaders/forest_flower.gdshader")
## Medium-dark green rim around flower pixels.
const OUTLINE_COLOR := Color(0.30, 0.52, 0.34, 1.0) # ~#4c8557
const BLOCK_LAYER_NAMES: Array[StringName] = [
	&"Paths", &"Buildings", &"Props", &"Foliage 1", &"Foliage 2",
]

@export_range(0.0, 0.5, 0.005) var density_min: float = 0.003
@export_range(0.0, 0.5, 0.005) var density_max: float = 0.04
## Multiplier on grass patch scale (< 1 = larger, smoother flower clumps).
@export_range(0.1, 1.0, 0.05) var grass_freq_mult: float = 0.35
@export var outline_color: Color = OUTLINE_COLOR:
	set(v):
		outline_color = v
		_apply_flower_material()

@export_range(4.0, 40.0, 0.5) var sway_radius: float = 12.0:
	set(v):
		sway_radius = v
		_apply_flower_material()

@export_range(0.0, 8.0, 0.1) var sway_strength: float = 3.0:
	set(v):
		sway_strength = v
		_apply_flower_material()

var _forest: Node2D
var _layer: TileMapLayer
var _player: Node2D
var _variant_seed: int = 17
var _grass_seed: float = 17.0
var _grass_cell_px: float = 17.0
var _grass_patch_scale: float = 0.018
var _grass_dense_rarity: float = 2.4
var _block_layers: Array[TileMapLayer] = []


func configure(forest: Node2D, scatter_seed: float = 17.0) -> void:
	_forest = forest
	_grass_seed = scatter_seed
	_variant_seed = int(scatter_seed) ^ 0xF10E44
	_ensure_layer()
	_cache_block_layers()
	_sync_grass_params_from_filler()
	_player = _forest.get_node_or_null("Player") as Node2D if _forest != null else null
	set_process(true)


func _process(_delta: float) -> void:
	if _layer == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = _forest.get_node_or_null("Player") as Node2D if _forest != null else null
	var mat := _layer.material as ShaderMaterial
	if mat == null:
		return
	if _player != null:
		## Same space as TileMapLayer VERTEX (forest-local pixels).
		mat.set_shader_parameter("player_world_pos", _player.position)
	else:
		mat.set_shader_parameter("player_world_pos", Vector2(-99999.0, -99999.0))


func get_layer() -> TileMapLayer:
	return _layer


## Place flowers for a full map (Forest Home).
func scatter_map(map_size_tiles: Vector2i) -> void:
	if _layer == null:
		return
	_sync_grass_params_from_filler()
	_layer.clear()
	for y in range(map_size_tiles.y):
		for x in range(map_size_tiles.x):
			_try_place(Vector2i(x, y))


## Place flowers for one chunk column; returns cells placed (for stream unload).
func scatter_column(x: int, y0: int, height: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if _layer == null:
		return out
	for local_y in range(height):
		var cell := Vector2i(x, y0 + local_y)
		if _try_place(cell):
			out.append(cell)
	return out


func _ensure_layer() -> void:
	if _forest == null:
		return
	_layer = _forest.get_node_or_null(String(LAYER_NAME)) as TileMapLayer
	if _layer == null:
		_layer = TileMapLayer.new()
		_layer.name = String(LAYER_NAME)
		_forest.add_child(_layer)
		## Sit with ground-detail decoration, under foliage/buildings.
		var paths := _forest.get_node_or_null("Paths")
		if paths != null:
			_forest.move_child(_layer, paths.get_index())
		else:
			_forest.move_child(_layer, 1)
	_layer.z_index = 1
	_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tileset: TileSet = null
	for child in _forest.get_children():
		if child is TileMapLayer and (child as TileMapLayer).tile_set != null:
			tileset = (child as TileMapLayer).tile_set
			break
	_layer.tile_set = tileset
	_apply_flower_material()


func _apply_flower_material() -> void:
	if _layer == null:
		return
	var mat := _layer.material as ShaderMaterial
	if mat == null or mat.shader != FLOWER_SHADER:
		mat = ShaderMaterial.new()
		mat.shader = FLOWER_SHADER
		_layer.material = mat
	mat.set_shader_parameter("outline_color", outline_color)
	mat.set_shader_parameter("alpha_threshold", 0.1)
	mat.set_shader_parameter("sway_radius", sway_radius)
	mat.set_shader_parameter("sway_strength", sway_strength)
	mat.set_shader_parameter("flower_size", 0.5)
	mat.set_shader_parameter("tile_px", TILE_PX)


func _cache_block_layers() -> void:
	_block_layers.clear()
	if _forest == null:
		return
	for layer_name in BLOCK_LAYER_NAMES:
		var layer := _forest.get_node_or_null(String(layer_name)) as TileMapLayer
		if layer != null:
			_block_layers.append(layer)


func _sync_grass_params_from_filler() -> void:
	if _forest == null:
		return
	var filler := _forest.get_node_or_null("FillerGround") as ForestFillerGround
	if filler == null:
		return
	_grass_seed = filler.ground_seed
	_grass_cell_px = filler.grass_cell_px
	_grass_patch_scale = filler.grass_patch_scale
	_grass_dense_rarity = filler.grass_dense_rarity


func _try_place(cell: Vector2i) -> bool:
	if _layer == null:
		return false
	if _is_blocked(cell):
		return false
	var map_px := Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5) * TILE_PX
	## Same grass patch field, sampled at lower frequency.
	var patch := _grass_patch_at(map_px)
	var local_density := lerpf(density_min, density_max, patch)
	if _variant_hash01(cell, 7) >= local_density:
		return false
	var flowers: Array[Vector2i] = Artwork16TileSetBuilder.SHEET_1_FLOWER_TILES
	if flowers.is_empty():
		return false
	var idx := int(_variant_hash01(cell, 29) * float(flowers.size()))
	idx = clampi(idx, 0, flowers.size() - 1)
	_layer.set_cell(cell, SOURCE_ID, flowers[idx], 0)
	return true


func _is_blocked(cell: Vector2i) -> bool:
	for layer in _block_layers:
		if layer.get_cell_source_id(cell) >= 0:
			return true
	return false


## Mirrors forest_filler_ground.gdshader patch sampling (lower frequency via grass_freq_mult).
func _grass_patch_at(map_px: Vector2) -> float:
	var coarse := maxf(_grass_cell_px, 2.0)
	var cell_origin: Vector2 = Vector2(floorf(map_px.x / coarse), floorf(map_px.y / coarse)) * coarse
	var scale := _grass_patch_scale * grass_freq_mult
	var patch := _value_noise(cell_origin * scale + Vector2(_grass_seed * 0.13, _grass_seed * 0.29))
	return pow(clampf(patch, 0.0, 1.0), maxf(_grass_dense_rarity, 1.0))


## Matches forest_filler_ground.gdshader hash21 (seed = ground_seed).
func _hash21(p: Vector2) -> float:
	## fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973))
	var p3 := Vector3(
		_fract(p.x * 0.1031),
		_fract(p.y * 0.1030),
		_fract(p.x * 0.0973)
	)
	var bump := 33.33 + _grass_seed * 0.17
	## p3 += dot(p3, p3.yzx + bump)
	var yzx := Vector3(p3.y + bump, p3.z + bump, p3.x + bump)
	var dep := p3.dot(yzx)
	p3 += Vector3(dep, dep, dep)
	return _fract((p3.x + p3.y) * p3.z)


func _value_noise(p: Vector2) -> float:
	var i := Vector2(floorf(p.x), floorf(p.y))
	var f := p - i
	var u := Vector2(f.x * f.x * (3.0 - 2.0 * f.x), f.y * f.y * (3.0 - 2.0 * f.y))
	var a := _hash21(i)
	var b := _hash21(i + Vector2(1.0, 0.0))
	var c := _hash21(i + Vector2(0.0, 1.0))
	var d := _hash21(i + Vector2(1.0, 1.0))
	return lerpf(lerpf(a, b, u.x), lerpf(c, d, u.x), u.y)


func _variant_hash01(cell: Vector2i, salt: int) -> float:
	var h := int(hash(Vector3i(cell.x, cell.y, _variant_seed ^ salt)))
	return float(h & 0x7fffffff) / float(0x7fffffff)


func _fract(x: float) -> float:
	return x - floorf(x)
