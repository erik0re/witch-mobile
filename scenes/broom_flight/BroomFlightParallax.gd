class_name BroomFlightParallax
extends CanvasLayer

## Background shared with Witchy Wings: sky strip, floating clouds, forest hills, fireflies.

const TEX_SKY := preload("res://assets/witchy_wings/sky_texture.png")
const TEX_CLOUD := preload("res://assets/witchy_wings/cloud.png")
const TEX_HILLS := preload("res://assets/witchy_wings/hills_background.png")
const TEX_FIREFLIES := preload("res://assets/witchy_wings/fireflies.png")

const SPEED_SKY := 0.10
const SPEED_HILLS := 0.72
const SPEED_FIREFLIES := 0.66
const HILLS_MAX_PLAY_RATIO := 0.22
const CLOUD_COUNT := 8
const CLOUD_WRAP := 3200.0
const CLOUD_BOB_SPEED := 0.55
const FIREFLY_Y_LIFT_PX := 100.0
const FIREFLY_BOB_AMP := 14.0
const FIREFLY_BOB_SPEED := 1.08
const SKY_FALLBACK_COLOR := Color(0.188, 0.388, 0.729, 1.0)

var _root: Control
var _sky_backdrop: ColorRect
var _viewport_size := Vector2.ZERO
var _play_top := 0.0
var _play_height := 0.0
var _sky_tiles: Array[TextureRect] = []
var _sky_tile_width := 0.0
var _hills_root: Control
var _hills_tiles: Array[TextureRect] = []
var _hills_tile_width := 0.0
var _hills_tile_height := 0.0
var _hills_stride := 0.0
var _fireflies_root: Control
var _fireflies_tiles: Array[TextureRect] = []
var _fireflies_tile_width := 0.0
var _fireflies_tile_height := 0.0
var _fireflies_stride := 0.0
var _cloud_root: Control
var _clouds: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _anim_time := 0.0


func _ready() -> void:
	layer = -5
	_rng.randomize()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.clip_contents = false
	add_child(_root)
	_sky_backdrop = ColorRect.new()
	_sky_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky_backdrop.color = SKY_FALLBACK_COLOR
	_sky_backdrop.z_index = -1
	_root.add_child(_sky_backdrop)
	_hills_root = Control.new()
	_hills_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hills_root.z_index = 1
	_root.add_child(_hills_root)
	_fireflies_root = Control.new()
	_fireflies_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fireflies_root.z_index = 2
	_root.add_child(_fireflies_root)
	_cloud_root = Control.new()
	_cloud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cloud_root.z_index = 3
	_root.add_child(_cloud_root)
	set_process(true)


func _process(delta: float) -> void:
	_anim_time += delta


func fit_viewport(viewport_size: Vector2, play_top: float = 0.0) -> void:
	_viewport_size = viewport_size
	_play_top = maxf(0.0, play_top)
	_play_height = maxf(1.0, viewport_size.y - _play_top)
	_layout_sky()
	_layout_hills()
	_layout_fireflies()
	_respawn_clouds_if_needed()
	_layout_clouds()
	update_scroll(0.0)


func update_scroll(camera_x: float) -> void:
	if _viewport_size.x <= 0.0:
		return
	_update_sky_scroll(camera_x)
	_update_hills_scroll(camera_x)
	_update_fireflies_scroll(camera_x)
	_update_cloud_scroll(camera_x)


func _layout_sky() -> void:
	for tile in _sky_tiles:
		if is_instance_valid(tile):
			tile.queue_free()
	_sky_tiles.clear()
	if _viewport_size.x <= 0.0:
		return
	if _sky_backdrop:
		_sky_backdrop.position = Vector2(0.0, _play_top)
		_sky_backdrop.size = Vector2(_viewport_size.x, _play_height)
	var tile_height := _play_height
	var aspect := float(TEX_SKY.get_width()) / float(TEX_SKY.get_height())
	_sky_tile_width = tile_height * aspect
	var tiles_needed := int(ceili(_viewport_size.x / _sky_tile_width)) + 2
	for i in tiles_needed:
		var tile := TextureRect.new()
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tile.texture = TEX_SKY
		tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tile.stretch_mode = TextureRect.STRETCH_SCALE
		tile.custom_minimum_size = Vector2(_sky_tile_width, tile_height)
		tile.size = Vector2(_sky_tile_width, tile_height)
		tile.position = Vector2(float(i) * _sky_tile_width, _play_top)
		tile.z_index = 0
		_root.add_child(tile)
		_root.move_child(tile, maxi(1, _root.get_child_count() - 1))
		_sky_tiles.append(tile)


