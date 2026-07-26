class_name WitchyWingsTerrain
extends Node2D

## Tiny Wings–style hills (Feronato / Kodeco best practice):
## 1) Generate hill key points (random width/height, alternating up/down).
## 2) Cosine-interpolate between key points for smooth ridges.
## 3) Slice the curve into short SOLID convex planks for CharacterBody2D.
## 4) Spawn ahead / prune behind so only a local physics window exists.

signal extended(new_end_x: float)

enum HillFillMode {
	PER_HILL_STRETCH, ## 0
	DIAGONAL_TALL_BLEND, ## 1 — stretched V for zoomed-out blend
	DIAGONAL_WIDE_SOFT, ## 2 — wide slant + soft tall V
	DIAGONAL_DRIFT, ## 3 — original diagonal drift
	DIAGONAL_COMPACT, ## 4 — less stretch
	DIAGONAL_PEAK_LIGHT_INV, ## 5 — peak light with light/dark swapped
}

const HILL_FILL_LABELS: Array[String] = [
	"1. Per-hill stretch",
	"2. Diagonal tall blend",
	"3. Diagonal wide + soft",
	"4. Diagonal drift",
	"5. Diagonal compact",
	"6. Diagonal peak light inverted",
]

const BASE_Y := 420.0
const SLICE_WIDTH := 12.0
const SLICE_THICKNESS := 640.0
## Overlap neighboring planks so fast orbs can't slip through seams.
const PLANK_OVERLAP := 2.5
const PRUNE_BEHIND := 1800.0
const MAX_LIVE_SLICES := 360

## Key-point spacing (pixels) — Kodeco-style ranges.
const MIN_HILL_WIDTH := 500.0
const RANGE_HILL_WIDTH := 500.0
## Taller hills + wider random spread (steepness still scales these).
const MIN_HILL_HEIGHT := 500.0
const RANGE_HILL_HEIGHT := 500.0
const MAX_HILL_HEIGHT := 5000.0
## Hill run must be at least this fraction of its rise (no skinny tall spikes).
const MIN_WIDTH_TO_HEIGHT := 1.5
const PAD_TOP := 24.0
const PAD_BOTTOM := 24.0

const HILL_TEXTURE_PATH := "res://assets/witchy_wings/hill_texture.png"
const CLOUD_HILL_TEXTURE_PATH := "res://assets/witchy_wings/cloud_hill_texture.png"
const CLOUD_HILL_SHADOW_TEXTURE_PATH := "res://assets/witchy_wings/cloud_hill_texture_noborder.png"
const HILL_SHADER_PATH := "res://shaders/witchy_wings_hill_fill.gdshader"
## Cloud band thickness between ride surface and underside wave.
## World tile size scales with this so the texture grows in proportion.
const CLOUD_BAND_BASE := 1000.0
const CLOUD_BAND_AMP := 28.0
const CLOUD_BAND_WAVELENGTH := 1200.0
## Soften the fill so sky peeks through the cloud path.
const CLOUD_BAND_ALPHA := 0.65
## Duplicate ribbon offset (left / down) for a soft depth pass.
const CLOUD_SHADOW_OFFSET := Vector2(-800.0, -50.0)
const CLOUD_SHADOW_ALPHA := 0.45
const CLOUD_SHADOW_BOB_AMP := 20.0
const CLOUD_SHADOW_BOB_SPEED := 1.6
## Overlap neighboring segment polys so joints don't draw a hairline seam.
const CLOUD_BAND_SEAM_OVERLAP := 3.0

var hill_steepness := 0.0
var hill_fill_mode: int = HillFillMode.PER_HILL_STRETCH
## When on: ride a textured cloud band over the sky (no solid green fill).
var cloud_ride_layer := false
var _rng := RandomNumberGenerator.new()
var _visual_floor_y := 900.0
var _end_x := 0.0
## Keeps cloud UV / underside wave continuous across world recenters.
var _visual_x_bias := 0.0
## Alternating climb/descend for the next key point.
var _hill_sign := -1.0
var _hill_texture: Texture2D
var _cloud_hill_texture: Texture2D
var _cloud_hill_shadow_texture: Texture2D
var _hill_shader: Shader

