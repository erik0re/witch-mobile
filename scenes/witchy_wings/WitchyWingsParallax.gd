class_name WitchyWingsParallax
extends CanvasLayer

## Full-bleed repeating sky + scrolling hills backdrop + scattered cloud sprites
## + a slow, high-bob firefly sheet when the camera zooms out.

const TEX_SKY_PATH := "res://assets/witchy_wings/sky_texture.png"
const TEX_CLOUD_PATH := "res://assets/witchy_wings/cloud.png"
const TEX_HILLS_PATH := "res://assets/witchy_wings/hills_background.png"
const TEX_FIREFLIES_PATH := "res://assets/witchy_wings/fireflies.png"

const SPEED_SKY := 0.07
const SPEED_HILLS := 0.62
## Slightly slower than hills so the dots drift ahead of the forest.
const SPEED_FIREFLIES := 0.56
const FIREFLY_IDLE_DRIFT := 8.0
const FIREFLY_BOB_AMP := 14.0
const FIREFLY_BOB_SPEED := 1.08
## Lift the firefly sheet above the hill silhouette (screen px).
const FIREFLY_Y_LIFT_PX := 100.0
## Hills sit along the bottom under the cloud band.
const HILLS_MAX_PLAY_RATIO := 0.21
## Reveal hills / fireflies only when zoomed out (matches level play→air zoom).
const HILLS_ZOOM_HIDE := 0.56
const HILLS_ZOOM_SHOW := 0.22
## Push hills down when fully visible so more sky sits between track and forest.
const HILLS_ZOOMED_SINK_PX := 110.0
const CLOUD_COUNT := 9
## Virtual wrap width in scroll units (keeps clouds looping across long runs).
const CLOUD_WRAP := 4200.0
## Lower = slower vertical bob on floating sky clouds.
const CLOUD_BOB_SPEED := 0.55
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
## Distance between tile origins (tile width minus overlap).
var _hills_stride := 0.0
var _camera_zoom := HILLS_ZOOM_HIDE
var _cloud_root: Control
var _clouds: Array[Dictionary] = []
var _fireflies_root: Control
var _fireflies_tiles: Array[TextureRect] = []
var _fireflies_tile_width := 0.0
var _fireflies_tile_height := 0.0
var _fireflies_stride := 0.0
var _rng := RandomNumberGenerator.new()
var _tex_sky: Texture2D
var _tex_cloud: Texture2D
var _tex_hills: Texture2D
var _tex_fireflies: Texture2D
## Extra world scroll (already scaled) applied only to the sky tiles.
var sky_scroll_extra := 0.0
## Time-based drift so clouds / fireflies still bob/scroll before the witch moves.
var _cloud_anim_time := 0.0
const CLOUD_IDLE_DRIFT := 22.0


func _ready() -> void:
	layer = -5
	_rng.randomize()
	_tex_sky = load(TEX_SKY_PATH) as Texture2D
	_tex_cloud = load(TEX_CLOUD_PATH) as Texture2D
	_tex_hills = load(TEX_HILLS_PATH) as Texture2D
	_tex_fireflies = load(TEX_FIREFLIES_PATH) as Texture2D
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
	_hills_root.clip_contents = false
	_hills_root.z_index = 1
	_root.add_child(_hills_root)
	_fireflies_root = Control.new()
	_fireflies_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fireflies_root.clip_contents = false
	_fireflies_root.z_index = 2
	_root.add_child(_fireflies_root)
	_cloud_root = Control.new()
	_cloud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cloud_root.z_index = 3
	_root.add_child(_cloud_root)


func fit_viewport(viewport_size: Vector2, play_top: float = 0.0) -> void:
	_viewport_size = viewport_size
	_play_top = maxf(0.0, play_top)
	_play_height = maxf(1.0, viewport_size.y - _play_top)
	reset_cloud_anim()
	_layout_sky()
	_layout_hills()
	_layout_fireflies()
	_respawn_clouds_if_needed()
	_layout_clouds()
	update_scroll(0.0)


func reset_cloud_anim() -> void:
	_cloud_anim_time = 0.0


