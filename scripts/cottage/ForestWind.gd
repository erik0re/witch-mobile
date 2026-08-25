class_name ForestWind
extends Node2D
## Gentle rolling breeze (BL → TR). Invisible front drifts across the camera
## view in forest-local pixels; grass leans and on-screen trees tip.

const TRUNK_GROUP := &"forest_trunk"
const EDGE_CANOPY_GROUP := &"forest_edge_canopy"
## Travel direction: bottom-left → top-right (Y-down / 10 o'clock).
const WIND_DIR := Vector2(0.7071068, -0.7071068)
const WIND_PERP := Vector2(0.7071068, 0.7071068)
const EDGE_WIND_MULT := 0.75

@export_range(2.0, 90.0, 0.5) var gust_interval: float = 5.0
@export_range(0.0, 12.0, 0.5) var gust_interval_jitter: float = 1.5
## No gusts until this many seconds after the forest scene is ready.
@export_range(0.0, 60.0, 0.5) var startup_delay: float = 10.0
## How long the breeze takes to cross the view (slow roll).
@export_range(4.0, 28.0, 0.5) var gust_duration: float = 8.0
@export_range(20.0, 160.0, 1.0) var wind_band: float = 72.0
@export_range(8.0, 80.0, 1.0) var lane_half_width: float = 40.0
@export_range(0.0, 16.0, 0.1) var grass_wind_strength: float = 4.5
## Peak tip after the gust — keep subtle.
@export_range(0.2, 8.0, 0.05) var tree_wobble_deg: float = 1.15
## Full push → settle time (several decaying swings).
@export_range(2.0, 12.0, 0.1) var tree_wobble_seconds: float = 5.5
## Hard cap — each wobble is a multi-step tween; too many kills FPS.
@export_range(0, 64, 1) var max_tree_wobbles: int = 18

const WIND_SFX_PATH := "res://assets/audio/sfx/wind_trees.wav"
const WIND_AUDIO_SILENT_DB := -80.0
const WIND_AUDIO_PEAK_DB := -24.0
const WIND_AUDIO_INTERVAL := 60.0
const WIND_AUDIO_FADE_IN := 2.4
const WIND_AUDIO_FADE_OUT := 3.0

var _forest: Node2D
var _filler: ForestFillerGround
var _cooldown: float = 1.2
var _active: bool = false
var _progress: float = 0.0
var _gust_t: float = 0.0
var _along_min: float = 0.0
var _along_max: float = 1.0
var _across_min: float = 0.0
var _across_max: float = 1.0
var _lanes: PackedFloat32Array = PackedFloat32Array()
var _tree_hit: Dictionary = {}
## On-screen windable trunks gathered once per gust (not every frame).
var _candidates: Array[Node2D] = []
var _active_wobbles: int = 0
var _refreshed_mid_gust := false
var _wind_player: AudioStreamPlayer
var _wind_audio_timer := WIND_AUDIO_INTERVAL
var _wind_audio_tween: Tween


func configure(forest: Node2D) -> void:
	_forest = forest
	position = Vector2.ZERO
	z_index = 0
	z_as_relative = false
	y_sort_enabled = false
	_filler = forest.get_node_or_null("FillerGround") as ForestFillerGround if forest != null else null
	_cooldown = maxf(startup_delay, 0.0)
	_active = false
	_active_wobbles = 0
	_push_wind_idle()
	_wind_audio_timer = WIND_AUDIO_INTERVAL
	_ensure_wind_audio()
	set_process(true)


func _ensure_wind_audio() -> void:
	if _wind_player != null and is_instance_valid(_wind_player):
		return
	_wind_player = AudioStreamPlayer.new()
	_wind_player.name = "WindTrees"
	_wind_player.bus = &"Master"
	_wind_player.volume_db = WIND_AUDIO_SILENT_DB
	var stream := load(WIND_SFX_PATH)
	if stream != null:
		_wind_player.stream = stream
	add_child(_wind_player)


func _process_wind_audio(delta: float) -> void:
	_wind_audio_timer -= delta
	if _wind_audio_timer > 0.0:
		return
	_wind_audio_timer = WIND_AUDIO_INTERVAL
	_play_wind_ambience()


