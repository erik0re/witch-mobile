extends Control

const _UI := preload("res://scripts/ui/MiniGameUi.gd")
const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")

const DESIGN_WIDTH := 390.0
const DESIGN_HEIGHT := 640.0
const PLAYER_START_X := 90.0
## Lower = more zoomed out. Camera stays locked on the player.
const CAMERA_ZOOM := 0.56
## Waiting at the start: 2.25× normal play zoom (50% tighter than the prior 1.5× intro).
const CAMERA_ZOOM_INTRO := CAMERA_ZOOM * 2.25
## Furthest zoom-out while soaring (must be < CAMERA_ZOOM).
const CAMERA_ZOOM_AIR := 0.16
## Height above the hill (px) where zoom-out begins / reaches full air zoom.
const CAMERA_ZOOM_HEIGHT_START := 60.0
const CAMERA_ZOOM_HEIGHT_FULL := 420.0
## How fast zoom eases toward the height-based target.
const CAMERA_ZOOM_LERP := 1.2
## Camera sits above the orb (Godot Y-up-is-negative), so more sky shows
## overhead and hills can slide off the bottom on big launches.
const CAMERA_LOOK_UP := 160.0
const PIXELS_PER_METER := 12.0
## Offset sky scroll so the intro landscape matches what you saw around this distance.
const SKY_START_OFFSET_M := 500.0
const STALL_SPEED := 35.0
const STALL_TIME := 1.35
## No established fail/end state yet — keep the run going.
const END_RUN_ENABLED := false

## Hill steepness progression (0 = flat, 1 = full preset amplitude).
## Tune these freely — they drive the whole ramp / oscillation feel.
const STEEPNESS_START := 0.05
const STEEPNESS_STEP := 0.05
const STEEPNESS_RAMP_CAP := 0.4
const STEEPNESS_OSC_LOW := 0.3
const STEEPNESS_OSC_HIGH := 0.4
const STEEPNESS_INTERVAL_M := 500
## Physics gets unstable at huge world X. Recenter before that.
const WORLD_RECENTER_X := 12000.0
const WORLD_RECENTER_KEEP := 2000.0
## How quickly steepness eases toward the next difficulty step.
const STEEPNESS_LERP_PER_SEC := 0.25
const SIGNPOST_INTERVAL_M := 100
const SIGNPOST_BUILD_AHEAD_M := 800

enum Phase { WAITING, FLYING, DONE }

@onready var _parallax = $Parallax
@onready var _world: Node2D = %World
@onready var _camera: Camera2D = %Camera2D
@onready var _terrain: WitchyWingsTerrain = %Terrain
@onready var _player: WitchyWingsPlayer = %Player
@onready var _top_hud: MarginContainer = $UICanvas/TopHud
@onready var _score_label: Label = %ScoreLabel
@onready var _stats_label: Label = %StatsLabel
@onready var _hint_label: Label = %HintLabel
@onready var _result_panel: PanelContainer = %ResultPanel
@onready var _result_label: Label = %ResultLabel
@onready var _retry_button: Button = %RetryButton
@onready var _continue_button: Button = %ContinueButton

var _phase := Phase.WAITING
var _world_scale := 1.0
var _distance_m := 0
var _best_distance_m := 0
var _stall_timer := 0.0
var _start_x := 0.0
var _score_counter: SlotCounter
var _distance_counter: SlotCounter
var _signpost_root: Node2D
var _signposts_built_to_m := 0
var _signpost_origin_x := 0.0
## 0 = as flat as possible; scales hill amplitude for newly generated segments.
var hill_steepness := STEEPNESS_START
var _steepness_target := STEEPNESS_START
var _steepness_interval_index := 0
var _steepness_oscillating := false
var _steepness_osc_high := true
## Keeps cloud/tree scroll continuous across world recenters.
var _parallax_scroll_bias := 0.0
var _camera_zoom := CAMERA_ZOOM


func _ready() -> void:
	_apply_ui_theme()
	_ensure_hud_counters()
	_ensure_signpost_root()
	_result_panel.visible = false
	_retry_button.pressed.connect(_restart_run)
	_continue_button.pressed.connect(func() -> void: SceneManager.go_to_witchy_wings_setup())
	_player.died.connect(_on_player_died)
	_player.terrain = _terrain
	_camera_zoom = CAMERA_ZOOM
	_camera.zoom = Vector2(_camera_zoom, _camera_zoom)
	resized.connect(_fit_world)
	call_deferred("_fit_world")
	call_deferred("_start_waiting")