var _keypoints: Array[Vector2] = []
var _surface: PackedVector2Array = PackedVector2Array()
var _body: StaticBody2D
var _slice_shapes: Array[CollisionShape2D] = []
var _slice_start_x: PackedFloat32Array = PackedFloat32Array()
## Ride-layer polygons (cloud band or green fill on the playable surface).
var _hill_visuals: Array[Polygon2D] = []
## Soft duplicated cloud ribbon behind the ride band.
var _cloud_shadow_root: Node2D
var _cloud_shadow_visuals: Array[Polygon2D] = []
var _cloud_shadow_bob_t := 0.0
## Shader modes (legacy): one world-space fill polygon.
var _shader_fill: Polygon2D


func _ready() -> void:
	_rng.randomize()
	_hill_texture = load(HILL_TEXTURE_PATH) as Texture2D
	_hill_shader = load(HILL_SHADER_PATH) as Shader
	_cloud_hill_texture = load(CLOUD_HILL_TEXTURE_PATH) as Texture2D
	_cloud_hill_shadow_texture = load(CLOUD_HILL_SHADOW_TEXTURE_PATH) as Texture2D
	if _cloud_hill_shadow_texture == null:
		_cloud_hill_shadow_texture = _cloud_hill_texture
	_cloud_shadow_root = Node2D.new()
	_cloud_shadow_root.name = "CloudRibbonShadow"
	_cloud_shadow_root.z_index = -2
	_cloud_shadow_root.position = CLOUD_SHADOW_OFFSET
	add_child(_cloud_shadow_root)
	_body = StaticBody2D.new()
	_body.name = "HillBody"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)


func _process(delta: float) -> void:
	if _cloud_shadow_root == null or not cloud_ride_layer:
		return
	_cloud_shadow_bob_t += delta * CLOUD_SHADOW_BOB_SPEED
	_cloud_shadow_root.position = CLOUD_SHADOW_OFFSET + Vector2(
		0.0, sin(_cloud_shadow_bob_t) * CLOUD_SHADOW_BOB_AMP
	)


func set_hill_steepness(value: float) -> void:
	# Affects newly generated hills only (already-built terrain stays).
	hill_steepness = clampf(value, 0.0, 1.5)


func set_hill_fill_mode(mode: int) -> void:
	hill_fill_mode = clampi(mode, 0, HILL_FILL_LABELS.size() - 1)
	_rebuild_visual_only()


func set_cloud_ride_layer(enabled: bool) -> void:
	cloud_ride_layer = enabled
	_rebuild_visual_only()


## Build terrain from -left_pad through initial_width so the start camera
## has hills filling the left edge (not empty sky).
func reset_and_build(initial_width: float = 2000.0, left_pad: float = 1400.0) -> void:
	_clear_all_slices()
	_clear_hill_visuals()
	_keypoints.clear()
	_surface = PackedVector2Array()
	_visual_x_bias = 0.0
	var start_x := -maxf(left_pad, 0.0)
	_end_x = start_x
	_hill_sign = -1.0
	_keypoints.append(Vector2(start_x, BASE_Y))
	_surface.append(Vector2(start_x, BASE_Y))
	_extend_to(maxf(initial_width, 800.0))


## Level helper: grow ahead of the camera and drop old geometry.
func sync_to_view(camera_x: float, view_half_width: float = 800.0) -> void:
	ensure_ahead(camera_x + view_half_width, 1200.0)
	prune_behind(camera_x - PRUNE_BEHIND)


func ensure_ahead(camera_right: float, buffer: float = 1200.0) -> void:
	if camera_right + buffer > _end_x:
		_extend_to(camera_right + buffer + 800.0)