func _play_wind_ambience() -> void:
	_ensure_wind_audio()
	if _wind_player == null or _wind_player.stream == null:
		return
	if _wind_audio_tween != null and is_instance_valid(_wind_audio_tween):
		_wind_audio_tween.kill()
	_wind_player.volume_db = WIND_AUDIO_SILENT_DB
	_wind_player.play(0.0)
	var length := maxf(_wind_player.stream.get_length(), WIND_AUDIO_FADE_IN + WIND_AUDIO_FADE_OUT + 0.5)
	var hold := maxf(length - WIND_AUDIO_FADE_IN - WIND_AUDIO_FADE_OUT, 0.4)
	_wind_audio_tween = create_tween()
	_wind_audio_tween.set_parallel(false)
	_wind_audio_tween.tween_property(_wind_player, "volume_db", WIND_AUDIO_PEAK_DB, WIND_AUDIO_FADE_IN)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_wind_audio_tween.tween_interval(hold)
	_wind_audio_tween.tween_property(_wind_player, "volume_db", WIND_AUDIO_SILENT_DB, WIND_AUDIO_FADE_OUT)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_wind_audio_tween.tween_callback(func() -> void:
		if _wind_player != null and _wind_player.playing:
			_wind_player.stop()
	)


func _process(delta: float) -> void:
	if _forest == null or not is_instance_valid(_forest):
		return
	if _filler == null or not is_instance_valid(_filler):
		_filler = _forest.get_node_or_null("FillerGround") as ForestFillerGround
	if _active:
		_gust_t += delta
		_progress = clampf(_gust_t / maxf(gust_duration, 0.1), 0.0, 1.0)
		_push_wind_active()
		_update_tree_hits()
		if _progress >= 1.0:
			_end_gust()
	else:
		_cooldown -= delta
		if _cooldown <= 0.0:
			_start_gust()
	_process_wind_audio(delta)


func _start_gust() -> void:
	_active = true
	_gust_t = 0.0
	_progress = 0.0
	_refreshed_mid_gust = false
	_tree_hit.clear()
	_compute_view_axes()
	_build_lanes()
	_collect_candidates()
	_push_wind_active()


func _end_gust() -> void:
	_active = false
	_progress = 0.0
	_candidates.clear()
	_push_wind_idle()
	_cooldown = gust_interval + randf_range(-gust_interval_jitter, gust_interval_jitter)


func _collect_candidates() -> void:
	## Snapshot on-screen trunks / edge tops once. Avoids walking every forest child every frame.
	_candidates.clear()
	if _forest == null:
		return
	var bounds := _view_bounds_local().grow(120.0)
	## Outer edge ring sits further off-map than walkable trunks.
	var edge_bounds := bounds.grow(220.0)
	for child in _forest.get_children():
		if child is not Node2D:
			continue
		var node := child as Node2D
		if node.has_meta("ignore_wind") and bool(node.get_meta("ignore_wind")):
			continue
		if node.is_in_group(String(TRUNK_GROUP)):
			if bounds.has_point(node.position):
				_candidates.append(node)
		elif node.is_in_group(String(EDGE_CANOPY_GROUP)):
			if edge_bounds.has_point(node.position):
				_candidates.append(node)


func _compute_view_axes() -> void:
	var bounds := _view_bounds_local()
	_along_min = INF
	_along_max = -INF
	_across_min = INF
	_across_max = -INF
	var corners: Array[Vector2] = [
		bounds.position,
		bounds.position + Vector2(bounds.size.x, 0.0),
		bounds.position + Vector2(0.0, bounds.size.y),
		bounds.end,
	]
	for c in corners:
		var a := c.dot(WIND_DIR)
		var ac := c.dot(WIND_PERP)
		_along_min = minf(_along_min, a)
		_along_max = maxf(_along_max, a)
		_across_min = minf(_across_min, ac)
		_across_max = maxf(_across_max, ac)
	var pad := wind_band * 0.45
	_along_min -= pad
	_along_max += pad


func _view_bounds_local() -> Rect2:
	## MUST be forest-local pixels (same space as player.position / tree.position /
	## filler shader world_xy). Canvas inverse alone is global and breaks when the
	## forest hub scales the map.
	var cam := _find_camera()
	if cam != null and cam.is_inside_tree() and _forest != null and _forest.is_inside_tree():
		var vp := cam.get_viewport()
		if vp != null:
			var inv := vp.get_canvas_transform().affine_inverse()
			var screen := cam.get_viewport_rect().size
			var min_v := Vector2(INF, INF)
			var max_v := Vector2(-INF, -INF)
			var corners: Array[Vector2] = [
				Vector2(0.0, 0.0),
				Vector2(screen.x, 0.0),
				Vector2(0.0, screen.y),
				screen,
			]
			for c in corners:
				var global_pt := inv * c
				var local_pt := _forest.to_local(global_pt)
				min_v.x = minf(min_v.x, local_pt.x)
				min_v.y = minf(min_v.y, local_pt.y)
				max_v.x = maxf(max_v.x, local_pt.x)
				max_v.y = maxf(max_v.y, local_pt.y)
			return Rect2(min_v, max_v - min_v)
	## Fallback: pad around the player in local space.
	if _forest != null:
		var player := _forest.get_node_or_null("Player") as Node2D
		if player != null:
			return Rect2(player.position - Vector2(200.0, 360.0), Vector2(400.0, 720.0))
	return Rect2(Vector2.ZERO, Vector2(390.0, 844.0))