func _ensure_hud_counters() -> void:
	if _score_label == null:
		return
	var host := _score_label.get_parent() as VBoxContainer
	if host == null:
		return
	var row := HBoxContainer.new()
	row.name = "CounterRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	host.add_child(row)
	host.move_child(row, _score_label.get_index())
	_score_counter = WoodlandUi.make_slot_counter(2.6)
	_score_counter.name = "ScoreCounter"
	row.add_child(_score_counter)
	_distance_counter = WoodlandUi.make_slot_counter(2.6)
	_distance_counter.name = "DistanceCounter"
	row.add_child(_distance_counter)
	_score_label.visible = false


func _ensure_signpost_root() -> void:
	if _signpost_root != null and is_instance_valid(_signpost_root):
		return
	_signpost_root = Node2D.new()
	_signpost_root.name = "DistanceSignposts"
	_signpost_root.z_index = 8
	_world.add_child(_signpost_root)


func _reset_signposts() -> void:
	_ensure_signpost_root()
	for child in _signpost_root.get_children():
		child.queue_free()
	_signposts_built_to_m = 0
	_signpost_origin_x = _start_x
	_ensure_signposts_to(SIGNPOST_BUILD_AHEAD_M)


func _ensure_signposts_to(target_m: int) -> void:
	_ensure_signpost_root()
	var next_m := SIGNPOST_INTERVAL_M if _signposts_built_to_m <= 0 else _signposts_built_to_m + SIGNPOST_INTERVAL_M
	while next_m <= target_m:
		var marker := WoodlandUi.make_signpost_marker(next_m, 2.0)
		var marker_size := WoodlandUi.signpost_marker_size(marker)
		var x := _signpost_origin_x + float(next_m) * PIXELS_PER_METER
		var surface_y := _terrain.sample_surface_y(x) if _terrain != null else 0.0
		marker.position = Vector2(x - marker_size.x * 0.5, surface_y - marker_size.y)
		_signpost_root.add_child(marker)
		_signposts_built_to_m = next_m
		next_m += SIGNPOST_INTERVAL_M


func _apply_ui_theme() -> void:
	var palette := _THEME.witchy_wings_palette()
	_UI.decorate_result_panel(_result_panel, palette)
	_UI.configure_play_chrome(self, "witchy_wings", palette)


func _fit_world() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var play_top := float(_UI.chrome_top_inset(get_viewport())) + 56.0
	var play_size := Vector2(size.x, maxf(1.0, size.y - play_top))
	_world_scale = minf(play_size.x / DESIGN_WIDTH, play_size.y / DESIGN_HEIGHT)
	_world.scale = Vector2(_world_scale, _world_scale)
	_world.position = Vector2(
		(size.x - DESIGN_WIDTH * _world_scale) * 0.5,
		play_top
	)
	if _top_hud:
		var hud_top := float(_UI.chrome_top_inset(get_viewport()))
		_top_hud.offset_top = hud_top
		_top_hud.offset_bottom = hud_top + 76.0
	if _parallax:
		# Full-bleed sky to the top of the screen (behind the HUD).
		_parallax.sky_scroll_extra = SKY_START_OFFSET_M * PIXELS_PER_METER * _world_scale
		_parallax.fit_viewport(size, 0.0)
		_parallax.update_scroll(_camera_scroll_x(), _camera_zoom, 0.0, _cloud_motion_scale())
	_center_camera_on_player()
	_sync_hill_fill_to_screen_bottom()


func _start_waiting() -> void:
	_phase = Phase.WAITING
	_distance_m = 0
	_stall_timer = 0.0
	_reset_hill_steepness()
	_result_panel.visible = false
	_hint_label.visible = true
	_hint_label.text = "Hold to dive · release to soar\nTap to start"
	_score_label.visible = false
	if _score_counter != null:
		_score_counter.set_value(0)
	if _distance_counter != null:
		_distance_counter.set_value(0)
	_update_stats_hud()
	_terrain.set_cloud_ride_layer(true)
	# Extra left pad so hills fill the screen behind the orb at start.
	_terrain.reset_and_build(DESIGN_WIDTH * 4.0, DESIGN_WIDTH * 3.5)
	var start_y := _terrain.sample_surface_y(PLAYER_START_X) - WitchyWingsPlayer.ORB_RADIUS_PX - 1.0
	_start_x = PLAYER_START_X
	_player.reset_at(Vector2(PLAYER_START_X, start_y))
	_camera_zoom = CAMERA_ZOOM_INTRO
	_camera.zoom = Vector2(_camera_zoom, _camera_zoom)
	_center_camera_on_player()
	_terrain.sync_to_view(_camera.position.x, DESIGN_WIDTH)
	_sync_hill_fill_to_screen_bottom()
	_camera.make_current()
	_reset_signposts()
	if _parallax:
		_parallax.reset_cloud_anim()