func prune_behind(keep_left_x: float) -> void:
	if _surface.size() < 4 or _slice_shapes.is_empty():
		return
	var remove_count := 0
	while remove_count < _slice_start_x.size() and _slice_start_x[remove_count] < keep_left_x:
		remove_count += 1
	remove_count = mini(remove_count, maxi(0, _slice_shapes.size() - 2))
	if remove_count <= 0:
		return

	for i in range(remove_count):
		var cs := _slice_shapes[i]
		if is_instance_valid(cs):
			cs.queue_free()
	var kept_shapes: Array[CollisionShape2D] = []
	for i in range(remove_count, _slice_shapes.size()):
		kept_shapes.append(_slice_shapes[i])
	_slice_shapes = kept_shapes
	var new_starts := PackedFloat32Array()
	for i in range(remove_count, _slice_start_x.size()):
		new_starts.append(_slice_start_x[i])
	_slice_start_x = new_starts

	var point_cut := mini(remove_count, _surface.size() - 2)
	if point_cut > 0:
		var trimmed := PackedVector2Array()
		for i in range(point_cut, _surface.size()):
			trimmed.append(_surface[i])
		_surface = trimmed

	# Drop keypoints fully left of the window (keep one seam point).
	while _keypoints.size() > 2 and _keypoints[1].x < keep_left_x:
		_keypoints.remove_at(0)

	_rebuild_visual_only()


func shift_world_x(dx: float) -> void:
	if is_zero_approx(dx):
		return
	for i in range(_keypoints.size()):
		_keypoints[i].x += dx
	for i in range(_surface.size()):
		_surface[i].x += dx
	_end_x += dx
	for i in range(_slice_start_x.size()):
		_slice_start_x[i] += dx
	# Preserve cloud UVs / underside phase: visual_x = world_x + bias stays constant.
	_visual_x_bias -= dx
	# Rebuild planks so PhysicsServer gets fresh shapes (in-place edits are unreliable).
	_rebuild_all_collision_from_surface()
	_rebuild_visual_only()


func sync_visual_floor(floor_y: float) -> void:
	if absf(floor_y - _visual_floor_y) < 1.0 and not _hill_visuals.is_empty():
		return
	_visual_floor_y = floor_y
	# Cloud band fills ignore the screen floor — skip rebuilds that cause hitching.
	if cloud_ride_layer:
		return
	_rebuild_visual_only()


func get_end_x() -> float:
	return _end_x


func get_segment_count() -> int:
	return maxi(0, _keypoints.size() - 1)


func get_live_slice_count() -> int:
	return _slice_shapes.size()


func sample_surface_y(x: float) -> float:
	if _surface.size() < 2:
		return BASE_Y
	if x <= _surface[0].x:
		return _surface[0].y
	if x >= _surface[_surface.size() - 1].x:
		return _surface[_surface.size() - 1].y
	for i in range(_surface.size() - 1):
		var a := _surface[i]
		var b := _surface[i + 1]
		if x >= a.x and x <= b.x:
			var t := inverse_lerp(a.x, b.x, x)
			return lerpf(a.y, b.y, t)
	return BASE_Y


func _extend_to(target_end_x: float) -> void:
	while _end_x < target_end_x:
		_append_hill()
	_rebuild_visual_only()
	extended.emit(_end_x)


## One hill = one new key point + cosine-sliced surface between previous and new.
func _append_hill() -> void:
	var prev: Vector2 = _keypoints[_keypoints.size() - 1]
	var width := MIN_HILL_WIDTH + _rng.randf() * RANGE_HILL_WIDTH
	# Steepness scales vertical change; 0 => almost flat.
	var height_span := (MIN_HILL_HEIGHT + _rng.randf() * RANGE_HILL_HEIGHT) * hill_steepness
	height_span = minf(height_span, MAX_HILL_HEIGHT * hill_steepness)
	var next_y := prev.y + _hill_sign * height_span
	next_y = clampf(next_y, PAD_TOP, BASE_Y + MAX_HILL_HEIGHT)
	# If clamp killed the move (rare), flip and retry once.
	if is_equal_approx(next_y, prev.y) and hill_steepness > 0.05:
		_hill_sign *= -1.0
		next_y = clampf(prev.y + _hill_sign * height_span, PAD_TOP, BASE_Y + MAX_HILL_HEIGHT)
	# Keep random size mix, but never let width fall below half the actual rise.
	var actual_height := absf(next_y - prev.y)
	width = maxf(width, actual_height * MIN_WIDTH_TO_HEIGHT)
	var next := Vector2(prev.x + width, next_y)
	_keypoints.append(next)
	_hill_sign *= -1.0
	_slice_hill(prev, next)


