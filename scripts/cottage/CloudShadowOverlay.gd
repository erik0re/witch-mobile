class_name CloudShadowOverlay
extends CanvasLayer
## Soft circular cloud shadows in world space. They drift north-east on their
## own path and stay put when the camera/player moves. Drawn only on-screen.

const SHADER: Shader = preload("res://shaders/cloud_shadows.gdshader")
const MAX_CLOUDS := 8
## Same travel as ForestWind: bottom-left → top-right (Y-down).
const WIND_DIR := Vector2(0.7071068, -0.7071068)
const WIND_PERP := Vector2(0.7071068, 0.7071068)

## Seconds between new clouds (random in this range).
@export_range(0.5, 60.0, 0.5) var spawn_interval_min: float = 1.0
@export_range(0.5, 60.0, 0.5) var spawn_interval_max: float = 10.0
## How long one circle takes to cross its spawn-time view.
@export_range(6.0, 90.0, 0.5) var pass_duration: float = 28.0
@export_range(0.0, 60.0, 0.5) var startup_delay: float = 6.0
@export_range(0.0, 0.6, 0.01) var shadow_strength: float = 0.2
## Radius as a fraction of the camera view height (converted to world px at spawn).
@export_range(0.15, 1.2, 0.01) var circle_radius: float = 0.55
## Each cloud is a random fraction of that base size.
@export_range(0.2, 1.0, 0.01) var size_scale_min: float = 0.50
@export_range(0.2, 1.0, 0.01) var size_scale_max: float = 0.80
@export_range(0.02, 0.5, 0.01) var softness: float = 0.18
## >1 squashes height so the blob is wider than tall.
@export_range(1.0, 2.0, 0.01) var oval_squash: float = 1.28
## Lower = bigger edge chunks.
@export_range(0.35, 2.5, 0.01) var chunk_scale: float = 0.72
@export_range(0.0, 0.6, 0.01) var chunk_amp: float = 0.26
## Extra vertical spawn range past the camera top/bottom (fraction of view height).
@export_range(0.0, 1.0, 0.01) var spawn_y_spread: float = 0.35
@export var shadow_color: Color = Color(0.10, 0.12, 0.16, 1.0)

var _rect: ColorRect
var _mat: ShaderMaterial
var _cooldown: float = 6.0
var _clouds: Array[Dictionary] = []


func configure(_scatter_seed: float = 17.0) -> void:
	layer = 8
	follow_viewport_enabled = false
	_ensure_rect()
	_cooldown = maxf(startup_delay, 0.0)
	_clouds.clear()
	_push_clouds()
	set_process(true)


func _ensure_rect() -> void:
	_rect = get_node_or_null("ShadowRect") as ColorRect
	if _rect == null:
		_rect = ColorRect.new()
		_rect.name = "ShadowRect"
		add_child(_rect)
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.offset_left = 0.0
	_rect.offset_top = 0.0
	_rect.offset_right = 0.0
	_rect.offset_bottom = 0.0
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.color = Color(1, 1, 1, 1)
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
	_rect.material = _mat
	_apply_static_params()


func _camera_world_rect() -> Rect2:
	var vp := get_viewport()
	if vp == null:
		return Rect2(Vector2.ZERO, Vector2(320.0, 384.0))
	var screen := vp.get_visible_rect().size
	var inv := vp.get_canvas_transform().affine_inverse()
	var top_left: Vector2 = inv * Vector2.ZERO
	var bottom_right: Vector2 = inv * screen
	return Rect2(top_left, bottom_right - top_left)


func _apply_static_params() -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("shadow_strength", shadow_strength)
	_mat.set_shader_parameter("softness", softness)
	_mat.set_shader_parameter("oval_squash", oval_squash)
	_mat.set_shader_parameter("chunk_scale", chunk_scale)
	_mat.set_shader_parameter("chunk_amp", chunk_amp)
	_mat.set_shader_parameter("shadow_color", shadow_color)


func _process(delta: float) -> void:
	if _rect == null or _mat == null:
		return
	var i := 0
	while i < _clouds.size():
		var cloud: Dictionary = _clouds[i]
		cloud["t"] = float(cloud["t"]) + delta
		if float(cloud["t"]) >= float(cloud["duration"]):
			_clouds.remove_at(i)
			continue
		_clouds[i] = cloud
		i += 1
	_cooldown -= delta
	if _cooldown <= 0.0:
		_spawn_cloud()
		_cooldown = _next_spawn_wait()
	_push_clouds()


func _next_spawn_wait() -> float:
	var lo := minf(spawn_interval_min, spawn_interval_max)
	var hi := maxf(spawn_interval_min, spawn_interval_max)
	return randf_range(lo, hi)


func _spawn_cloud() -> void:
	if _clouds.size() >= MAX_CLOUDS:
		return
	var view := _camera_world_rect()
	if view.size.x <= 1.0 or view.size.y <= 1.0:
		return
	var view_h := view.size.y
	var lo := minf(size_scale_min, size_scale_max)
	var hi := maxf(size_scale_min, size_scale_max)
	var radius := circle_radius * view_h * randf_range(lo, hi)
	var pad := radius + 0.08 * view_h
	var dir := WIND_DIR.normalized()
	var y_extra := spawn_y_spread * view_h
	var spawn_y := randf_range(view.position.y - y_extra, view.position.y + view.size.y + y_extra)
	var start := Vector2(view.position.x - pad, spawn_y)
	var travel := view.size.length() + pad * 2.0
	_clouds.append({
		"t": 0.0,
		"duration": maxf(pass_duration, 0.1),
		"radius": radius,
		"start": start,
		"end": start + dir * travel,
	})


func _push_clouds() -> void:
	if _mat == null:
		return
	_apply_static_params()
	var view := _camera_world_rect()
	_mat.set_shader_parameter("world_origin", view.position)
	_mat.set_shader_parameter("world_size", view.size)
	var centers := PackedVector2Array()
	var radii := PackedFloat32Array()
	centers.resize(MAX_CLOUDS)
	radii.resize(MAX_CLOUDS)
	var n := mini(_clouds.size(), MAX_CLOUDS)
	for i in range(MAX_CLOUDS):
		if i < n:
			var cloud: Dictionary = _clouds[i]
			var u := clampf(float(cloud["t"]) / float(cloud["duration"]), 0.0, 1.0)
			centers[i] = (cloud["start"] as Vector2).lerp(cloud["end"] as Vector2, u)
			radii[i] = float(cloud["radius"])
		else:
			centers[i] = Vector2(-99999.0, -99999.0)
			radii[i] = 0.01
	_mat.set_shader_parameter("cloud_count", n)
	_mat.set_shader_parameter("cloud_centers", centers)
	_mat.set_shader_parameter("cloud_radii", radii)