func _find_camera() -> Camera2D:
	if _forest == null:
		return null
	var player := _forest.get_node_or_null("Player") as Node2D
	if player != null:
		var cam := player.get_node_or_null("Camera2D") as Camera2D
		if cam != null:
			return cam
	return _forest.get_viewport().get_camera_2d() if _forest.get_viewport() != null else null


func _build_lanes() -> void:
	_lanes = PackedFloat32Array()
	var span := maxf(_across_max - _across_min, 1.0)
	var count := mini(5, maxi(3, int(round(span / (lane_half_width * 2.2)))))
	for i in count:
		var t := (float(i) + 0.5) / float(count)
		_lanes.append(lerpf(_across_min, _across_max, t))


func _push_wind_idle() -> void:
	if _filler == null:
		return
	_filler.set_wind_state(
		0.0,
		WIND_DIR,
		0.0,
		wind_band,
		0.0,
		Vector4(-99999, -99999, -99999, -99999),
		lane_half_width,
	)


func _push_wind_active() -> void:
	var envelope := 1.0
	if _progress < 0.1:
		envelope = _progress / 0.1
	elif _progress > 0.82:
		envelope = 1.0 - (_progress - 0.82) / 0.18
	envelope = clampf(envelope, 0.0, 1.0)
	if _filler == null:
		return
	var front := lerpf(_along_min, _along_max, _progress)
	var lanes := Vector4(-99999, -99999, -99999, -99999)
	if _lanes.size() > 0:
		lanes.x = _lanes[0]
	if _lanes.size() > 1:
		lanes.y = _lanes[1]
	if _lanes.size() > 2:
		lanes.z = _lanes[2]
	if _lanes.size() > 3:
		lanes.w = _lanes[3]
	_filler.set_wind_state(
		envelope,
		WIND_DIR,
		front,
		wind_band,
		grass_wind_strength,
		lanes,
		lane_half_width,
	)


func _update_tree_hits() -> void:
	if _progress < 0.02 or _progress > 0.98:
		return
	if _active_wobbles >= max_tree_wobbles:
		return
	## Mid-gust refresh so trees that streamed in after the gust started can tip.
	if not _refreshed_mid_gust and _progress > 0.4:
		_refreshed_mid_gust = true
		_collect_candidates()
	var front := lerpf(_along_min, _along_max, _progress)
	for tree in _candidates:
		if _active_wobbles >= max_tree_wobbles:
			return
		if tree == null or not is_instance_valid(tree):
			continue
		var id := tree.get_instance_id()
		if _tree_hit.has(id):
			continue
		var along := tree.position.dot(WIND_DIR)
		if absf(along - front) > wind_band * 0.9:
			continue
		_tree_hit[id] = true
		_play_tree_breeze(tree)


func _play_tree_breeze(tree: Node2D) -> void:
	## Gust push, then several slowing swings that decay to rest.
	if _active_wobbles >= max_tree_wobbles:
		return
	_active_wobbles += 1
	## Decor stumps tip attachments only — stump base stays planted.
	if tree.has_method("play_wind_breeze"):
		tree.call(
			"play_wind_breeze",
			tree_wobble_deg * 0.7,
			tree_wobble_seconds,
			Callable(self, "_on_wobble_finished"),
		)
		return
	var is_edge := tree.is_in_group(String(EDGE_CANOPY_GROUP))
	var base_rot := tree.rotation
	var strength := EDGE_WIND_MULT if is_edge else 1.0
	var amp := deg_to_rad(tree_wobble_deg) * strength * randf_range(0.85, 1.1)
	var total := tree_wobble_seconds
	## Fractions of total time — early swing is the wind push; later ones stretch out.
	var beats: Array[Dictionary] = [
		{"to": amp, "t": 0.12},
		{"to": -amp * 0.72, "t": 0.16},
		{"to": amp * 0.48, "t": 0.18},
		{"to": -amp * 0.28, "t": 0.20},
		{"to": amp * 0.12, "t": 0.18},
		{"to": 0.0, "t": 0.16},
	]
	## Border tops keep the same initial push, then settle twice as long.
	var settle_mult := 2.0 if is_edge else 1.0
	var tw := create_tween()
	tw.set_parallel(false)
	for i in range(beats.size()):
		var beat: Dictionary = beats[i]
		var target := base_rot + float(beat["to"])
		var dur := total * float(beat["t"])
		if i > 0:
			dur *= settle_mult
		tw.tween_property(tree, "rotation", target, dur)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.finished.connect(_on_wobble_finished, CONNECT_ONE_SHOT)


func _on_wobble_finished() -> void:
	_active_wobbles = maxi(0, _active_wobbles - 1)