## Cosine interpolation between key points, then solid planks per slice.
func _slice_hill(from_pt: Vector2, to_pt: Vector2) -> void:
	var width := to_pt.x - from_pt.x
	var slices := maxi(2, int(ceil(width / SLICE_WIDTH)))
	for i in range(1, slices + 1):
		var t := float(i) / float(slices)
		var x := lerpf(from_pt.x, to_pt.x, t)
		var y := _cosine_interpolate(from_pt.y, to_pt.y, t)
		var a: Vector2 = _surface[_surface.size() - 1]
		var b := Vector2(x, y)
		_surface.append(b)
		_add_slice_plank(a, b)
	_end_x = to_pt.x


static func _cosine_interpolate(v_from: float, v_to: float, t: float) -> float:
	var smooth := (1.0 - cos(t * PI)) * 0.5
	return lerpf(v_from, v_to, smooth)


func _add_slice_plank(a: Vector2, b: Vector2) -> void:
	if _slice_shapes.size() >= MAX_LIVE_SLICES:
		return
	# Widen slightly so adjacent planks overlap and seal micro-gaps.
	var left := Vector2(a.x - PLANK_OVERLAP, a.y)
	var right := Vector2(b.x + PLANK_OVERLAP, b.y)
	var shape := ConvexPolygonShape2D.new()
	shape.points = PackedVector2Array([
		left,
		right,
		Vector2(right.x, right.y + SLICE_THICKNESS),
		Vector2(left.x, left.y + SLICE_THICKNESS),
	])
	var cs := CollisionShape2D.new()
	cs.shape = shape
	_body.add_child(cs)
	_slice_shapes.append(cs)
	_slice_start_x.append(a.x)


func _rebuild_all_collision_from_surface() -> void:
	_clear_all_slices()
	for i in range(_surface.size() - 1):
		_add_slice_plank(_surface[i], _surface[i + 1])


func _clear_all_slices() -> void:
	for cs in _slice_shapes:
		if is_instance_valid(cs):
			cs.queue_free()
	_slice_shapes.clear()
	_slice_start_x = PackedFloat32Array()


func _rebuild_visual_only() -> void:
	if _surface.size() < 2:
		_clear_hill_visuals()
		return
	_hide_shader_fill()
	_rebuild_uv_fill_visuals()


func _rebuild_uv_fill_visuals() -> void:
	if _keypoints.size() < 2 or _surface.size() < 2:
		_clear_uv_fill_visuals()
		return
	var params := _fill_params()
	var floor_y := maxf(_visual_floor_y, _max_surface_y() + 8.0)

	if cloud_ride_layer:
		if _cloud_hill_texture == null:
			_clear_uv_fill_visuals()
			return
		# Main ribbon + soft duplicate behind (offset / bobbing).
		var used := _fill_cloud_band_polys(
			_hill_visuals, _cloud_hill_texture, 0, self, Color(1.0, 1.0, 1.0, CLOUD_BAND_ALPHA)
		)
		_hide_unused_polys(_hill_visuals, used)
		if _cloud_shadow_root != null:
			_cloud_shadow_root.visible = true
			var shadow_tex: Texture2D = _cloud_hill_shadow_texture if _cloud_hill_shadow_texture != null else _cloud_hill_texture
			var shadow_used := _fill_cloud_band_polys(
				_cloud_shadow_visuals,
				shadow_tex,
				0,
				_cloud_shadow_root,
				Color(1.0, 1.0, 1.0, CLOUD_SHADOW_ALPHA)
			)
			_hide_unused_polys(_cloud_shadow_visuals, shadow_used)
		return

	if _cloud_shadow_root != null:
		_cloud_shadow_root.visible = false
	if _hill_texture == null:
		_clear_uv_fill_visuals()
		return
	var used_solid := _fill_layer_polys(_hill_visuals, _hill_texture, 0.0, floor_y, params, -1)
	_hide_unused_polys(_hill_visuals, used_solid)


