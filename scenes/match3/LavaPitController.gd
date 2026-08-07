class_name LavaPitController
extends Control

signal level_won
signal level_lost
signal floor_cleared(floor_index: int)
signal floor_transition_started
signal floor_transition_finished

const MIN_CHAMBER_ROWS := 6
const FLOOR_SCORE_BONUS := 100
const FLOOR_FLUSH_FALL_DURATION := 0.32
const FLOOR_FLUSH_ROW_STAGGER := 0.003
const DESCENT_PAUSE_AFTER_FLUSH := 0.12
const TILE_CLEAR_FALL_DURATION := 0.32
const TILE_CLEAR_ROW_STAGGER := 0.012
const CLIMB_DOWN_DURATION := 1.25
const CLIMB_WIGGLE_PX := 4.0
const CLIMB_WIGGLE_HALF_PERIOD := 0.09
const LADDER_UNROLL_DURATION := 0.72
const WITCH_HEIGHT_CELLS := 2.2 * (2.0 / 3.0)

const _ROPE_COLOR := Color(0.48, 0.38, 0.28, 1.0)
const SHAFT_IDLE_ALPHA := 0.52
const SHAFT_CLIMB_ALPHA := 0.92
const FLOOR_HANDOFF_DURATION := 0.5
const FLOOR_FADE_IN_DURATION := 0.38

enum PitState { RUNNING, DRAINING, DESCENDING, WON, LOST }

const _LAVA_COLOR := Color(1.0, 0.48, 0.08, 0.95)
const _WALL_COLOR := Color(0.34, 0.3, 0.28, 1.0)
const _LAVA_MOVE_DURATION := 0.22

const LAVA_MICRO_POUR_BATCH := 3

@export var lava_pour_interval: float = 0.38
@export var lava_ticks_per_move: int = 15
@export var gravity_interval: float = 0.28
@export var drain_interval: float = 0.08
@export var drain_fall_duration: float = 0.12

@onready var _outer_border: Control = %OuterBorder
@onready var _chamber_layer: Control = %ChamberLayer
@onready var _witch: LayeredCharacterSprite = %WitchSprite
@onready var _match3_board: Match3Board = %Match3Board

var _state: PitState = PitState.RUNNING
var _physics: LavaPhysicsGrid = LavaPhysicsGrid.new()
var _lava_views: Array = []
var _wall_views: Array = []
var _cell_size := 40
var _grid_cols := 7
var _play_rows := 9
var _grid_rows := 15
var _chamber_rows := 6
var _grid_origin := Vector2.ZERO
var _pour_timer := 0.0
var _gravity_timer := 0.0
var _drain_timer := 0.0
var _drain_column := -1
var _witch_row := 1
var _witch_cols: Array[int] = []
var _win_announced := false
var _drain_busy := false
var _pit_generation := 0
var _active_pour_ticks := 0
var _queued_pour_ticks := 0
var _scroll_root: Node2D
var _pit_backdrop: Control
var _depth_preview: Control
var _climb_shaft_layer: Control
var _climb_shaft_pattern: Control
var _climb_rope_line: ColorRect
var _climb_ladder: Sprite2D
var _ladder_frame_index := 0
var _descent_tween: Tween
var _climb_wiggle_tween: Tween
var _handoff_tween: Tween
var _last_climb_ledge_pos := Vector2.ZERO
var _endless_mode := false
var _floor_index := 1
var _lava_config: LavaConfig
var _base_pour_ticks := 15
var _base_pour_interval := 0.38
var _base_drain_interval := 0.08
var _floor_score_bonus := FLOOR_SCORE_BONUS
var _layout_generation := 0
var _witch_anchor: Node2D
var _playfield_ready := false
var _floor_flush_fall_duration := FLOOR_FLUSH_FALL_DURATION


func _ready() -> void:
	_setup_pit_backdrop()
	_setup_scroll_root()
	resized.connect(_request_layout_pit)
	call_deferred("_bind_match3_board")
	if _outer_border:
		_outer_border.visible = false
	_set_playfield_visible(false)


func _bind_match3_board() -> void:
	if _match3_board == null:
		_match3_board = get_node_or_null("%Match3Board") as Match3Board
	if _match3_board == null:
		return
	if not _match3_board.drain_path_opened.is_connected(_on_drain_path_opened):
		_match3_board.lava_refill_enabled = true
		_match3_board.show_cell_backgrounds = false
		_match3_board.drain_path_opened.connect(_on_drain_path_opened)
		_match3_board.move_committed.connect(_on_player_move)


func _setup_pit_backdrop() -> void:
	if _pit_backdrop != null:
		return
	_pit_backdrop = Control.new()
	_pit_backdrop.name = "PitBackdrop"
	_pit_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pit_backdrop)


func _sync_pit_backdrop() -> void:
	if _pit_backdrop == null:
		return
	_pit_backdrop.position = Vector2.ZERO
	_pit_backdrop.size = size
	## Solid fill in the playfield center (rock frame is the screen border only).
	var fill := _pit_backdrop.get_node_or_null("SolidFill") as ColorRect
	if fill == null:
		var old_rock := _pit_backdrop.get_node_or_null("RockTiles")
		if old_rock != null:
			old_rock.queue_free()
		fill = ColorRect.new()
		fill.name = "SolidFill"
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pit_backdrop.add_child(fill)
	fill.color = LavaVisuals.ROCK_BG_COLOR
	fill.position = Vector2.ZERO
	fill.size = size


