class_name WitchyWingsTerrain
extends Node2D

## Tiny Wings–style hills (Feronato / Kodeco best practice):
## 1) Generate hill key points (random width/height, alternating up/down).
## 2) Cosine-interpolate between key points for smooth ridges.
## 3) Slice the curve into short SOLID convex planks for CharacterBody2D.
## 4) Spawn ahead / prune behind so only a local physics window exists.

signal extended(new_end_x: float)

const BASE_Y := 420.0
const SLICE_WIDTH := 12.0
const SLICE_THICKNESS := 640.0
## Overlap neighboring planks so fast orbs can't slip through seams.
const PLANK_OVERLAP := 2.5
const PRUNE_BEHIND := 1800.0
const MAX_LIVE_SLICES := 360

## Key-point spacing (pixels) — Kodeco-style ranges.
const MIN_HILL_WIDTH := 300.0
const RANGE_HILL_WIDTH := 300.0
## Taller hills + wider random spread (steepness still scales these).
const MIN_HILL_HEIGHT := 400.0
const RANGE_HILL_HEIGHT := 100.0
const MAX_HILL_HEIGHT := 600.0
## Hill run must be at least this fraction of its rise (no skinny tall spikes).
const MIN_WIDTH_TO_HEIGHT := 0.7
const PAD_TOP := 24.0
const PAD_BOTTOM := 24.0

const HILL_FILL := Color(0.28, 0.55, 0.32, 1.0)
const HILL_TOP := Color(0.42, 0.72, 0.38, 1.0)

var hill_steepness := 0.0
var _rng := RandomNumberGenerator.new()
var _visual_floor_y := 900.0
var _end_x := 0.0
## Alternating climb/descend for the next key point.
var _hill_sign := -1.0

var _keypoints: Array[Vector2] = []
var _surface: PackedVector2Array = PackedVector2Array()
var _body: StaticBody2D
var _slice_shapes: Array[CollisionShape2D] = []
var _slice_start_x: PackedFloat32Array = PackedFloat32Array()
var _visual: Polygon2D
var _top_line: Line2D


func _ready() -> void:
	_rng.randomize()
	_body = StaticBody2D.new()
	_body.name = "HillBody"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	_visual = Polygon2D.new()
	_visual.color = HILL_FILL
	_visual.z_index = -1
	add_child(_visual)
	_top_line = Line2D.new()
	_top_line.width = 4.0
	_top_line.default_color = HILL_TOP
	_top_line.z_index = 0
	add_child(_top_line)


func set_hill_steepness(value: float) -> void:
	# Affects newly generated hills only (already-built terrain stays).
	hill_steepness = clampf(value, 0.0, 1.5)


## Build terrain from -left_pad through initial_width so the start camera
## has hills filling the left edge (not empty sky).
func reset_and_build(initial_width: float = 2000.0, left_pad: float = 1400.0) -> void:
	_clear_all_slices()
	_keypoints.clear()
	_surface = PackedVector2Array()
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
	# Rebuild planks so PhysicsServer gets fresh shapes (in-place edits are unreliable).
	_rebuild_all_collision_from_surface()
	_rebuild_visual_only()


func sync_visual_floor(floor_y: float) -> void:
	_visual_floor_y = floor_y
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
## interpolate: y = mix(a, b, (1 - cos(pi * t)) * 0.5)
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
	if _visual == null or _surface.size() < 2:
		return
	_top_line.points = _surface
	var floor_y := maxf(_visual_floor_y, _max_surface_y() + 8.0)
	var poly := PackedVector2Array()
	for p in _surface:
		poly.append(p)
	poly.append(Vector2(_surface[_surface.size() - 1].x, floor_y))
	poly.append(Vector2(_surface[0].x, floor_y))
	_visual.polygon = poly


func _max_surface_y() -> float:
	var max_y := BASE_Y
	for p in _surface:
		max_y = maxf(max_y, p.y)
	return max_y