## Underside of the cloud band: second oscillating wave below the ride surface.
func _cloud_underside_y(x: float, surface_y: float) -> float:
	var vx := _visual_x(x)
	var wave := sin(vx * (TAU / CLOUD_BAND_WAVELENGTH)) * CLOUD_BAND_AMP
	wave += sin(vx * (TAU / (CLOUD_BAND_WAVELENGTH * 1.7)) + 1.3) * (CLOUD_BAND_AMP * 0.35)
	return surface_y + CLOUD_BAND_BASE + wave


func _visual_x(world_x: float) -> float:
	return world_x + _visual_x_bias


## Alternate horizontal mirrors per tile so joins are edge-to-matching-edge.
func _cloud_band_u(world_x: float, world_tile_w: float, tex_w: float) -> float:
	var cell_f := _visual_x(world_x) / maxf(world_tile_w, 1.0)
	var cell := int(floorf(cell_f))
	var frac := cell_f - float(cell)
	if posmod(cell, 2) == 1:
		frac = 1.0 - frac
	return frac * tex_w


## Insert verts on tile boundaries so UV mirroring doesn't interpolate across flips.
func _insert_cloud_tile_seams(pts: PackedVector2Array, world_tile_w: float) -> PackedVector2Array:
	if pts.size() < 2 or world_tile_w <= 1.0:
		return pts
	var out := PackedVector2Array()
	out.append(pts[0])
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var va := _visual_x(a.x) / world_tile_w
		var vb := _visual_x(b.x) / world_tile_w
		var cell_min := mini(int(floorf(va)), int(floorf(vb)))
		var cell_max := maxi(int(floorf(va)), int(floorf(vb)))
		for cell in range(cell_min + 1, cell_max + 1):
			var seam_x := float(cell) * world_tile_w - _visual_x_bias
			if seam_x > minf(a.x, b.x) + 0.02 and seam_x < maxf(a.x, b.x) - 0.02:
				var t := inverse_lerp(a.x, b.x, seam_x)
				out.append(Vector2(seam_x, lerpf(a.y, b.y, t)))
		out.append(b)
	return out


func _fill_cloud_band_polys(
	bucket: Array[Polygon2D],
	texture: Texture2D,
	z_index: int,
	parent: Node,
	modulate: Color
) -> int:
	var tex_w := float(texture.get_width())
	var tex_h := float(texture.get_height())
	# Tile so world band height ≈ one texture height — thicker band scales art up with it.
	var world_tile_w := CLOUD_BAND_BASE * (tex_w / maxf(tex_h, 1.0))
	var seg_index := 0
	for seg in range(_keypoints.size() - 1):
		var x0: float = _keypoints[seg].x
		var x1: float = _keypoints[seg + 1].x
		if x1 - x0 < 1.0:
			continue
		var seg_pts := PackedVector2Array()
		for p in _surface:
			if p.x >= x0 - CLOUD_BAND_SEAM_OVERLAP and p.x <= x1 + CLOUD_BAND_SEAM_OVERLAP:
				seg_pts.append(p)
		if seg_pts.size() < 2:
			continue
		seg_pts = _insert_cloud_tile_seams(seg_pts, world_tile_w)
		var poly := PackedVector2Array()
		var uvs := PackedVector2Array()
		# Top edge: ride surface (left → right) — texture V = 0 (soft rim in the art).
		for p in seg_pts:
			poly.append(p)
			uvs.append(Vector2(_cloud_band_u(p.x, world_tile_w, tex_w), 0.0))
		# Bottom edge: underside (right → left) — texture V = full height.
		for i in range(seg_pts.size() - 1, -1, -1):
			var p: Vector2 = seg_pts[i]
			var bottom_y := _cloud_underside_y(p.x, p.y)
			poly.append(Vector2(p.x, bottom_y))
			uvs.append(Vector2(_cloud_band_u(p.x, world_tile_w, tex_w), tex_h))
		var vis := _poly_at(bucket, seg_index, texture, parent)
		vis.material = null
		vis.texture = texture
		vis.color = modulate
		vis.z_index = z_index
		vis.polygon = poly
		vis.uv = uvs
		vis.visible = true
		seg_index += 1
	return seg_index