func _setup_scroll_root() -> void:
	if _scroll_root != null:
		return
	if _match3_board == null or _chamber_layer == null:
		call_deferred("_setup_scroll_root")
		return
	_scroll_root = Node2D.new()
	_scroll_root.name = "PitScrollRoot"
	add_child(_scroll_root)
	for node: Node in [_chamber_layer, _match3_board]:
		if node == null:
			continue
		node.reparent(_scroll_root, false)
	_setup_climb_shaft_layer()
	_witch_anchor = Node2D.new()
	_witch_anchor.name = "WitchAnchor"
	_witch_anchor.z_index = 2
	_scroll_root.add_child(_witch_anchor)
	if _witch != null:
		_witch.reparent(_witch_anchor, false)
		_witch.position = Vector2.ZERO
	_depth_preview = Control.new()
	_depth_preview.name = "DepthPreview"
	_depth_preview.visible = false
	_depth_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll_root.add_child(_depth_preview)
	_scroll_root.move_child(_depth_preview, 0)
	_scroll_root.move_child(_climb_shaft_layer, 1)


func _setup_climb_shaft_layer() -> void:
	if _climb_shaft_layer != null:
		return
	_climb_shaft_layer = Control.new()
	_climb_shaft_layer.name = "ClimbShaftLayer"
	_climb_shaft_layer.visible = true
	_climb_shaft_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_climb_shaft_layer.z_index = -1
	_apply_shaft_idle_fade()
	var base := ColorRect.new()
	base.name = "ShaftBase"
	base.color = LavaVisuals.ROCK_BG_COLOR
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_climb_shaft_layer.add_child(base)
	_climb_shaft_pattern = Control.new()
	_climb_shaft_pattern.name = "ShaftPattern"
	_climb_shaft_pattern.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_climb_shaft_layer.add_child(_climb_shaft_pattern)
	_climb_rope_line = ColorRect.new()
	_climb_rope_line.name = "RopeLine"
	_climb_rope_line.color = _ROPE_COLOR
	_climb_rope_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_climb_rope_line.visible = false
	_climb_shaft_layer.add_child(_climb_rope_line)
	_scroll_root.add_child(_climb_shaft_layer)
	_climb_ladder = Sprite2D.new()
	_climb_ladder.name = "ClimbLadder"
	_climb_ladder.centered = false
	_climb_ladder.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_climb_ladder.z_index = 1
	_scroll_root.add_child(_climb_ladder)
	_set_ladder_frame(0)


func configure_lava(config: LavaConfig) -> void:
	_lava_config = config
	_endless_mode = config != null and config.endless_mode
	if config == null:
		return
	_base_pour_ticks = maxi(1, config.pour_ticks_per_move)
	_base_pour_interval = maxf(0.12, config.pour_interval)
	_base_drain_interval = clampf(config.drain_interval, 0.04, 0.6)
	_floor_score_bonus = maxi(0, config.floor_score_bonus)
	lava_ticks_per_move = _base_pour_ticks
	lava_pour_interval = _base_pour_interval
	drain_interval = _base_drain_interval
	drain_fall_duration = clampf(_base_drain_interval * 1.5, 0.06, 0.2)
	_floor_flush_fall_duration = clampf(_base_drain_interval * 3.5, 0.22, 0.45)
	if _match3_board != null:
		_match3_board.gem_type_count = clampi(config.gem_type_count, 4, 5)


func is_endless_mode() -> bool:
	return _endless_mode


func get_floor_index() -> int:
	return _floor_index


func is_intro_playing() -> bool:
	return not _playfield_ready


func setup_start() -> void:
	_playfield_ready = false
	_set_playfield_visible(false)
	await _wait_for_valid_size()
	await _layout_pit_async()
	_apply_shaft_idle_fade()
	_playfield_ready = true
	_set_playfield_visible(true)


func _set_playfield_visible(playfield_visible: bool) -> void:
	if _scroll_root != null:
		_scroll_root.visible = playfield_visible


func _wait_for_valid_size() -> void:
	var attempts := 0
	while (size.x <= 0.0 or size.y <= 0.0) and attempts < 90:
		await get_tree().process_frame
		attempts += 1


func reset_pit() -> void:
	_pit_generation += 1
	_cancel_pit_animations()
	_state = PitState.RUNNING
	_pour_timer = 0.0
	_gravity_timer = 0.0
	_drain_timer = 0.0
	_drain_column = -1
	_win_announced = false
	_drain_busy = false
	_active_pour_ticks = 0
	_queued_pour_ticks = 0
	_floor_index = 1
	_kill_descent_tween()
	_kill_climb_wiggle_tween()
	_kill_handoff_tween()
	if _scroll_root != null:
		_scroll_root.position = Vector2.ZERO
	if _depth_preview != null:
		_depth_preview.visible = false
	_restore_shaft_fade()
	lava_ticks_per_move = _base_pour_ticks
	lava_pour_interval = _base_pour_interval
	drain_interval = _base_drain_interval
	drain_fall_duration = clampf(_base_drain_interval * 1.5, 0.06, 0.2)
	_floor_flush_fall_duration = clampf(_base_drain_interval * 3.5, 0.22, 0.45)
	set_process(true)
	_playfield_ready = false
	_set_playfield_visible(false)
	_match3_board.cancel_lava_animations()
	if _match3_board != null:
		_match3_board.modulate = Color(1.0, 1.0, 1.0, 1.0)
	if _chamber_layer != null:
		_chamber_layer.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _cancel_pit_animations() -> void:
	_drain_busy = false
	_kill_descent_tween()
	_kill_climb_wiggle_tween()
	_kill_handoff_tween()
	for child in get_children():
		if child.has_meta("drain_particle"):
			child.queue_free()