func _layout_hills() -> void:
	for tile in _hills_tiles:
		if is_instance_valid(tile):
			tile.queue_free()
	_hills_tiles.clear()
	_hills_tile_width = 0.0
	_hills_tile_height = 0.0
	_hills_stride = 0.0
	if _viewport_size.x <= 0.0 or _play_height <= 0.0:
		return
	var tex_w := float(TEX_HILLS.get_width())
	var tex_h := float(TEX_HILLS.get_height())
	_hills_tile_height = _play_height * HILLS_MAX_PLAY_RATIO
	_hills_tile_width = _hills_tile_height * (tex_w / maxf(tex_h, 1.0))
	## Edge-to-edge repeat — no alternating flip.
	_hills_stride = maxf(_hills_tile_width, 1.0)
	var tile_count := int(ceili(_viewport_size.x / _hills_stride)) + 3
	var y := _play_top + _play_height - _hills_tile_height
	for i in tile_count:
		var tile := TextureRect.new()
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tile.texture = TEX_HILLS
		tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tile.stretch_mode = TextureRect.STRETCH_SCALE
		tile.custom_minimum_size = Vector2(_hills_tile_width, _hills_tile_height)
		tile.size = Vector2(_hills_tile_width, _hills_tile_height)
		tile.position = Vector2(float(i) * _hills_stride, y)
		_hills_root.add_child(tile)
		_hills_tiles.append(tile)


func _layout_fireflies() -> void:
	for tile in _fireflies_tiles:
		if is_instance_valid(tile):
			tile.queue_free()
	_fireflies_tiles.clear()
	_fireflies_tile_width = 0.0
	_fireflies_tile_height = 0.0
	_fireflies_stride = 0.0
	if _viewport_size.x <= 0.0 or _play_height <= 0.0:
		return
	var tex_w := float(TEX_FIREFLIES.get_width())
	var tex_h := float(TEX_FIREFLIES.get_height())
	_fireflies_tile_height = _play_height * HILLS_MAX_PLAY_RATIO * 1.35
	_fireflies_tile_width = _fireflies_tile_height * (tex_w / maxf(tex_h, 1.0))
	_fireflies_stride = maxf(_fireflies_tile_width, 1.0)
	var tile_count := int(ceili(_viewport_size.x / _fireflies_stride)) + 3
	for i in tile_count:
		var tile := TextureRect.new()
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tile.texture = TEX_FIREFLIES
		tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tile.stretch_mode = TextureRect.STRETCH_SCALE
		tile.custom_minimum_size = Vector2(_fireflies_tile_width, _fireflies_tile_height)
		tile.size = Vector2(_fireflies_tile_width, _fireflies_tile_height)
		_fireflies_root.add_child(tile)
		_fireflies_tiles.append(tile)


func _fireflies_y(bob: float = 0.0) -> float:
	return (
		_play_top + _play_height - _fireflies_tile_height * 0.88
		- FIREFLY_Y_LIFT_PX
		+ bob
	)