func _fill_layer_polys(
	bucket: Array[Polygon2D],
	texture: Texture2D,
	y_offset: float,
	floor_y: float,
	params: Dictionary,
	z_index: int
) -> int:
	var tex_w := float(texture.get_width())
	var tex_h := float(texture.get_height())
	var aspect := tex_h / maxf(tex_w, 1.0)
	var seg_index := 0
	for seg in range(_keypoints.size() - 1):
		var x0: float = _keypoints[seg].x
		var x1: float = _keypoints[seg + 1].x
		var y0: float = _keypoints[seg].y
		var y1: float = _keypoints[seg + 1].y
		if x1 - x0 < 1.0:
			continue
		var seg_pts := PackedVector2Array()
		for p in _surface:
			if p.x >= x0 - 0.05 and p.x <= x1 + 0.05:
				seg_pts.append(Vector2(p.x, p.y + y_offset))
		if seg_pts.size() < 2:
			continue
		# Climbing = valley → peak (smaller Y is higher). Texture is light→dark left→right.
		var climbing := y1 < y0
		var world_tex_h := (x1 - x0) * aspect * float(params["height_scale"])
		var poly := PackedVector2Array()
		var uvs := PackedVector2Array()
		for p in seg_pts:
			var t := inverse_lerp(x0, x1, p.x)
			var u01 := _segment_u01(t, climbing, params)
			var v := _mode_v(0.0, world_tex_h, tex_h, params)
			poly.append(p)
			uvs.append(Vector2(_mode_u(u01, 0.0, tex_w, params), v))
		var right: Vector2 = seg_pts[seg_pts.size() - 1]
		var left: Vector2 = seg_pts[0]
		var depth_right := maxf(floor_y - right.y, 0.0)
		var depth_left := maxf(floor_y - left.y, 0.0)
		var v_right := _mode_v(depth_right, world_tex_h, tex_h, params)
		var v_left := _mode_v(depth_left, world_tex_h, tex_h, params)
		var u_right := _segment_u01(1.0, climbing, params)
		var u_left := _segment_u01(0.0, climbing, params)
		poly.append(Vector2(right.x, floor_y))
		uvs.append(Vector2(_mode_u(u_right, v_right / maxf(tex_h, 1.0), tex_w, params), v_right))
		poly.append(Vector2(left.x, floor_y))
		uvs.append(Vector2(_mode_u(u_left, v_left / maxf(tex_h, 1.0), tex_w, params), v_left))
		var vis := _poly_at(bucket, seg_index, texture)
		vis.material = null
		vis.texture = texture
		vis.color = Color.WHITE
		vis.z_index = z_index
		vis.polygon = poly
		vis.uv = uvs
		vis.visible = true
		seg_index += 1
	return seg_index


func _hide_unused_polys(bucket: Array[Polygon2D], used: int) -> void:
	for i in range(used, bucket.size()):
		bucket[i].visible = false


## Texture is light on the left (u=0) and dark on the right (u=1).
## Map each slope so light meets at peaks and dark meets at valleys:
##   peak → valley : light → dark (u = t)
##   valley → peak : dark → light (u = 1 - t)
static func _peak_aligned_u(t: float, climbing: bool) -> float:
	return (1.0 - t) if climbing else t


## invert_u flips peak/valley sides so diagonal shear puts light wedges under peaks
## instead of valleys (surface ridge colors swap with it).
static func _segment_u01(t: float, climbing: bool, params: Dictionary) -> float:
	var u := _peak_aligned_u(t, climbing)
	if bool(params.get("invert_u", false)):
		return 1.0 - u
	return u