func get_cell_size() -> int:
	return _cell_size


func get_board_fit_size() -> Vector2:
	return Vector2(_axis_span_cols(), _axis_span_rows(_play_rows))


func _axis_span_cols() -> float:
	if _grid_cols <= 0:
		return 0.0
	return float(_grid_cols * _cell_size + maxi(0, _grid_cols - 1) * Match3Board.GRID_GAP)


func _axis_span_rows(row_count: int) -> float:
	if row_count <= 0:
		return 0.0
	return float(row_count * _cell_size + maxi(0, row_count - 1) * Match3Board.GRID_GAP)


func get_board_origin() -> Vector2:
	return _grid_origin + Vector2(0.0, float(_chamber_rows * _cell_size))


func _on_player_move() -> void:
	if _state != PitState.RUNNING:
		return
	_queue_pour_ticks(lava_ticks_per_move)


func _queue_pour_ticks(amount: int) -> void:
	if amount <= 0:
		return
	if _active_pour_ticks <= 0:
		_active_pour_ticks = amount
	else:
		_queued_pour_ticks += amount


func _process(delta: float) -> void:
	if _state != PitState.RUNNING:
		return
	_process_running(delta)


func _process_running(delta: float) -> void:
	if not _match3_board.is_board_ready():
		return
	if _is_witch_threatened():
		_state = PitState.LOST
		set_process(false)
		_set_witch_scared(true)
		level_lost.emit()
		return
	var board_locked := _match3_board.is_busy() or _match3_board.is_lava_animating()
	if _active_pour_ticks > 0:
		_pour_timer += delta
		while _pour_timer >= lava_pour_interval and _active_pour_ticks > 0:
			_pour_timer -= lava_pour_interval
			_pour_lava_from_left(board_locked)
			_active_pour_ticks -= 1
			if _active_pour_ticks <= 0 and _queued_pour_ticks > 0:
				_active_pour_ticks = _queued_pour_ticks
				_queued_pour_ticks = 0
	_apply_lava_physics()
	_flow_lava_into_board(board_locked)
	if not board_locked:
		_apply_board_lava_physics()
		if _match3_board.has_drain_path():
			_begin_drain()


func _begin_drain() -> void:
	if _state != PitState.RUNNING:
		return
	_state = PitState.DRAINING
	_drain_column = -1
	_drain_timer = 0.0
	_drain_busy = false
	set_process(false)
	_run_floor_flush_async()


func _run_floor_flush_async() -> void:
	var gen := _pit_generation
	_drain_busy = true
	if _endless_mode:
		floor_transition_started.emit()
	else:
		_match3_board.set_input_enabled(false)
	while _match3_board.is_busy() or _match3_board.is_lava_animating():
		if gen != _pit_generation:
			_drain_busy = false
			return
		await get_tree().process_frame
	_match3_board.cancel_lava_animations()
	await _animate_floor_lava_flush(gen)
	if gen != _pit_generation:
		_drain_busy = false
		return
	_sync_chamber_visuals()
	_match3_board.refresh_lava_visuals()
	_drain_busy = false
	_finish_drain_win()


func _gather_chamber_flush_specs() -> Array:
	var specs: Array = []
	var fall_px := float((_chamber_rows + _play_rows + 2) * _cell_size)
	for macro_y in range(_chamber_rows):
		for macro_x in range(_grid_cols):
			for sub_y in range(LavaMicro.STRIDE):
				for sub_x in range(LavaMicro.STRIDE):
					var micro := LavaMicro.micro_cell(Vector2i(macro_x, macro_y), sub_x, sub_y)
					if not _physics.has_blob(micro):
						continue
					if macro_y >= _lava_views.size() or macro_x >= _lava_views[macro_y].size():
						continue
					var sub_idx := LavaMicro.sub_index(sub_x, sub_y)
					var view: ColorRect = _lava_views[macro_y][macro_x][sub_idx]
					if view == null:
						continue
					var square := _micro_square_rect(macro_x, macro_y, sub_x, sub_y)
					specs.append({
						"view": view,
						"home": square,
						"fall": fall_px,
						"y": macro_y,
					})
	return specs


func _start_chamber_flush_tweens(specs: Array, fall_duration: float, row_stagger: float) -> float:
	var max_finish := 0.0
	for spec in specs:
		var view: ColorRect = spec.view
		if not is_instance_valid(view):
			continue
		view.visible = true
		view.modulate = Color(1.0, 1.0, 1.0, 1.0)
		var delay := float(spec.y) * row_stagger
		var duration := fall_duration
		max_finish = maxf(max_finish, delay + duration)
		var home: Rect2 = spec.home
		var home_drawn := LavaVisuals.expanded_rect(home)
		LavaVisuals.layout_lava_cell(view, home)
		var target := home_drawn.position + Vector2(0.0, spec.fall)
		var tween := create_tween().bind_node(self)
		tween.set_parallel(true)
		tween.tween_property(view, "position", target, duration)\
			.set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(view, "modulate:a", 0.0, duration).set_delay(delay)
	return max_finish