func _restart_run() -> void:
	_start_waiting()


func _unhandled_input(event: InputEvent) -> void:
	if _phase == Phase.WAITING:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_begin_flight()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("flap") or event.is_action_pressed("ui_accept"):
			_begin_flight()
			get_viewport().set_input_as_handled()


func _begin_flight() -> void:
	if _phase != Phase.WAITING:
		return
	_phase = Phase.FLYING
	_hint_label.visible = false
	_player.begin_flight()


func _process(delta: float) -> void:
	_update_camera_zoom(delta)
	_center_camera_on_player()
	_sync_hill_fill_to_screen_bottom()
	_update_stats_hud()
	if _parallax:
		_parallax.update_scroll(_camera_scroll_x(), _camera_zoom, delta, _cloud_motion_scale())
	if _phase == Phase.FLYING:
		_distance_m = maxi(0, int((_player.position.x - _start_x) / PIXELS_PER_METER))
		if _distance_counter != null:
			_distance_counter.set_value(_distance_m)
		if _score_counter != null:
			## Wings scores by distance flown.
			_score_counter.set_value(_distance_m)
		_ensure_signposts_to(_distance_m + SIGNPOST_BUILD_AHEAD_M)
		_update_hill_steepness_for_distance()
		_smooth_hill_steepness(delta)
		_maybe_recenter_world()
		var half := _visible_world_half_size()
		_terrain.sync_to_view(_camera.position.x, half.x)
		_check_fail_conditions(delta)


func _maybe_recenter_world() -> void:
	# Keep physics near the origin so collision stays precise on long runs.
	if _player.position.x < WORLD_RECENTER_X:
		return
	var shift := _player.position.x - WORLD_RECENTER_KEEP
	if shift <= 0.0:
		return
	var kept_speed := _player.get_speed()
	var kept_accel := _player.get_acceleration()
	_player.position.x -= shift
	_start_x -= shift
	_signpost_origin_x -= shift
	if _signpost_root != null:
		for child in _signpost_root.get_children():
			if child is Node2D:
				(child as Node2D).position.x -= shift
	_camera.position.x -= shift
	# Bias parallax so clouds/trees don't jump when camera X resets.
	_parallax_scroll_bias += shift * _world_scale
	_terrain.shift_world_x(-shift)
	# Only correct Y if we actually clipped under the surface (no forced snap jerk).
	var surface_y := _terrain.sample_surface_y(_player.position.x)
	var target_y := surface_y - WitchyWingsPlayer.ORB_RADIUS_PX - 0.5
	if _player.position.y > target_y + 3.0:
		_player.snap_to_surface_y(surface_y)
	_player.restore_drive_state(kept_speed, kept_accel)
	_terrain.ensure_ahead(_camera.position.x + _visible_world_half_size().x, 1200.0)
	_terrain.prune_behind(_camera.position.x - WitchyWingsTerrain.PRUNE_BEHIND)
	if _parallax:
		_parallax.update_scroll(_camera_scroll_x(), _camera_zoom, 0.0, _cloud_motion_scale())


func _cloud_motion_scale() -> float:
	## Slow background clouds until the witch actually leaves the start line.
	if absf(_player.position.x - _start_x) < 0.5:
		return 1.0
	return 1.0


func _reset_hill_steepness() -> void:
	hill_steepness = STEEPNESS_START
	_steepness_target = STEEPNESS_START
	_steepness_interval_index = 0
	_steepness_oscillating = false
	_steepness_osc_high = true
	_parallax_scroll_bias = 0.0
	_terrain.set_hill_steepness(hill_steepness)


func _update_hill_steepness_for_distance() -> void:
	var interval := maxi(1, _distance_m / STEEPNESS_INTERVAL_M)
	if interval <= _steepness_interval_index:
		return
	while _steepness_interval_index < interval:
		_steepness_interval_index += 1
		_advance_hill_steepness_target()


func _advance_hill_steepness_target() -> void:
	if _steepness_oscillating:
		_steepness_osc_high = not _steepness_osc_high
		_steepness_target = STEEPNESS_OSC_HIGH if _steepness_osc_high else STEEPNESS_OSC_LOW
		return
	_steepness_target = minf(_steepness_target + STEEPNESS_STEP, STEEPNESS_RAMP_CAP)
	if _steepness_target >= STEEPNESS_RAMP_CAP - 0.001:
		_steepness_oscillating = true
		_steepness_osc_high = true
		_steepness_target = STEEPNESS_OSC_HIGH