func update_scroll(camera_x: float, camera_zoom: float = -1.0, delta: float = 0.0, motion_scale: float = 1.0) -> void:
	if _viewport_size.x <= 0.0:
		return
	if camera_zoom > 0.0:
		_camera_zoom = camera_zoom
	if delta > 0.0:
		_cloud_anim_time += delta
	_update_sky_scroll(camera_x + sky_scroll_extra)
	_update_hills_scroll(camera_x)
	_update_fireflies_scroll(camera_x, motion_scale)
	_update_cloud_scroll(camera_x, motion_scale)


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
	if _tex_sky == null:
		return
	var tile_height := _play_height
	var aspect_w_over_h := float(_tex_sky.get_width()) / float(_tex_sky.get_height())
	_sky_tile_width = tile_height * aspect_w_over_h
	var tiles_needed := int(ceili(_viewport_size.x / _sky_tile_width)) + 2
	for i in tiles_needed:
		var tile := TextureRect.new()
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tile.texture = _tex_sky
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
	if _tex_hills == null or _viewport_size.x <= 0.0 or _play_height <= 0.0:
		return
	var tex_w := float(_tex_hills.get_width())
	var tex_h := float(_tex_hills.get_height())
	_hills_tile_height = _play_height * HILLS_MAX_PLAY_RATIO
	_hills_tile_width = _hills_tile_height * (tex_w / maxf(tex_h, 1.0))
	## Edge-to-edge repeat — no alternating flip.
	_hills_stride = maxf(_hills_tile_width, 1.0)
	var tile_count := int(ceili(_viewport_size.x / _hills_stride)) + 3
	var y := _hills_y()
	for i in tile_count:
		var tile := TextureRect.new()
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tile.texture = _tex_hills
		tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tile.stretch_mode = TextureRect.STRETCH_SCALE
		tile.custom_minimum_size = Vector2(_hills_tile_width, _hills_tile_height)
		tile.size = Vector2(_hills_tile_width, _hills_tile_height)
		tile.position = Vector2(float(i) * _hills_stride, y)
		_hills_root.add_child(tile)
		_hills_tiles.append(tile)
	_update_hills_scroll(0.0)


func _layout_fireflies() -> void:
	for tile in _fireflies_tiles:
		if is_instance_valid(tile):
			tile.queue_free()
	_fireflies_tiles.clear()
	_fireflies_tile_width = 0.0
	_fireflies_tile_height = 0.0
	_fireflies_stride = 0.0
	if _tex_fireflies == null or _viewport_size.x <= 0.0 or _play_height <= 0.0:
		return
	var tex_w := float(_tex_fireflies.get_width())
	var tex_h := float(_tex_fireflies.get_height())
	## Match hills height band so the dots sit over the forest silhouette.
	_fireflies_tile_height = _play_height * HILLS_MAX_PLAY_RATIO * 1.35
	_fireflies_tile_width = _fireflies_tile_height * (tex_w / maxf(tex_h, 1.0))
	_fireflies_stride = maxf(_fireflies_tile_width, 1.0)
	var tile_count := int(ceili(_viewport_size.x / _fireflies_stride)) + 3
	for i in tile_count:
		var tile := TextureRect.new()
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tile.texture = _tex_fireflies
		tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tile.stretch_mode = TextureRect.STRETCH_SCALE
		tile.custom_minimum_size = Vector2(_fireflies_tile_width, _fireflies_tile_height)
		tile.size = Vector2(_fireflies_tile_width, _fireflies_tile_height)
		tile.modulate = Color(1.0, 1.0, 1.0, 0.95)
		_fireflies_root.add_child(tile)
		_fireflies_tiles.append(tile)
	_update_fireflies_scroll(0.0, 1.0)


## Slide hills off the bottom while zoomed in; pull them up as the camera opens.
func _hills_y() -> float:
	var y_visible := _play_top + _play_height - _hills_tile_height + HILLS_ZOOMED_SINK_PX
	var y_hidden := _play_top + _play_height + _hills_tile_height * 0.35
	var t := inverse_lerp(HILLS_ZOOM_SHOW, HILLS_ZOOM_HIDE, _camera_zoom)
	t = clampf(t, 0.0, 1.0)
	return lerpf(y_visible, y_hidden, t)


func _fireflies_y(bob: float = 0.0) -> float:
	## Same band as hills, lifted higher so dots sit above the silhouette.
	var y_visible := (
		_play_top + _play_height - _fireflies_tile_height * 0.88
		- FIREFLY_Y_LIFT_PX
		+ HILLS_ZOOMED_SINK_PX
		+ bob
	)
	var y_hidden := _play_top + _play_height + _fireflies_tile_height * 0.4
	var t := inverse_lerp(HILLS_ZOOM_SHOW, HILLS_ZOOM_HIDE, _camera_zoom)
	t = clampf(t, 0.0, 1.0)
	return lerpf(y_visible, y_hidden, t)