func _finish_chamber_flush_specs(specs: Array) -> void:
	for spec in specs:
		var view: ColorRect = spec.view
		if not is_instance_valid(view):
			continue
		var home: Rect2 = spec.home
		view.visible = false
		view.modulate = Color(1.0, 1.0, 1.0, 1.0)
		LavaVisuals.layout_lava_cell(view, home)


func _animate_floor_lava_flush(gen: int) -> void:
	var fall_duration := _floor_flush_fall_duration
	var row_stagger := FLOOR_FLUSH_ROW_STAGGER
	var board_specs := _match3_board.gather_flush_lava_specs()
	var chamber_specs := _gather_chamber_flush_specs()
	_match3_board.clear_all_board_lava_data()
	_physics.clear_blobs()
	if board_specs.is_empty() and chamber_specs.is_empty():
		return
	var max_finish := 0.0
	if not board_specs.is_empty():
		max_finish = maxf(max_finish, _match3_board.start_flush_lava_tweens(
			board_specs, fall_duration, row_stagger))
	if not chamber_specs.is_empty():
		max_finish = maxf(max_finish, _start_chamber_flush_tweens(
			chamber_specs, fall_duration, row_stagger))
	if max_finish > 0.0:
		await get_tree().create_timer(max_finish).timeout
	if gen != _pit_generation:
		return
	_match3_board.finish_flush_lava_specs(board_specs)
	_finish_chamber_flush_specs(chamber_specs)


func _finish_drain_win() -> void:
	if _endless_mode:
		_state = PitState.DESCENDING
		_run_floor_descent_async()
		return
	_state = PitState.WON
	set_process(false)
	if not _win_announced:
		_win_announced = true
		level_won.emit()


func _run_floor_descent_async() -> void:
	var gen := _pit_generation
	_match3_board.set_input_enabled(false)
	while _match3_board.is_busy() or _match3_board.is_lava_animating() or _drain_busy:
		if gen != _pit_generation:
			return
		await get_tree().process_frame
	if gen != _pit_generation:
		return
	await get_tree().create_timer(DESCENT_PAUSE_AFTER_FLUSH).timeout
	if gen != _pit_generation:
		return
	await _match3_board.animate_clear_all_tiles(
		TILE_CLEAR_FALL_DURATION,
		TILE_CLEAR_ROW_STAGGER,
	)
	if gen != _pit_generation:
		return
	await _play_witch_climb_down(gen)
	if gen != _pit_generation:
		return
	await _play_floor_handoff(gen)
	if gen != _pit_generation:
		return
	await _start_next_floor(gen)
	floor_transition_finished.emit()
	_match3_board.set_input_enabled(true)


func _witch_climb_distance_px() -> float:
	return _segment_height_px()


func _witch_ledge_position() -> Vector2:
	var stride_x := float(_cell_size + Match3Board.GRID_GAP)
	var ledge_x := float(_grid_cols - 2) * stride_x
	var ledge_y := float(_witch_row * _cell_size)
	var sprite_h := float(_cell_size) * WITCH_HEIGHT_CELLS
	return _grid_origin + Vector2(
		ledge_x + float(_cell_size),
		ledge_y + _cell_size * 0.35 + sprite_h * 0.5,
	)


