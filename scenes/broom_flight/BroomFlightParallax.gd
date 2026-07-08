class_name BroomFlightParallax
extends CanvasLayer

const TEX_SKY := preload("res://assets/broom_flight/sky_background.png")
const TEX_TREES_1 := preload("res://assets/broom_flight/tree_background.png")
const TEX_TREES_2 := preload("res://assets/broom_flight/tree_background_2.png")
const TEX_CLOUDS_1 := preload("res://assets/broom_flight/clouds_1.png")
const TEX_CLOUDS_2 := preload("res://assets/broom_flight/clouds_2.png")

const REGION_SKY := Rect2i(0, 0, 400, 270)
const REGION_TREES_1 := Rect2i(0, 195, 400, 75)
const REGION_TREES_2 := Rect2i(0, 261, 398, 9)
const REGION_CLOUDS_1 := Rect2i(27, 180, 293, 23)
const REGION_CLOUDS_2 := Rect2i(7, 32, 383, 99)

const SPEED_SKY := 0.1
const SPEED_CLOUDS_2 := 0.28
const SPEED_CLOUDS_1 := 0.36
const SPEED_TREES_1 := 0.82
const SPEED_TREES_2 := 0.95

const ANCHOR_FILL := 0
const ANCHOR_BOTTOM := 1
const ANCHOR_TOP := 2

var _root: Control
var _viewport_size := Vector2.ZERO
var _play_top := 0.0
var _play_height := 0.0
var _layers: Array[Dictionary] = []


func _ready() -> void:
	layer = -5
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_layers()


func fit_viewport(viewport_size: Vector2, play_top: float = 0.0) -> void:
	_viewport_size = viewport_size
	_play_top = maxf(0.0, play_top)
	_play_height = maxf(1.0, viewport_size.y - _play_top)
	_layout_layers()
	update_scroll(0.0)


func update_scroll(camera_x: float) -> void:
	if _viewport_size.x <= 0.0:
		return
	for layer_data in _layers:
		_update_layer_scroll(layer_data, camera_x)


func _build_layers() -> void:
	_layers.clear()
	for child in _root.get_children():
		child.queue_free()
	_add_layer(TEX_SKY, REGION_SKY, SPEED_SKY, ANCHOR_FILL, 0.0, 0)
	_add_layer(TEX_CLOUDS_2, REGION_CLOUDS_2, SPEED_CLOUDS_2, ANCHOR_TOP, 0.06, 1)
	_add_layer(TEX_CLOUDS_1, REGION_CLOUDS_1, SPEED_CLOUDS_1, ANCHOR_TOP, 0.58, 2)
	_add_layer(TEX_TREES_1, REGION_TREES_1, SPEED_TREES_1, ANCHOR_BOTTOM, 0.0, 3)
	_add_layer(TEX_TREES_2, REGION_TREES_2, SPEED_TREES_2, ANCHOR_BOTTOM, 0.0, 4)


func _add_layer(
	texture: Texture2D,
	region: Rect2i,
	speed: float,
	anchor_mode: int,
	top_offset_ratio: float,
	z_index: int,
) -> void:
	var layer_root := Control.new()
	layer_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer_root.z_index = z_index
	_root.add_child(layer_root)
	var tiles: Array[TextureRect] = []
	_layers.append({
		"root": layer_root,
		"texture": texture,
		"region": region,
		"speed": speed,
		"anchor_mode": anchor_mode,
		"top_offset_ratio": top_offset_ratio,
		"tiles": tiles,
		"tile_width": 0.0,
	})


func _layout_layers() -> void:
	if _viewport_size.x <= 0.0 or _viewport_size.y <= 0.0:
		return
	var width_scale: float = _viewport_size.x / float(REGION_SKY.size.x)
	for layer_data in _layers:
		var layer_root: Control = layer_data["root"]
		for tile in layer_data["tiles"]:
			tile.queue_free()
		layer_data["tiles"] = []
		var atlas := AtlasTexture.new()
		atlas.atlas = layer_data["texture"]
		atlas.region = layer_data["region"]
		var region: Rect2i = layer_data["region"]
		var anchor_mode: int = layer_data["anchor_mode"]
		var tile_width: float = float(region.size.x) * width_scale
		var tile_height: float = float(region.size.y) * width_scale
		if anchor_mode == ANCHOR_FILL:
			tile_height = _play_height
		layer_data["tile_width"] = tile_width
		var tile_count: int = ceili(_viewport_size.x / tile_width) + 2
		for i in tile_count:
			var tile := TextureRect.new()
			tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tile.texture = atlas
			tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			if anchor_mode == ANCHOR_FILL:
				tile.stretch_mode = TextureRect.STRETCH_SCALE
			else:
				tile.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tile.custom_minimum_size = Vector2(tile_width, tile_height)
			tile.size = Vector2(tile_width, tile_height)
			tile.position = Vector2(i * tile_width, _layer_y(layer_data, tile_height))
			layer_root.add_child(tile)
			layer_data["tiles"].append(tile)


func _layer_y(layer_data: Dictionary, tile_height: float) -> float:
	var anchor_mode: int = layer_data["anchor_mode"]
	match anchor_mode:
		ANCHOR_FILL:
			return _play_top
		ANCHOR_BOTTOM:
			return _play_top + _play_height - tile_height
		_:
			return _play_top + _play_height * layer_data["top_offset_ratio"]
	return _play_top


func _update_layer_scroll(layer_data: Dictionary, camera_x: float) -> void:
	var tile_width: float = layer_data["tile_width"]
	if tile_width <= 0.0:
		return
	var speed: float = layer_data["speed"]
	var offset: float = fposmod(camera_x * speed, tile_width)
	var tiles: Array = layer_data["tiles"]
	for i in tiles.size():
		var tile: TextureRect = tiles[i]
		tile.position.x = (i * tile_width) - offset