func _respawn_clouds_if_needed() -> void:
	if not _clouds.is_empty() or _tex_cloud == null:
		return
	for i in CLOUD_COUNT:
		var spr := TextureRect.new()
		spr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.texture = _tex_cloud
		spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		spr.stretch_mode = TextureRect.STRETCH_SCALE
		_cloud_root.add_child(spr)
		var depth := _rng.randf()
		var base_scale := lerpf(0.35, 1.15, depth * depth)
		var sx := base_scale * _rng.randf_range(0.75, 1.25)
		var sy := base_scale * _rng.randf_range(0.75, 1.25)
		var tex_w := float(_tex_cloud.get_width()) * sx
		var tex_h := float(_tex_cloud.get_height()) * sy
		spr.custom_minimum_size = Vector2(tex_w, tex_h)
		spr.size = Vector2(tex_w, tex_h)
		spr.pivot_offset = Vector2(tex_w * 0.5, tex_h * 0.5)
		if _rng.randf() < 0.45:
			spr.scale.x = -1.0
		# Vary opacity and deepen with a warm orangey shade (not pure gray).
		var darkness := _rng.randf_range(-0.5, 0.5)
		var tinted := Color.WHITE.lerp(Color(0.78, 0.52, 0.36, 1.0), darkness)
		var alpha := _rng.randf_range(0.65, 0.85)
		spr.modulate = Color(tinted.r, tinted.g, tinted.b, alpha)
		spr.z_index = int(depth * 6.0) + _rng.randi_range(0, 2)
		var speed := lerpf(0.05, 0.40, depth)
		_clouds.append({
			"node": spr,
			"speed": speed,
			"home_x": _rng.randf() * CLOUD_WRAP,
			"y_ratio": _rng.randf_range(0.02, 0.52),
			"width": tex_w,
			"height": tex_h,
			"bob": _rng.randf() * TAU,
			"bob_amp": _rng.randf_range(2.0, 10.0),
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
	var y := _hills_y()
	for i in _hills_tiles.size():
		var cell := first_cell + i
		var tile: TextureRect = _hills_tiles[i]
		tile.position = Vector2(float(cell) * _hills_stride - world_scroll, y)
		tile.texture = _tex_hills
		tile.scale = Vector2.ONE


func _update_fireflies_scroll(camera_x: float, motion_scale: float = 1.0) -> void:
	if _fireflies_stride <= 0.0 or _fireflies_tiles.is_empty():
		return
	var motion := clampf(motion_scale, 0.0, 1.0)
	var scroll_drive := (
		camera_x * SPEED_FIREFLIES * motion
		+ _cloud_anim_time * FIREFLY_IDLE_DRIFT * motion
	)
	var bob := sin(_cloud_anim_time * FIREFLY_BOB_SPEED) * FIREFLY_BOB_AMP
	bob += sin(_cloud_anim_time * FIREFLY_BOB_SPEED * 1.7 + 1.1) * (FIREFLY_BOB_AMP * 0.35)
	var y := _fireflies_y(bob)
	var first_cell := int(floorf(scroll_drive / _fireflies_stride)) - 1
	for i in _fireflies_tiles.size():
		var cell := first_cell + i
		var tile: TextureRect = _fireflies_tiles[i]
		tile.position = Vector2(float(cell) * _fireflies_stride - scroll_drive, y)
		## Soft glow pulse so the layer still feels alive when barely scrolling.
		var pulse := 0.82 + 0.18 * sin(_cloud_anim_time * 2.1 + float(cell) * 0.7)
		tile.modulate = Color(1.0, 1.0, 1.0, pulse)


func _update_cloud_scroll(camera_x: float, motion_scale: float = 1.0) -> void:
	var motion := clampf(motion_scale, 0.0, 1.0)
	## Half speed at the start; time drift keeps bob/scroll alive before the witch moves.
	var scroll_drive := camera_x * motion + _cloud_anim_time * CLOUD_IDLE_DRIFT * motion
	for cloud in _clouds:
		var spr: TextureRect = cloud["node"]
		var speed: float = cloud["speed"]
		var home_x: float = cloud["home_x"]
		var width: float = cloud["width"]
		var x := home_x - fposmod(scroll_drive * speed, CLOUD_WRAP)
		if x + width < -80.0:
			x += CLOUD_WRAP
		elif x > _viewport_size.x + 80.0:
			x -= CLOUD_WRAP
		var bob: float = sin(
			_cloud_anim_time * CLOUD_BOB_SPEED + float(cloud["bob"])
		) * float(cloud["bob_amp"])
		var y := _play_top + _play_height * float(cloud["y_ratio"]) + bob
		spr.position = Vector2(x, y)