func _play_witch_climb_down(gen: int) -> void:
	if _witch == null or _witch_anchor == null:
		return
	var climb_distance := _witch_climb_distance_px()
	var start_pos := _witch_ledge_position()
	_last_climb_ledge_pos = start_pos
	_witch_anchor.position = start_pos
	var end_pos := start_pos + Vector2(0.0, climb_distance)
	_witch.set_render_facing(CharacterPartCatalog.FACING_BACK)
	_witch.visible = true
	_update_depth_preview()
	if _depth_preview != null:
		_depth_preview.visible = true
	_emphasize_climb_shaft()
	_rebuild_climb_shaft_visuals()
	if _climb_shaft_pattern != null:
		_climb_shaft_pattern.position.y = 0.0
	_kill_descent_tween()
	_kill_climb_wiggle_tween()
	_kill_handoff_tween()
	await _play_ladder_unroll(gen)
	if gen != _pit_generation:
		return
	_witch.set_walk_speed_scale(1.55)
	_witch.set_walking(true)
	var wiggle_base_x := start_pos.x
	_climb_wiggle_tween = create_tween().bind_node(self).set_loops()
	_climb_wiggle_tween.set_trans(Tween.TRANS_SINE)
	_climb_wiggle_tween.tween_property(
		_witch_anchor, "position:x", wiggle_base_x - CLIMB_WIGGLE_PX, CLIMB_WIGGLE_HALF_PERIOD
	)
	_climb_wiggle_tween.tween_property(
		_witch_anchor, "position:x", wiggle_base_x + CLIMB_WIGGLE_PX, CLIMB_WIGGLE_HALF_PERIOD
	)
	_descent_tween = create_tween().bind_node(self).set_parallel(true)
	_descent_tween.tween_property(
		_witch_anchor,
		"position:y",
		end_pos.y,
		CLIMB_DOWN_DURATION,
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	if _climb_shaft_pattern != null:
		_descent_tween.tween_property(
			_climb_shaft_pattern,
			"position:y",
			-climb_distance,
			CLIMB_DOWN_DURATION,
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await _descent_tween.finished
	_kill_climb_wiggle_tween()
	if gen != _pit_generation:
		return
	_witch.set_walking(false)
	_witch.set_walk_speed_scale(1.0)
	_witch_anchor.position = Vector2(wiggle_base_x, end_pos.y)


func _play_floor_handoff(gen: int) -> void:
	if gen != _pit_generation or _scroll_root == null or _witch_anchor == null:
		return
	var segment_h := _segment_height_px()
	var ledge_pos := _last_climb_ledge_pos
	if ledge_pos == Vector2.ZERO:
		ledge_pos = _witch_ledge_position()
	var handoff_witch_y := ledge_pos.y + segment_h
	_kill_handoff_tween()
	var handoff := create_tween().bind_node(self).set_parallel(true)
	if _match3_board != null:
		_match3_board.modulate = Color(1.0, 1.0, 1.0, 1.0)
		handoff.tween_property(_match3_board, "modulate:a", 0.0, FLOOR_HANDOFF_DURATION)
	if _chamber_layer != null:
		_chamber_layer.modulate = Color(1.0, 1.0, 1.0, 1.0)
		handoff.tween_property(_chamber_layer, "modulate:a", 0.0, FLOOR_HANDOFF_DURATION)
	if _climb_shaft_layer != null:
		handoff.tween_property(
			_climb_shaft_layer,
			"modulate:a",
			SHAFT_IDLE_ALPHA,
			FLOOR_HANDOFF_DURATION,
		)
	handoff.tween_property(
		_scroll_root,
		"position:y",
		-segment_h,
		FLOOR_HANDOFF_DURATION,
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	handoff.tween_property(
		_witch_anchor,
		"position:y",
		handoff_witch_y,
		FLOOR_HANDOFF_DURATION,
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	handoff.tween_property(
		_witch_anchor,
		"position:x",
		ledge_pos.x,
		FLOOR_HANDOFF_DURATION,
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_handoff_tween = handoff
	await handoff.finished
	_kill_handoff_tween()
	if gen != _pit_generation:
		return


func _start_next_floor(gen: int) -> void:
	var completed_floor := _floor_index
	_floor_index += 1
	_apply_floor_difficulty()
	_physics.clear()
	_init_chamber_terrain()
	_sync_chamber_visuals()
	_win_announced = false
	_drain_column = -1
	_drain_timer = 0.0
	_drain_busy = false
	_pour_timer = 0.0
	_gravity_timer = 0.0
	_active_pour_ticks = 0
	_queued_pour_ticks = 0
	_state = PitState.RUNNING
	set_process(true)
	if _scroll_root != null:
		_scroll_root.position = Vector2.ZERO
	if _climb_shaft_pattern != null:
		_climb_shaft_pattern.position.y = 0.0
	if _depth_preview != null:
		_depth_preview.visible = false
	if _match3_board != null:
		_match3_board.modulate = Color(1.0, 1.0, 1.0, 0.0)
	if _chamber_layer != null:
		_chamber_layer.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_match3_board.reset_board(get_board_fit_size(), _cell_size)
	await _position_witch()
	_set_ladder_frame(0)
	_rebuild_climb_shaft_visuals()
	_apply_shaft_idle_fade()
	_set_witch_scared(false)
	_sync_chamber_visuals()
	if gen != _pit_generation:
		return
	var fade_in := create_tween().bind_node(self).set_parallel(true)
	if _match3_board != null:
		fade_in.tween_property(_match3_board, "modulate:a", 1.0, FLOOR_FADE_IN_DURATION)
	if _chamber_layer != null:
		fade_in.tween_property(_chamber_layer, "modulate:a", 1.0, FLOOR_FADE_IN_DURATION)
	await fade_in.finished
	if _match3_board != null:
		_match3_board.modulate = Color(1.0, 1.0, 1.0, 1.0)
	if _chamber_layer != null:
		_chamber_layer.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_sync_chamber_visuals()
	_match3_board.refresh_lava_visuals()
	floor_cleared.emit(completed_floor)


func _apply_floor_difficulty() -> void:
	var ramp := maxi(0, int(float(_floor_index - 1) / 2.0))
	lava_ticks_per_move = _base_pour_ticks + ramp
	lava_pour_interval = maxf(0.22, _base_pour_interval - float(ramp) * 0.02)


func _segment_height_px() -> float:
	return _axis_span_rows(_grid_rows)


func _update_depth_preview() -> void:
	if _depth_preview == null:
		return
	var segment_h := _segment_height_px()
	var content_w := _axis_span_cols()
	_depth_preview.position = Vector2(0.0, segment_h)
	_depth_preview.size = Vector2(content_w, segment_h)
	_sync_solid_fill(_depth_preview, Vector2(content_w, segment_h))


func _kill_descent_tween() -> void:
	if _descent_tween != null and _descent_tween.is_valid():
		_descent_tween.kill()
	_descent_tween = null


func _kill_climb_wiggle_tween() -> void:
	if _climb_wiggle_tween != null and _climb_wiggle_tween.is_valid():
		_climb_wiggle_tween.kill()
	_climb_wiggle_tween = null


func _kill_handoff_tween() -> void:
	if _handoff_tween != null and _handoff_tween.is_valid():
		_handoff_tween.kill()
	_handoff_tween = null


func get_floor_score_bonus() -> int:
	return _floor_score_bonus


func _on_drain_path_opened() -> void:
	_begin_drain()


func _sync_board_dimensions_from_exports() -> void:
	if _match3_board == null:
		return
	_match3_board.clamp_grid_dimensions()
	_grid_cols = _match3_board.grid_width
	_play_rows = _match3_board.grid_height


func _init_chamber_terrain() -> void:
	_physics.resize(_grid_cols * LavaMicro.STRIDE, _chamber_rows * LavaMicro.STRIDE)
	_witch_cols = [_grid_cols - 2, _grid_cols - 1]
	var ledge_row := 2
	if ledge_row >= _chamber_rows:
		ledge_row = maxi(_chamber_rows - 1, 0)
	for macro_y in range(_chamber_rows):
		for macro_x in range(_grid_cols):
			for sub_y in range(LavaMicro.STRIDE):
				for sub_x in range(LavaMicro.STRIDE):
					var micro := LavaMicro.micro_cell(Vector2i(macro_x, macro_y), sub_x, sub_y)
					var terrain := LavaPhysicsGrid.Terrain.EMPTY
					if macro_y == ledge_row and macro_x >= _grid_cols - 2:
						terrain = LavaPhysicsGrid.Terrain.WALL
					_physics.set_terrain(micro, terrain)


func _pour_lava_from_left(board_busy: bool) -> void:
	var chamber_poured := false
	for _i in range(LAVA_MICRO_POUR_BATCH):
		var pour_cell := _physics.find_pour_cell()
		if pour_cell.x < 0:
			break
		if _physics.spawn_blob_at(pour_cell):
			chamber_poured = true
	if chamber_poured:
		_physics.settle_all()
		_sync_chamber_visuals()
		return
	if board_busy:
		return
	for _i in range(LAVA_MICRO_POUR_BATCH):
		for x in range(_grid_cols):
			if _match3_board.accept_lava_from_above(x):
				return


func _apply_lava_physics() -> void:
	_physics.settle_all()
	_sync_chamber_visuals()


func _animate_lava_spawn(cell: Vector2i) -> void:
	if cell.y >= _lava_views.size() or cell.x >= _lava_views[cell.y].size():
		return
	var view: ColorRect = _lava_views[cell.y][cell.x]
	var square := _cell_square_rect(cell.x, cell.y)
	view.visible = true
	view.position = square.position - Vector2(0.0, float(_cell_size))
	var tween := create_tween()
	tween.tween_property(view, "position", square.position, _LAVA_MOVE_DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _animate_lava_move(from: Vector2i, to: Vector2i) -> void:
	if from.y >= _lava_views.size() or to.y >= _lava_views.size():
		return
	if from.x >= _lava_views[from.y].size() or to.x >= _lava_views[to.y].size():
		return
	var from_view: ColorRect = _lava_views[from.y][from.x]
	var to_view: ColorRect = _lava_views[to.y][to.x]
	var target := _cell_square_rect(to.x, to.y).position
	from_view.visible = false
	from_view.position = _cell_square_rect(from.x, from.y).position
	to_view.visible = true
	to_view.position = from_view.position
	var tween := create_tween()
	tween.tween_property(to_view, "position", target, _LAVA_MOVE_DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _flow_lava_into_board(board_busy: bool) -> void:
	if board_busy:
		return
	var bottom_macro_y := _chamber_rows - 1
	var transfers := 0
	while transfers < LAVA_MICRO_POUR_BATCH:
		var flowed := false
		for macro_x in range(_grid_cols):
			for sub_y in range(LavaMicro.STRIDE - 1, -1, -1):
				for sub_x in range(LavaMicro.STRIDE):
					var micro := LavaMicro.micro_cell(Vector2i(macro_x, bottom_macro_y), sub_x, sub_y)
					if not _physics.has_blob(micro):
						continue
					if not _match3_board.accept_lava_from_above(macro_x):
						continue
					_physics.remove_blob(micro)
					flowed = true
					transfers += 1
					break
				if flowed:
					break
			if flowed:
				break
		if not flowed:
			break
	_sync_chamber_visuals()


func _apply_board_lava_physics() -> void:
	_match3_board.settle_all_lava()


func _is_witch_threatened() -> bool:
	for col in _witch_cols:
		if col < 0 or col >= _grid_cols:
			continue
		for macro_y in range(_witch_row + 1):
			for sub_y in range(LavaMicro.STRIDE):
				for sub_x in range(LavaMicro.STRIDE):
					var micro := LavaMicro.micro_cell(Vector2i(col, macro_y), sub_x, sub_y)
					if _physics.has_blob(micro):
						return true
	return false


func _request_layout_pit() -> void:
	if not _playfield_ready:
		return
	_layout_pit_async()


func _layout_pit_async() -> void:
	_layout_generation += 1
	var gen := _layout_generation
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_sync_board_dimensions_from_exports()
	if _outer_border:
		_outer_border.visible = false
	## Allow rune edges to sit flush with / under the rock screen border.
	var border := 0.0
	var avail_w := size.x
	var avail_h := size.y
	var gap := Match3Board.GRID_GAP
	var gap_total_x := maxi(0, _grid_cols - 1) * gap
	var min_rows := _play_rows + MIN_CHAMBER_ROWS
	_cell_size = clampi(
		int(floor((avail_w - float(gap_total_x)) / float(_grid_cols))),
		Match3Board.MIN_CELL_SIZE,
		Match3Board.MAX_CELL_SIZE
	)
	_grid_rows = clampi(int(floor(avail_h / float(_cell_size))), min_rows, min_rows + 3)
	while _grid_rows > min_rows and float(_grid_rows * _cell_size) > avail_h:
		_grid_rows -= 1
	if float(_grid_rows * _cell_size) > avail_h:
		_cell_size = clampi(
			int(floor(avail_h / float(_grid_rows))),
			Match3Board.MIN_CELL_SIZE,
			_cell_size
		)
	_chamber_rows = _grid_rows - _play_rows
	var content_w := _axis_span_cols()
	var total_h := float(_grid_rows * _cell_size)
	_grid_origin = Vector2(
		border + maxf(0.0, (avail_w - content_w) * 0.5),
		maxf(0.0, (avail_h - total_h) * 0.5)
	)
	_witch_row = 1
	_init_chamber_terrain()
	_build_chamber_visuals()
	_position_board()
	await _position_witch()
	if gen != _layout_generation:
		return
	_sync_chamber_visuals()
	_update_depth_preview()
	_rebuild_climb_shaft_visuals()
	_sync_pit_backdrop()
	_apply_shaft_idle_fade()


func _apply_shaft_idle_fade() -> void:
	if _climb_shaft_layer == null:
		return
	_climb_shaft_layer.visible = true
	_climb_shaft_layer.modulate = Color(1.0, 1.0, 1.0, SHAFT_IDLE_ALPHA)


func _emphasize_climb_shaft() -> void:
	if _climb_shaft_layer == null:
		return
	_climb_shaft_layer.visible = true
	_climb_shaft_layer.modulate = Color(1.0, 1.0, 1.0, SHAFT_CLIMB_ALPHA)


func _restore_shaft_fade() -> void:
	_apply_shaft_idle_fade()
	if _climb_shaft_pattern != null:
		_climb_shaft_pattern.position.y = 0.0


func _sync_solid_fill(parent: Control, fill_size: Vector2) -> void:
	if parent == null:
		return
	var old_rock := parent.get_node_or_null("RockTiles")
	if old_rock != null:
		old_rock.queue_free()
	var fill := parent.get_node_or_null("SolidFill") as ColorRect
	if fill == null:
		fill = ColorRect.new()
		fill.name = "SolidFill"
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(fill)
	fill.color = LavaVisuals.ROCK_BG_COLOR
	fill.position = Vector2.ZERO
	fill.size = fill_size


func _set_ladder_frame(frame_index: int) -> void:
	var frames := LavaVisuals.ladder_frames()
	if frames.is_empty() or _climb_ladder == null:
		return
	_ladder_frame_index = clampi(frame_index, 0, frames.size() - 1)
	_climb_ladder.texture = frames[_ladder_frame_index]
	_climb_ladder.visible = true
	_layout_climb_ladder()


func _layout_climb_ladder() -> void:
	if _climb_ladder == null or _climb_ladder.texture == null:
		return
	var segment_h := _segment_height_px()
	if segment_h <= 1.0:
		return
	## Source frames share a 91x192 canvas; ladder art sits near x≈71.
	const LADDER_CANVAS_H := 192.0
	const LADDER_ART_CENTER_X := 71.0
	var ladder_scale := segment_h / LADDER_CANVAS_H
	var feet := _witch_ledge_position()
	_climb_ladder.scale = Vector2(ladder_scale, ladder_scale)
	_climb_ladder.position = Vector2(feet.x - LADDER_ART_CENTER_X * ladder_scale, feet.y)
	_climb_ladder.visible = true


func _play_ladder_unroll(gen: int) -> void:
	var frames := LavaVisuals.ladder_frames()
	if frames.is_empty() or _climb_ladder == null:
		return
	_set_ladder_frame(0)
	var step := LADDER_UNROLL_DURATION / float(maxi(1, frames.size() - 1))
	for i in range(1, frames.size()):
		if gen != _pit_generation:
			return
		await get_tree().create_timer(step).timeout
		if gen != _pit_generation:
			return
		_set_ladder_frame(i)


func _rebuild_climb_shaft_visuals() -> void:
	if _climb_shaft_layer == null or _climb_shaft_pattern == null or _climb_rope_line == null:
		return
	var content_w := _axis_span_cols()
	var segment_h := _segment_height_px()
	_climb_shaft_layer.position = _grid_origin
	_climb_shaft_layer.size = Vector2(content_w, segment_h)
	var base := _climb_shaft_layer.get_node_or_null("ShaftBase") as ColorRect
	if base != null:
		base.color = LavaVisuals.ROCK_BG_COLOR
		base.position = Vector2.ZERO
		base.size = Vector2(content_w, segment_h)
	for child in _climb_shaft_pattern.get_children():
		child.queue_free()
	var pattern_height := segment_h * 3.0
	_sync_solid_fill(_climb_shaft_pattern, Vector2(content_w, pattern_height))
	_climb_shaft_pattern.position = Vector2.ZERO
	_climb_shaft_pattern.size = Vector2(content_w, pattern_height)
	var rope_x := _play_column_x(_grid_cols - 2) + float(_cell_size) * 0.72
	_climb_rope_line.visible = false
	_climb_rope_line.position = Vector2(rope_x, 0.0)
	_climb_rope_line.size = Vector2(3.0, segment_h)
	_set_ladder_frame(_ladder_frame_index)


func _position_board() -> void:
	if _match3_board == null:
		return
	_match3_board.grid_width = _grid_cols
	_match3_board.grid_height = _play_rows
	_match3_board.cell_size = _cell_size
	var board_pos := get_board_origin()
	var board_size := _match3_board.get_board_pixel_size()
	_match3_board.position = board_pos
	_match3_board.size = board_size
	_match3_board.custom_minimum_size = board_size
	_match3_board.scale = Vector2.ONE
	if _chamber_layer:
		_chamber_layer.position = _grid_origin
		_chamber_layer.scale = Vector2.ONE


func _position_witch() -> void:
	if _witch == null:
		return
	if not _witch.is_node_ready():
		await _witch.ready
	_witch.setup(GameState.get_character_appearance())
	var feet := _witch_ledge_position()
	if _witch_anchor != null:
		_witch_anchor.position = feet
	_witch.set_sprite_height(float(_cell_size) * WITCH_HEIGHT_CELLS)
	_witch.set_walking(false)
	_set_witch_scared(_state == PitState.LOST)
	_witch.visible = true


func _play_column_x(macro_x: int) -> float:
	return float(macro_x) * float(_cell_size + Match3Board.GRID_GAP)


func _content_inset_px() -> float:
	return float(Match3Board.GRID_GAP)


func _content_inset_ratio() -> float:
	return _content_inset_px() / maxf(1.0, float(_cell_size))


func _cell_square_rect(x: int, y: int) -> Rect2:
	var inset := _content_inset_px()
	var size_sq := float(_cell_size) - inset * 2.0
	return Rect2(
		Vector2(_play_column_x(x) + inset, float(y * _cell_size) + inset),
		Vector2(size_sq, size_sq)
	)


func _micro_square_rect(macro_x: int, macro_y: int, sub_x: int, sub_y: int) -> Rect2:
	var local := LavaMicro.square_rect(_cell_size, _content_inset_ratio(), 0, 0, sub_x, sub_y)
	return Rect2(
		Vector2(_play_column_x(macro_x), float(macro_y * _cell_size)) + local.position,
		local.size
	)


func _build_chamber_visuals() -> void:
	if _chamber_layer == null:
		return
	for child in _chamber_layer.get_children():
		child.queue_free()
	_lava_views.clear()
	_wall_views.clear()
	_lava_views.resize(_chamber_rows)
	_wall_views.resize(_chamber_rows)
	for macro_y in range(_chamber_rows):
		_lava_views[macro_y] = []
		_wall_views[macro_y] = []
		for macro_x in range(_grid_cols):
			var micro_views: Array = []
			micro_views.resize(LavaMicro.COUNT)
			for sub_y in range(LavaMicro.STRIDE):
				for sub_x in range(LavaMicro.STRIDE):
					var lava := ColorRect.new()
					lava.color = _LAVA_COLOR
					var square := _micro_square_rect(macro_x, macro_y, sub_x, sub_y)
					lava.visible = false
					lava.mouse_filter = Control.MOUSE_FILTER_IGNORE
					_chamber_layer.add_child(lava)
					LavaVisuals.style_lava_cell(lava)
					LavaVisuals.layout_lava_cell(lava, square)
					micro_views[LavaMicro.sub_index(sub_x, sub_y)] = lava
			_lava_views[macro_y].append(micro_views)
			var wall := ColorRect.new()
			wall.color = _WALL_COLOR
			var wall_square := _cell_square_rect(macro_x, macro_y)
			wall.position = wall_square.position
			wall.size = wall_square.size
			wall.visible = false
			wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_chamber_layer.add_child(wall)
			_wall_views[macro_y].append(wall)
	_chamber_layer.position = _grid_origin


func _sync_chamber_visuals() -> void:
	if _lava_views.is_empty():
		return
	for macro_y in range(_chamber_rows):
		for macro_x in range(_grid_cols):
			var macro_cell := Vector2i(macro_x, macro_y)
			if macro_y < _lava_views.size() and macro_x < _lava_views[macro_y].size():
				var micro_views: Array = _lava_views[macro_y][macro_x]
				for sub_y in range(LavaMicro.STRIDE):
					for sub_x in range(LavaMicro.STRIDE):
						var micro := LavaMicro.micro_cell(macro_cell, sub_x, sub_y)
						var view: ColorRect = micro_views[LavaMicro.sub_index(sub_x, sub_y)]
						var has_lava := _physics.has_blob(micro)
						view.visible = has_lava
						if has_lava:
							var square := _micro_square_rect(macro_x, macro_y, sub_x, sub_y)
							view.modulate = Color(1.0, 1.0, 1.0, 1.0)
							LavaVisuals.layout_lava_cell(view, square)
			if macro_y < _wall_views.size() and macro_x < _wall_views[macro_y].size():
				_wall_views[macro_y][macro_x].visible = false


func _set_witch_scared(scared: bool) -> void:
	if _witch == null:
		return
	var facing := CharacterPartCatalog.FACING_BACK if scared else CharacterPartCatalog.FACING_FRONT
	_witch.set_render_facing(facing)
	_witch.set_walking(false)


func _layout_border_frame(pit_size: Vector2) -> void:
	if _outer_border == null:
		return
	var border_w := 4.0
	var top := _outer_border.get_node_or_null("BorderTop") as ColorRect
	var bottom := _outer_border.get_node_or_null("BorderBottom") as ColorRect
	var left := _outer_border.get_node_or_null("BorderLeft") as ColorRect
	var right := _outer_border.get_node_or_null("BorderRight") as ColorRect
	if top:
		top.size = Vector2(pit_size.x, border_w)
	if bottom:
		bottom.position = Vector2(0.0, pit_size.y - border_w)
		bottom.size = Vector2(pit_size.x, border_w)
	if left:
		left.size = Vector2(border_w, pit_size.y)
	if right:
		right.position = Vector2(pit_size.x - border_w, 0.0)
		right.size = Vector2(border_w, pit_size.y)