func _fill_params() -> Dictionary:
	# height_scale: larger = taller texture stretch → softer top-to-bottom when zoomed out
	# shear: how much depth pushes U (diagonal)
	# v_scale: multiplies mapped V before texels
	# v_power: <1 eases depth (more blend near surface), >1 packs near surface
	# mirror_v: ping-pong V so deep repeats join more cleanly
	# invert_u: flip peak/valley U so light depth triangles sit under peaks
	# flip_u: swap light/dark after mapping (texture U mirrored)
	match hill_fill_mode:
		HillFillMode.PER_HILL_STRETCH:
			return {"height_scale": 1.0, "shear": 0.0, "v_scale": 1.0, "v_power": 1.0, "mirror_v": false, "invert_u": false, "flip_u": false}
		HillFillMode.DIAGONAL_TALL_BLEND:
			return {"height_scale": 3.2, "shear": 0.18, "v_scale": 0.4, "v_power": 0.7, "mirror_v": false, "invert_u": false, "flip_u": false}
		HillFillMode.DIAGONAL_WIDE_SOFT:
			return {"height_scale": 2.8, "shear": 0.3, "v_scale": 0.42, "v_power": 0.65, "mirror_v": false, "invert_u": false, "flip_u": false}
		HillFillMode.DIAGONAL_DRIFT:
			return {"height_scale": 1.0, "shear": 0.25, "v_scale": 0.5, "v_power": 1.0, "mirror_v": false, "invert_u": false, "flip_u": false}
		HillFillMode.DIAGONAL_COMPACT:
			return {"height_scale": 0.7, "shear": 0.2, "v_scale": 0.85, "v_power": 1.0, "mirror_v": false, "invert_u": false, "flip_u": false}
		_:
			# Diagonal peak light inverted.
			return {"height_scale": 2.2, "shear": 0.18, "v_scale": 0.55, "v_power": 0.8, "mirror_v": false, "invert_u": true, "flip_u": true}


func _mode_u(u01: float, v01: float, tex_w: float, params: Dictionary) -> float:
	var shear: float = params["shear"]
	var u := u01 + v01 * shear
	if bool(params.get("flip_u", false)):
		u = 1.0 - u
	return u * tex_w


func _mode_v(depth_world: float, world_tex_h: float, tex_h: float, params: Dictionary) -> float:
	var t := depth_world / maxf(world_tex_h, 1.0)
	t = maxf(t, 0.0)
	var power: float = maxf(float(params["v_power"]), 0.05)
	t = pow(t, power)
	t *= float(params["v_scale"])
	if params["mirror_v"]:
		# Ping-pong so successive vertical tiles meet without a hard seam.
		var cell := floorf(t)
		var frac := t - cell
		if int(cell) % 2 == 1:
			frac = 1.0 - frac
		t = cell + frac
	return t * tex_h


func _world_tex_height_for_segment(seg_width: float, aspect: float) -> float:
	var params := _fill_params()
	return seg_width * aspect * float(params["height_scale"])


func _avg_surface_y() -> float:
	if _surface.is_empty():
		return BASE_Y
	var sum := 0.0
	for p in _surface:
		sum += p.y
	return sum / float(_surface.size())


func _poly_at(bucket: Array[Polygon2D], index: int, texture: Texture2D, parent: Node = null) -> Polygon2D:
	while bucket.size() <= index:
		var vis := Polygon2D.new()
		vis.z_index = -1
		vis.texture = texture
		vis.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		vis.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		vis.color = Color.WHITE
		if parent != null:
			parent.add_child(vis)
		else:
			add_child(vis)
		bucket.append(vis)
	return bucket[index]


func _update_visual_floors() -> void:
	# Floor changes affect ridge-band / V mapping — rebuild fills.
	_rebuild_uv_fill_visuals()


func _hide_shader_fill() -> void:
	if _shader_fill != null:
		_shader_fill.visible = false


func _hide_uv_fill_visuals() -> void:
	for vis in _hill_visuals:
		vis.visible = false
	for vis in _cloud_shadow_visuals:
		vis.visible = false


func _clear_uv_fill_visuals() -> void:
	for vis in _hill_visuals:
		if is_instance_valid(vis):
			vis.queue_free()
	_hill_visuals.clear()
	for vis in _cloud_shadow_visuals:
		if is_instance_valid(vis):
			vis.queue_free()
	_cloud_shadow_visuals.clear()


func _clear_hill_visuals() -> void:
	_clear_uv_fill_visuals()
	if _shader_fill != null and is_instance_valid(_shader_fill):
		_shader_fill.queue_free()
	_shader_fill = null


func _max_surface_y() -> float:
	var max_y := BASE_Y
	for p in _surface:
		max_y = maxf(max_y, p.y)
	return max_y