func _smooth_hill_steepness(delta: float) -> void:
	# Ease toward the next step so difficulty doesn't pop every 500m.
	if is_equal_approx(hill_steepness, _steepness_target):
		return
	hill_steepness = move_toward(hill_steepness, _steepness_target, STEEPNESS_LERP_PER_SEC * delta)
	_terrain.set_hill_steepness(hill_steepness)


func _advance_hill_steepness() -> void:
	# Kept for compatibility; steepness now advances via _advance_hill_steepness_target.
	_advance_hill_steepness_target()


func _update_stats_hud() -> void:
	if _stats_label == null or _player == null:
		return
	var speed := _player.get_speed()
	var accel := _player.get_acceleration()
	_stats_label.text = "Speed %d  Accel %+d  Steep %.2f" % [
		int(round(speed)),
		int(round(accel)),
		hill_steepness,
	]


func _sync_hill_fill_to_screen_bottom() -> void:
	if _terrain == null or _camera == null:
		return
	# World Y of the bottom edge of what the camera currently shows.
	var screen_bottom_y := _camera.position.y + _visible_world_half_size().y
	_terrain.sync_visual_floor(screen_bottom_y)


func _check_fail_conditions(delta: float) -> void:
	if not END_RUN_ENABLED:
		return
	var half := _visible_world_half_size()
	if _player.position.y > _camera.position.y + half.y + 120.0:
		_player.kill()
		return
	if _player.is_grounded() and _player.get_speed() < STALL_SPEED:
		_stall_timer += delta
		if _stall_timer >= STALL_TIME:
			_player.kill()
	else:
		_stall_timer = 0.0


func _on_player_died() -> void:
	if _phase == Phase.DONE:
		return
	_phase = Phase.DONE
	var is_best := GameState.record_witchy_wings_endless_run(_distance_m)
	_best_distance_m = GameState.witchy_wings_endless_best_distance
	var gold_earned := GameState.gold_for_distance_m(_distance_m)
	var lines := "Flight over!\nDistance: %dm\n+%d gold" % [_distance_m, gold_earned]
	if is_best:
		lines += "\nNew best!"
	else:
		lines += "\nBest: %dm" % _best_distance_m
	_result_label.text = lines
	_result_panel.visible = true


func _center_camera_on_player() -> void:
	if _player == null or _camera == null:
		return
	# Bias upward so launches show sky and hilltops can leave the bottom edge.
	_camera.position = _player.position + Vector2(0.0, -CAMERA_LOOK_UP)


func _update_camera_zoom(delta: float) -> void:
	if _camera == null or _player == null:
		return
	if _phase == Phase.WAITING:
		_camera_zoom = CAMERA_ZOOM_INTRO
		_camera.zoom = Vector2(_camera_zoom, _camera_zoom)
		return
	var target := CAMERA_ZOOM
	if _terrain != null:
		var surface_y := _terrain.sample_surface_y(_player.position.x)
		var height_above := surface_y - WitchyWingsPlayer.ORB_RADIUS_PX - _player.position.y
		if height_above > CAMERA_ZOOM_HEIGHT_START:
			var t := clampf(
				(height_above - CAMERA_ZOOM_HEIGHT_START)
				/ maxf(CAMERA_ZOOM_HEIGHT_FULL - CAMERA_ZOOM_HEIGHT_START, 1.0),
				0.0,
				1.0
			)
			# Ease-out so early lift pulls back a bit, big jumps open wide.
			t = 1.0 - (1.0 - t) * (1.0 - t)
			target = lerpf(CAMERA_ZOOM, CAMERA_ZOOM_AIR, t)
	_camera_zoom = lerpf(_camera_zoom, target, 1.0 - exp(-CAMERA_ZOOM_LERP * delta))
	_camera.zoom = Vector2(_camera_zoom, _camera_zoom)


func _visible_world_half_size() -> Vector2:
	# Approximate half-extents of what the camera shows in world units.
	var z := maxf(_camera_zoom, 0.05)
	var view := get_viewport_rect().size
	if view.x <= 0.0 or _world_scale <= 0.0:
		return Vector2(DESIGN_WIDTH * 0.5 / z, DESIGN_HEIGHT * 0.5 / z)
	return Vector2(
		(view.x * 0.5) / (_world_scale * z),
		(view.y * 0.5) / (_world_scale * z)
	)


func _camera_scroll_x() -> float:
	return _camera.position.x * _world_scale + _parallax_scroll_bias