func _respawn_clouds_if_needed() -> void:
	if not _clouds.is_empty():
		return
	for i in CLOUD_COUNT:
		var spr := TextureRect.new()
		spr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.texture = TEX_CLOUD
		spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		spr.stretch_mode = TextureRect.STRETCH_SCALE
		_cloud_root.add_child(spr)
		var depth := _rng.randf()
		var base_scale := lerpf(0.28, 0.95, depth * depth)
		var sx := base_scale * _rng.randf_range(0.75, 1.25)
		var sy := base_scale * _rng.randf_range(0.75, 1.25)
		var tex_w := float(TEX_CLOUD.get_width()) * sx
		var tex_h := float(TEX_CLOUD.get_height()) * sy
		spr.custom_minimum_size = Vector2(tex_w, tex_h)
		spr.size = Vector2(tex_w, tex_h)
		spr.pivot_offset = Vector2(tex_w * 0.5, tex_h * 0.5)
		if _rng.randf() < 0.45:
			spr.scale.x = -1.0
		var darkness := _rng.randf_range(-0.35, 0.35)
		var tinted := Color.WHITE.lerp(Color(0.78, 0.52, 0.36, 1.0), darkness)
		var alpha := _rng.randf_range(0.65, 0.9)
		spr.modulate = Color(tinted.r, tinted.g, tinted.b, alpha)
		spr.z_index = int(depth * 4.0)
		_clouds.append({
			"node": spr,
			"speed": lerpf(0.18, 0.42, depth),
			"home_x": _rng.randf() * CLOUD_WRAP,
			"y_ratio": _rng.randf_range(0.05, 0.48),
			"width": tex_w,
			"bob": _rng.randf() * TAU,
			"bob_amp": _rng.randf_range(2.0, 8.0),
		})


func _layout_clouds() -> void:
	if _play_height <= 0.0:
		return
	for cloud in _clouds:
		var spr: TextureRect = cloud["node"]
		var y := _play_top + _play_height * float(cloud["y_ratio"])
		spr.position = Vector2(spr.position.x, y)


func _update_sky_scroll(camera_x: float) -> void:
	if _sky_tile_width <= 0.0:
		return
	var scroll_x := fposmod(camera_x * SPEED_SKY, _sky_tile_width)
	for i in _sky_tiles.size():
		_sky_tiles[i].position.x = (float(i) * _sky_tile_width) - scroll_x
		_sky_tiles[i].position.y = _play_top


func _update_hills_scroll(camera_x: float) -> void:
	if _hills_stride <= 0.0 or _hills_tiles.is_empty():
		return
	var world_scroll := camera_x * SPEED_HILLS
	var first_cell := int(floorf(world_scroll / _hills_stride)) - 1
	var y := _play_top + _play_height - _hills_tile_height
	for i in _hills_tiles.size():
		var cell := first_cell + i
		var tile: TextureRect = _hills_tiles[i]
		tile.position = Vector2(float(cell) * _hills_stride - world_scroll, y)
		tile.texture = TEX_HILLS


func _update_fireflies_scroll(camera_x: float) -> void:
	if _fireflies_stride <= 0.0 or _fireflies_tiles.is_empty():
		return
	var world_scroll := camera_x * SPEED_FIREFLIES
	var bob := sin(_anim_time * FIREFLY_BOB_SPEED) * FIREFLY_BOB_AMP
	bob += sin(_anim_time * FIREFLY_BOB_SPEED * 1.7 + 1.1) * (FIREFLY_BOB_AMP * 0.35)
	var y := _fireflies_y(bob)
	var first_cell := int(floorf(world_scroll / _fireflies_stride)) - 1
	for i in _fireflies_tiles.size():
		var cell := first_cell + i
		var tile: TextureRect = _fireflies_tiles[i]
		tile.position = Vector2(float(cell) * _fireflies_stride - world_scroll, y)
		var pulse := 0.82 + 0.18 * sin(_anim_time * 2.1 + float(cell) * 0.7)
		tile.modulate = Color(1.0, 1.0, 1.0, pulse)


func _update_cloud_scroll(camera_x: float) -> void:
	for cloud in _clouds:
		var spr: TextureRect = cloud["node"]
		var speed: float = cloud["speed"]
		var home_x: float = cloud["home_x"]
		var width: float = cloud["width"]
		var x := home_x - fposmod(camera_x * speed, CLOUD_WRAP)
		if x + width < -80.0:
			x += CLOUD_WRAP
		elif x > _viewport_size.x + 80.0:
			x -= CLOUD_WRAP
		var bob := sin(_anim_time * CLOUD_BOB_SPEED + float(cloud["bob"])) * float(cloud["bob_amp"])
		var y := _play_top + _play_height * float(cloud["y_ratio"]) + bob
		spr.position = Vector2(x, y)
