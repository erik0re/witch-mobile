class_name ForestChaseController
extends Control

signal level_won
signal level_lost
signal intro_finished
signal chase_action_state_changed
signal distance_updated(meters: int)
signal distance_score_awarded(points: int)

enum PunchDir { RIGHT, DOWN }

class PunchAction:
	var target: Vector2i = Vector2i(-1, -1)
	var direction: PunchDir = PunchDir.RIGHT

const _WOLF_COLOR := Color(0.55, 0.18, 0.14, 1.0)
const _EXIT_COLOR := Color(0.35, 0.78, 0.42, 1.0)
const VISIBLE_COLS := 7
const DEFAULT_WOLF_SPAWN_TURN := 4
const METERS_PER_COLUMN := 10
const DISTANCE_TICK_INTERVAL_M := 20
const ENDLESS_EXTEND_TRIGGER_COLS := 8
const MAX_HORIZONTAL_STEP := 1
const CHASE_GRID_ROWS := 10
const _PUNCH_LUNGE_RATIO := 0.38
const _SCROLL_PAN_DURATION := 0.28
const _ACTOR_HEIGHT_RATIO := 1.2
const _COUNTDOWN_BASE_FONT_SIZE := 18
const _COUNTDOWN_PULSE_FONT_SIZE := 30
const _LAYOUT_SIZE_EPSILON := 8.0

@onready var _match3_board: Match3Board = %Match3Board
@onready var _witch: ChaseActor = %WitchActor
@onready var _wolf: ChaseActor = %WolfActor
@onready var _overlay_layer: Control = %ChaseOverlay
@onready var _exit_marker: ColorRect = %ExitMarker
@onready var _wolf_countdown_label: Label = %WolfCountdownLabel

var _scroll_root: Node2D
var _scroll_tween: Tween
var _actor_move_tween: Tween
var _cell_size := 40
var _grid_cols := 12
var _grid_rows := CHASE_GRID_ROWS
var _grid_origin := Vector2.ZERO
var _scroll_col := 0
var _witch_pos := Vector2i(0, CHASE_GRID_ROWS - 1)
var _wolf_pos := Vector2i(0, CHASE_GRID_ROWS - 1)
var _exit_pos := Vector2i.ZERO
var _chase_generation := 0
var _chase_busy := false
var _pending_turns := 0
var _chase_turn := 0
var _wolf_spawned := false
var _round_active := false
var _actors_ready := false
var _displayed_countdown_turns := -1
var _countdown_pulse_tween: Tween
var _layout_stabilized := false
var _last_layout_size := Vector2.ZERO
var _playfield_ready := false
var _endless_mode := false
var _wolf_spawn_turn := DEFAULT_WOLF_SPAWN_TURN
var _endless_extend_chunk := 12
var _distance_score_awarded_m := 0
var _extending_grid := false
var _witch_vertical_used := 0
var _wolf_vertical_used := 0


func _ready() -> void:
	_setup_scroll_root()
	resized.connect(_layout_arena)
	_match3_board.move_committed.connect(_on_player_move_committed)
	_match3_board.board_busy_changed.connect(_on_board_busy_changed)


func _setup_scroll_root() -> void:
	if _scroll_root != null:
		return
	if _match3_board == null:
		call_deferred("_setup_scroll_root")
		return
	var board_y := _match3_board.position.y
	_scroll_root = Node2D.new()
	_scroll_root.name = "ChaseScrollRoot"
	add_child(_scroll_root)
	for node: Node in [_match3_board, _overlay_layer, _witch, _wolf]:
		if node == null:
			continue
		node.reparent(_scroll_root, false)
	_scroll_root.position = Vector2.ZERO
	_match3_board.position = Vector2(0.0, board_y)
	_hide_actors()
	_set_playfield_visible(false)


func _set_playfield_visible(visible: bool) -> void:
	if _scroll_root != null:
		_scroll_root.visible = visible


func configure_chase(config: WolfChaseConfig) -> void:
	_endless_mode = true
	_wolf_spawn_turn = DEFAULT_WOLF_SPAWN_TURN
	_endless_extend_chunk = 12
	if config == null:
		return
	if config.wolf_spawn_turn > 0:
		_wolf_spawn_turn = config.wolf_spawn_turn
	if config.endless_extend_chunk > 0:
		_endless_extend_chunk = config.endless_extend_chunk


func is_endless_mode() -> bool:
	return _endless_mode


func get_distance_meters() -> int:
	return _witch_pos.x * METERS_PER_COLUMN


func reset_chase() -> void:
	_actors_ready = false
	_layout_stabilized = false
	_playfield_ready = false
	_last_layout_size = Vector2.ZERO
	_hide_actors()
	_set_playfield_visible(false)
	_chase_generation += 1
	_chase_busy = false
	_pending_turns = 0
	_chase_turn = 0
	_wolf_spawned = false
	_displayed_countdown_turns = -1
	_kill_countdown_pulse_tween()
	_distance_score_awarded_m = 0
	_extending_grid = false
	_witch_vertical_used = 0
	_wolf_vertical_used = 0
	_round_active = true
	_kill_scroll_tween()
	_kill_actor_move_tween()
	_scroll_col = 0
	if _scroll_root != null:
		_scroll_root.position = Vector2.ZERO
	_sync_board_dimensions()
	_reset_actor_spawn_positions()
	_hide_wolf()
	sync_board_play_window()
	_refresh_wolf_countdown()


func _hide_actors() -> void:
	if _witch:
		_witch.visible = false
	if _wolf:
		_wolf.visible = false


func _reset_actor_spawn_positions() -> void:
	_witch_pos = _find_spawn_cell(0)
	_wolf_pos = _find_spawn_cell(0)
	_exit_pos = _find_exit_cell()


func _find_spawn_cell(start_col: int) -> Vector2i:
	var x := clampi(start_col, 0, _grid_cols - 1)
	return _stand_cell_in_column(x)


func _find_exit_cell() -> Vector2i:
	var exit_col := maxi(0, _grid_cols - 1)
	var stand := _stand_cell_in_column(exit_col)
	if stand.x >= 0:
		return stand
	return Vector2i(exit_col, _ground_row())


func _ground_row() -> int:
	return maxi(0, _grid_rows - 1)


func _exit_row() -> int:
	return _ground_row()


func _ground_spawn_cell(col: int) -> Vector2i:
	return _find_spawn_cell(col)


# Actor movement vs the next column stand (top gem, or ground floor if empty):
# 1. Same level (dy 0) — walk forward one column.
# 2. Next 1 level lower (dy +1) — walk forward and down one row.
# 3. Next 1 level higher (dy -1) — walk forward and up one row onto the surface.
#    Elevation = gem count in the column (0 on empty terrain). Cannot climb more than
#    max_vertical_jump elevation levels in one step (e.g. empty → 2-sigil stack = 2).
# 4. Next column 2+ sigil levels lower — punch down on own stack (elevation drop).
# 5. Next column too high to walk onto — punch forward at the surface gem.
# Stand surfaces: top gem when the column has tiles; ground floor only when empty.
# A character never shares a cell with a gem — they stand on top of the uppermost tile.


func _gem_count_in_column(x: int) -> int:
	if x < 0 or x >= _grid_cols:
		return 0
	var count := 0
	for y in range(_grid_rows):
		if _has_gem_at(Vector2i(x, y)):
			count += 1
	return count


func _must_punch_before_empty_gap(actor_pos: Vector2i) -> bool:
	var next_x: int = actor_pos.x + 1
	if next_x >= _grid_cols:
		return false
	return _is_empty_column(next_x) and _gem_count_in_column(actor_pos.x) >= 2


func _is_empty_column(x: int) -> bool:
	return _top_gem_row_in_column(x) < 0


func _level_delta_to_next(actor_pos: Vector2i) -> int:
	var next_x: int = actor_pos.x + 1
	if next_x >= _grid_cols:
		return 0
	return _stand_cell_in_column(next_x).y - actor_pos.y


func _elevation_drop_to_next(actor_pos: Vector2i) -> int:
	var next_x: int = actor_pos.x + 1
	if next_x >= _grid_cols:
		return 0
	return maxi(0, _stand_elevation(actor_pos.x) - _stand_elevation(next_x))


func _begin_actor_turn(is_witch: bool) -> void:
	if is_witch:
		_witch_vertical_used = 0
	else:
		_wolf_vertical_used = 0


func _max_vertical_jump_for(is_witch: bool) -> int:
	var actor: ChaseActor = _witch if is_witch else _wolf
	if actor != null:
		return actor.get_max_vertical_jump()
	return 1


func _vertical_budget_remaining(is_witch: bool) -> int:
	return _max_vertical_jump_for(is_witch) - (_witch_vertical_used if is_witch else _wolf_vertical_used)


func _stand_elevation(col: int) -> int:
	return _gem_count_in_column(col)


func _vertical_step_cost(from_pos: Vector2i, to_pos: Vector2i) -> int:
	var dy: int = to_pos.y - from_pos.y
	var from_elev := _stand_elevation(from_pos.x)
	var to_elev := _stand_elevation(to_pos.x)
	if to_elev > from_elev:
		return maxi(absi(dy), to_elev - from_elev)
	return absi(dy)


func _plan_actor_surface_pos(is_witch: bool) -> Vector2i:
	var pos := _actor_grid_pos(is_witch)
	if _is_column_surface_cell(pos):
		return pos
	var stand := _stand_cell_in_column(pos.x)
	if stand.x >= 0 and _is_column_surface_cell(stand):
		return stand
	return pos


func _sync_actor_to_surface_stand(is_witch: bool) -> void:
	var pos := _actor_grid_pos(is_witch)
	if _is_column_surface_cell(pos):
		return
	var stand := _stand_cell_in_column(pos.x)
	if stand.x < 0 or not _is_column_surface_cell(stand):
		return
	_set_actor_grid_pos(is_witch, stand, true)
	_snap_actor_visual(is_witch)


func _is_forward_chase_step(from_pos: Vector2i, to_pos: Vector2i) -> bool:
	return to_pos.x == from_pos.x + MAX_HORIZONTAL_STEP


func _can_actor_step_to(is_witch: bool, from_pos: Vector2i, to_pos: Vector2i) -> bool:
	if absi(to_pos.x - from_pos.x) > MAX_HORIZONTAL_STEP:
		return false
	var step_cost := _vertical_step_cost(from_pos, to_pos)
	if step_cost > _max_vertical_jump_for(is_witch):
		return false
	if _is_forward_chase_step(from_pos, to_pos):
		return true
	if step_cost > _vertical_budget_remaining(is_witch):
		return false
	return true


func _consume_vertical_delta(is_witch: bool, from_pos: Vector2i, to_pos: Vector2i) -> void:
	var cost := _vertical_step_cost(from_pos, to_pos)
	if cost <= 0:
		return
	if is_witch:
		_witch_vertical_used += cost
	else:
		_wolf_vertical_used += cost


func _ground_floor_cell(x: int) -> Vector2i:
	# Empty columns are elevation 0 — stand on the grid floor, not the cached hill top.
	return Vector2i(x, _ground_row())


func _stand_cell_in_column(x: int) -> Vector2i:
	if x < 0 or x >= _grid_cols:
		return Vector2i(-1, -1)
	var gem_row := _top_gem_row_in_column(x)
	if gem_row >= 0:
		return Vector2i(x, gem_row)
	return _ground_floor_cell(x)


func _surface_gem_row_in_column(x: int) -> int:
	return _top_gem_row_in_column(x)


func _column_top_cell(col: int) -> Vector2i:
	return _stand_cell_in_column(col)


func _top_gem_row_in_column(x: int) -> int:
	if x < 0 or x >= _grid_cols:
		return -1
	for y in range(_grid_rows):
		if _has_gem_at(Vector2i(x, y)):
			return y
	return -1


func set_round_active(active: bool) -> void:
	_round_active = active


func is_intro_playing() -> bool:
	return not _playfield_ready


func is_chase_busy() -> bool:
	return _chase_busy


func sync_layout_from_board_refit() -> void:
	_layout_arena()


func prepare_board_reset() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_sync_board_dimensions()
	_fit_cell_size()


func sync_startup_layout(skip_board_refit := false) -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_sync_board_dimensions()
	_fit_cell_size()
	if skip_board_refit:
		_sync_camera_to_witch(true)
	else:
		_position_board()
	_build_overlay()
	_sync_camera_to_witch(true)


func setup_start() -> void:
	if _witch and _witch.has_method("sync_appearance_if_needed"):
		_witch.sync_appearance_if_needed()
	_witch_pos = _find_spawn_cell(0)
	_validate_actor_position(true)
	_scroll_col = 0
	_hide_wolf()
	_layout_arena()
	_last_layout_size = size
	_actors_ready = true
	_sync_actor_visuals()
	_sync_camera_to_witch(true)
	_refresh_scroll_layout()
	_refresh_wolf_countdown()
	_layout_stabilized = true
	_playfield_ready = true
	_set_playfield_visible(true)
	intro_finished.emit()


func _hide_wolf() -> void:
	if _wolf:
		_wolf.visible = false


func get_cell_size() -> int:
	return _cell_size


func get_board_fit_size() -> Vector2:
	var visible_cols := mini(VISIBLE_COLS, _grid_cols)
	return Vector2(_axis_span_cols_for(visible_cols), _axis_span_rows(_grid_rows))


func get_board_refit_size() -> Vector2:
	return Vector2(_axis_span_cols(), _axis_span_rows(_grid_rows))


func sync_board_play_window() -> void:
	if _match3_board == null:
		return
	_sync_board_dimensions()
	_update_scroll_col_from_witch()
	var bounds := _playable_column_bounds()
	_match3_board.set_playable_column_range(bounds.x, bounds.y)


func _playable_column_bounds() -> Vector2i:
	var span := _visible_col_span()
	var min_col := clampi(_scroll_col, 0, maxi(0, _grid_cols - 1))
	var max_col := mini(min_col + span - 1, _grid_cols - 1)
	return Vector2i(min_col, max_col)


func _camera_visible_column_bounds() -> Vector2i:
	if size.x <= 0.0 or _grid_cols <= 0:
		return Vector2i(0, mini(_visible_col_span() - 1, _grid_cols - 1))
	var stride := _board_stride()
	var cell_w := float(_match3_board.cell_size) if _match3_board != null else float(_cell_size)
	var scroll_x := _scroll_root.position.x if _scroll_root != null else 0.0
	var min_col := -1
	var max_col := -1
	for c in range(_grid_cols):
		var col_left := scroll_x + float(c) * stride
		var col_right := col_left + cell_w
		if col_left >= -0.5 and col_right <= size.x + 0.5:
			if min_col < 0:
				min_col = c
			max_col = c
	if min_col < 0:
		min_col = _playable_column_bounds().x
		max_col = _playable_column_bounds().y
	return Vector2i(min_col, max_col)


func _axis_span_cols_for(col_count: int) -> float:
	if col_count <= 0:
		return 0.0
	return float(col_count * _cell_size + maxi(0, col_count - 1) * Match3Board.GRID_GAP)


func _axis_span_cols() -> float:
	return _axis_span_cols_for(_grid_cols)


func _axis_span_rows(row_count: int) -> float:
	if row_count <= 0:
		return 0.0
	return float(row_count * _cell_size + maxi(0, row_count - 1) * Match3Board.GRID_GAP)


func _layout_arena() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	if _layout_stabilized and _is_insignificant_resize(size):
		return
	_last_layout_size = size
	_sync_board_dimensions()
	_exit_pos = _find_exit_cell()
	_fit_cell_size()
	_position_board()
	_build_overlay()
	_sync_actor_visuals()
	_sync_camera_to_witch(true)


func _is_insignificant_resize(next_size: Vector2) -> bool:
	if _last_layout_size.x <= 0.0 or _last_layout_size.y <= 0.0:
		return false
	return absf(next_size.x - _last_layout_size.x) < _LAYOUT_SIZE_EPSILON \
		and absf(next_size.y - _last_layout_size.y) < _LAYOUT_SIZE_EPSILON


func _sync_board_dimensions() -> void:
	if _match3_board == null:
		return
	_match3_board.clamp_grid_dimensions()
	_grid_cols = _match3_board.grid_width
	_grid_rows = _match3_board.grid_height


func _fit_cell_size() -> void:
	var visible_cols := mini(VISIBLE_COLS, _grid_cols)
	var sizing_rows := _grid_rows
	var gap := float(Match3Board.GRID_GAP)
	var avail_w := size.x
	var avail_h := size.y
	var max_w := int(floor((avail_w - gap * float(visible_cols - 1)) / float(visible_cols)))
	var max_h := int(floor((avail_h - gap * float(sizing_rows - 1)) / float(sizing_rows)))
	var next_size := clampi(mini(max_w, max_h), Match3Board.MIN_CELL_SIZE, Match3Board.MAX_CELL_SIZE)
	if _cell_size > 0 and absi(next_size - _cell_size) <= 1:
		return
	_cell_size = next_size
	var actor_h := float(_cell_size) * _ACTOR_HEIGHT_RATIO
	if _witch:
		_witch.setup_sprite_height(actor_h)
	if _wolf:
		_wolf.setup_sprite_height(actor_h)


func _board_stride() -> float:
	if _match3_board != null:
		return float(_match3_board.cell_size + Match3Board.GRID_GAP)
	return float(_cell_size + Match3Board.GRID_GAP)


func _board_width_px() -> float:
	if _match3_board != null and _match3_board.is_board_ready():
		return _match3_board.get_board_pixel_size().x
	return _axis_span_cols()


func _board_vertical_offset() -> float:
	var total_span := _axis_span_rows(_grid_rows)
	var slack := maxf(0.0, size.y - total_span)
	if _match3_board != null and _match3_board.rising_tiles_enabled:
		return slack
	return slack * 0.5


func _apply_board_vertical_offset() -> void:
	if _match3_board == null:
		return
	_match3_board.position = Vector2(0.0, _board_vertical_offset())


func _visible_col_span() -> int:
	return mini(VISIBLE_COLS, _grid_cols)


func _scroll_col_for_witch_col(witch_col: int) -> int:
	var visible_cols := _visible_col_span()
	var max_scroll := maxi(0, _grid_cols - visible_cols)
	var lead_col := visible_cols >> 1
	return clampi(witch_col - lead_col, 0, max_scroll)


func _update_scroll_col_from_witch() -> void:
	_scroll_col = _scroll_col_for_witch_col(_witch_pos.x)


func _needs_horizontal_scroll() -> bool:
	return _grid_cols > _visible_col_span()


func _scroll_x_for_scroll_col(col: int) -> float:
	if col <= 0:
		return 0.0
	if not _needs_horizontal_scroll():
		return 0.0
	var stride := _board_stride()
	var board_w := _board_width_px()
	var target := -float(col) * stride
	var min_x := mini(0.0, size.x - board_w)
	return clampf(target, min_x, 0.0)


func _scroll_x_for_witch_col(witch_col: int) -> float:
	return _scroll_x_for_scroll_col(_scroll_col_for_witch_col(witch_col))


func _camera_target() -> Vector2:
	return Vector2(_scroll_x_for_scroll_col(_scroll_col), 0.0)


func _sync_camera_to_witch(instant: bool = true) -> void:
	if _scroll_root == null:
		return
	_apply_board_vertical_offset()
	_update_scroll_col_from_witch()
	var target := _camera_target()
	_grid_origin = Vector2(target.x, _match3_board.position.y)
	if instant or absf(target.x - _scroll_root.position.x) < 0.5:
		_kill_scroll_tween()
		_scroll_root.position = target
		sync_board_play_window()
		return
	_kill_scroll_tween()
	_scroll_tween = create_tween()
	_scroll_tween.tween_property(_scroll_root, "position", target, _SCROLL_PAN_DURATION)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_scroll_tween.finished.connect(_on_scroll_pan_finished, CONNECT_ONE_SHOT)


func _on_scroll_pan_finished() -> void:
	sync_board_play_window()


func _kill_scroll_tween() -> void:
	if _scroll_tween != null and _scroll_tween.is_valid():
		_scroll_tween.kill()
	_scroll_tween = null


func _await_scroll_pan() -> void:
	if _scroll_tween != null and _scroll_tween.is_valid():
		await _scroll_tween.finished


func _refresh_scroll_layout(animate: bool = false) -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_sync_actor_visuals()
	var target_x := _scroll_x_for_scroll_col(_scroll_col_for_witch_col(_witch_pos.x))
	var needs_pan := absf(target_x - _scroll_root.position.x) >= 0.5
	_sync_camera_to_witch(not animate or not needs_pan)
	sync_board_play_window()
	_build_overlay()
	if animate and needs_pan:
		await _await_scroll_pan()


func _position_board() -> void:
	if _match3_board == null:
		return
	var area := get_board_refit_size()
	if area.x > 0.0 and area.y > 0.0 and not _match3_board.is_busy() and not _chase_busy:
		_match3_board.refit_to_area(area, _cell_size)
		_sync_camera_to_witch(true)


func _build_overlay() -> void:
	if _overlay_layer == null:
		return
	for child in _overlay_layer.get_children():
		if child != _exit_marker:
			child.queue_free()
	if _exit_marker and _match3_board.is_board_ready():
		if _endless_mode:
			_exit_marker.visible = false
		else:
			var exit_top: Vector2 = _actor_world_pos(_exit_pos)
			var marker_w := float(_cell_size)
			_exit_marker.position = exit_top + Vector2(-marker_w * 0.5, -marker_w * 0.15)
			_exit_marker.size = Vector2(marker_w, marker_w * 0.35)
			_exit_marker.color = _EXIT_COLOR
			_exit_marker.visible = true
	if _endless_mode:
		_build_distance_ticks()


func _sync_actor_visuals() -> void:
	if not _actors_ready:
		_hide_actors()
		return
	_validate_actor_position(true)
	if _wolf_spawned:
		_validate_actor_position(false)
	if _witch:
		_witch.visible = true
		_snap_actor_visual(true)
	if _wolf and _wolf_spawned:
		_wolf.visible = true
		_snap_actor_visual(false)


func _actor_world_pos(pos: Vector2i) -> Vector2:
	if _has_gem_at(pos):
		return _match3_board.get_cell_top_center(pos)
	return _match3_board.get_cell_foot_center(pos)


func _on_player_move_committed() -> void:
	if not _round_active:
		return
	_pending_turns += 1


func skip_turn() -> void:
	if not _round_active:
		return
	_pending_turns += 1
	_try_run_chase_turns()


func can_skip_turn() -> bool:
	return _round_active


## True when the witch's next chase beat must punch (no legal walk-forward step).
func witch_needs_punch() -> bool:
	if not _round_active or _match3_board == null:
		return false
	_sync_board_dimensions()
	var action := _resolve_punch_action(_witch_pos, true)
	return action.target.x >= 0


func _on_board_busy_changed(is_busy: bool) -> void:
	if not is_busy:
		_try_run_chase_turns()


func _try_run_chase_turns() -> void:
	if _chase_busy or not _round_active:
		return
	if _match3_board.is_busy():
		return
	if _pending_turns <= 0:
		return
	_run_chase_turns_async()


func _run_chase_turns_async() -> void:
	var gen: int = _chase_generation
	_chase_busy = true
	chase_action_state_changed.emit()
	while _pending_turns > 0 and gen == _chase_generation and _round_active:
		while _match3_board.is_busy() and gen == _chase_generation:
			await _match3_board.board_busy_changed
		if gen != _chase_generation:
			break
		_pending_turns -= 1
		await _advance_one_turn(gen)
		if gen != _chase_generation:
			break
		await _match3_board.run_pending_playability_recovery()
	_chase_busy = false
	chase_action_state_changed.emit()
	if gen == _chase_generation:
		_try_run_chase_turns()


func _advance_one_turn(generation: int) -> void:
	if generation != _chase_generation or not _round_active:
		return
	await _match3_board.process_mushroom_turn()
	if generation != _chase_generation or not _round_active:
		return
	await _match3_board.process_bramble_turn()
	if generation != _chase_generation or not _round_active:
		return
	_chase_turn += 1
	_refresh_wolf_countdown()
	_maybe_spawn_wolf()
	if generation != _chase_generation or not _round_active:
		return
	_begin_actor_turn(true)
	await _apply_actor_gravity(generation, true)
	if generation != _chase_generation or not _round_active:
		return
	await _advance_actor_right(generation, true)
	if generation != _chase_generation or not _round_active:
		return
	await _apply_actor_gravity(generation, true)
	if generation != _chase_generation or not _round_active:
		return
	if _wolf_spawned:
		_validate_actor_position(false)
		if _wolf_can_move():
			_begin_actor_turn(false)
			await _apply_actor_gravity(generation, false)
			if generation != _chase_generation or not _round_active:
				return
			await _advance_actor_right(generation, false)
			if generation != _chase_generation or not _round_active:
				return
	_check_end_state()
	if generation != _chase_generation or not _round_active:
		return
	await _match3_board.process_rising_tiles_turn()


func _refresh_wolf_countdown() -> void:
	if _wolf_countdown_label == null:
		return
	var turns_left := maxi(0, _wolf_spawn_turn - _chase_turn)
	var should_animate := false
	var label_text := ""

	if turns_left <= 0:
		label_text = "The Wolf Is Here"
		should_animate = _displayed_countdown_turns != 0
		_displayed_countdown_turns = 0
	elif _wolf_spawned:
		_wolf_countdown_label.visible = false
		return
	else:
		label_text = "The wolf will enter in %d turns" % turns_left
		should_animate = _displayed_countdown_turns >= 0 and turns_left < _displayed_countdown_turns
		_displayed_countdown_turns = turns_left

	_wolf_countdown_label.visible = true
	_wolf_countdown_label.text = label_text
	if should_animate:
		_pulse_countdown_label()


func _pulse_countdown_label() -> void:
	if _wolf_countdown_label == null:
		return
	_kill_countdown_pulse_tween()
	var label := _wolf_countdown_label
	label.modulate = Color.WHITE
	label.add_theme_font_size_override("font_size", _COUNTDOWN_BASE_FONT_SIZE)
	_countdown_pulse_tween = create_tween()
	_countdown_pulse_tween.set_trans(Tween.TRANS_SINE)
	_countdown_pulse_tween.tween_property(
		label, "modulate", Color(1.5, 1.25, 1.2, 1.0), 0.16
	).set_ease(Tween.EASE_OUT)
	_countdown_pulse_tween.parallel().tween_method(
		func(size: float) -> void:
			label.add_theme_font_size_override("font_size", int(size)),
		float(_COUNTDOWN_BASE_FONT_SIZE),
		float(_COUNTDOWN_PULSE_FONT_SIZE),
		0.18
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_countdown_pulse_tween.chain().tween_property(label, "modulate", Color.WHITE, 0.2).set_ease(Tween.EASE_IN)
	_countdown_pulse_tween.parallel().tween_method(
		func(size: float) -> void:
			label.add_theme_font_size_override("font_size", int(size)),
		float(_COUNTDOWN_PULSE_FONT_SIZE),
		float(_COUNTDOWN_BASE_FONT_SIZE),
		0.2
	)


func _kill_countdown_pulse_tween() -> void:
	if _countdown_pulse_tween != null and _countdown_pulse_tween.is_valid():
		_countdown_pulse_tween.kill()
	_countdown_pulse_tween = null


func _maybe_spawn_wolf() -> void:
	if _wolf_spawned or _chase_turn < _wolf_spawn_turn:
		return
	_wolf_spawned = true
	_wolf_pos = _find_spawn_cell(0)
	_validate_actor_position(false)
	_snap_actor_visual(false)
	if _wolf:
		_wolf.visible = true


func _wolf_can_move() -> bool:
	return _wolf_spawned and _chase_turn > _wolf_spawn_turn


func _apply_actor_gravity(generation: int, is_witch: bool) -> void:
	while generation == _chase_generation and _round_active:
		var on_surface := _is_column_surface_cell(_actor_grid_pos(is_witch))
		if on_surface and _actor_visual_offset_ok(is_witch):
			return
		if on_surface:
			await _settle_actor_visual_to_grid(is_witch, generation)
			return
		var before := _actor_grid_pos(is_witch)
		var moved := await _correct_actor_one_step(is_witch, generation, true, false)
		if not moved or _actor_grid_pos(is_witch) == before:
			return


func _advance_actor_right(generation: int, is_witch: bool) -> void:
	await _await_actor_move_idle(is_witch)
	if generation != _chase_generation:
		return
	await _ensure_actor_on_surface(is_witch, generation)
	if generation != _chase_generation:
		return
	_sync_actor_to_surface_stand(is_witch)
	var from_pos := _actor_grid_pos(is_witch)
	if not _is_column_surface_cell(from_pos):
		return
	var next := _pick_right_step(from_pos, is_witch)
	if next != from_pos:
		if not _can_actor_step_to(is_witch, from_pos, next):
			return
		await _animate_actor_step_to(is_witch, next, generation, true)
		return
	if not await _execute_punch(generation, is_witch):
		return


func _ensure_actor_on_surface(is_witch: bool, generation: int) -> void:
	while generation == _chase_generation and _round_active:
		var pos := _actor_grid_pos(is_witch)
		if _is_column_surface_cell(pos) and _actor_visual_offset_ok(is_witch):
			return
		if _is_column_surface_cell(pos):
			await _settle_actor_visual_to_grid(is_witch, generation)
			return
		var before := pos
		var moved := await _correct_actor_one_step(is_witch, generation, true, false)
		if not moved or _actor_grid_pos(is_witch) == before:
			return


func _execute_punch(generation: int, is_witch: bool) -> bool:
	var actor_pos := _witch_pos if is_witch else _wolf_pos
	var action := _resolve_punch_action(actor_pos, is_witch)
	if action.target.x < 0:
		return false
	var actor: ChaseActor = _witch if is_witch else _wolf
	if actor == null:
		return false
	var home: Vector2 = _actor_world_pos(actor_pos)
	var lunge: Vector2 = _punch_lunge_offset(action.direction)
	var facing: ChaseActor.Facing = _punch_facing(action.direction)
	var impact: Vector2 = home + lunge
	await actor.punch_bounce(home, lunge, facing)
	if generation != _chase_generation:
		return false
	ChasePunchVfx.play_burst(_scroll_root, impact, lunge)
	sync_board_play_window()
	await _match3_board.punch_destroy_at(action.target)
	if generation != _chase_generation:
		return false
	await _settle_actor_after_punch(generation, is_witch, action.direction)
	return true


func _settle_actor_after_punch(generation: int, is_witch: bool, punch_dir: PunchDir) -> void:
	if generation != _chase_generation or punch_dir != PunchDir.DOWN:
		return
	var pos := _actor_grid_pos(is_witch)
	var target := _stand_cell_in_column(pos.x)
	if target.x < 0 or target == pos:
		return
	if not _can_actor_step_to(is_witch, pos, target):
		return
	var actor: ChaseActor = _witch if is_witch else _wolf
	if actor == null:
		return
	_sync_board_dimensions()
	var facing: ChaseActor.Facing = _facing_for_step(pos, target)
	var end_pos: Vector2 = _actor_world_pos(target)
	var stride := float(_cell_size + Match3Board.GRID_GAP)
	var duration := clampf(0.28 + actor.position.distance_to(end_pos) / maxf(stride, 1.0) * 0.18, 0.28, 0.52)
	await actor.walk_to(end_pos, facing, duration)
	if generation != _chase_generation:
		return
	_consume_vertical_delta(is_witch, pos, target)
	_set_actor_grid_pos(is_witch, target, true)


func _punch_lunge_offset(direction: PunchDir) -> Vector2:
	var stride := float(_cell_size + Match3Board.GRID_GAP)
	var dist := stride * _PUNCH_LUNGE_RATIO
	if direction == PunchDir.DOWN:
		return Vector2(0.0, dist)
	return Vector2(dist, 0.0)


func _punch_facing(direction: PunchDir) -> ChaseActor.Facing:
	if direction == PunchDir.DOWN:
		return ChaseActor.Facing.FORWARD
	return ChaseActor.Facing.RIGHT


func _resolve_punch_action(actor_pos: Vector2i, is_witch: bool) -> PunchAction:
	var action := PunchAction.new()
	actor_pos = _plan_actor_surface_pos(is_witch)
	if not _is_column_surface_cell(actor_pos):
		var corrected := _stand_cell_in_column(actor_pos.x)
		if corrected.x >= 0:
			actor_pos = corrected

	# 2+ gems here, empty gap ahead — punch down (don't step onto invisible floor).
	var below := _punch_target_below(actor_pos)
	if _must_punch_before_empty_gap(actor_pos):
		return _apply_down_punch(action, below)

	# Rules 1–3: within one level — walk, not punch.
	if _pick_right_step(actor_pos, is_witch) != actor_pos:
		return action

	var next_x: int = actor_pos.x + 1
	if next_x >= _grid_cols:
		return _apply_down_punch(action, below)

	var next_stand := _stand_cell_in_column(next_x)
	var dy: int = _level_delta_to_next(actor_pos)
	var elev_drop: int = _elevation_drop_to_next(actor_pos)

	# Rule 4: 2+ sigil levels lower ahead — punch down (e.g. 3-stack → 1-stack).
	if elev_drop > _max_vertical_jump_for(is_witch) or dy > _max_vertical_jump_for(is_witch):
		return _apply_down_punch(action, below)

	# Rule 5: too high to walk onto (grid and/or sigil elevation) — punch surface ahead.
	var step_cost := _vertical_step_cost(actor_pos, next_stand)
	if step_cost > _max_vertical_jump_for(is_witch) and _has_gem_at(next_stand):
		action.target = next_stand
		action.direction = PunchDir.RIGHT
		return action

	# Blocked same-level gem ahead — break it forward.
	if dy == 0 and _has_gem_at(next_stand):
		action.target = next_stand
		action.direction = PunchDir.RIGHT
		return action

	# Empty column ahead within jump range — walk, not punch.
	if _is_empty_column(next_x) and absi(dy) <= _max_vertical_jump_for(is_witch):
		return action

	if dy > 0:
		return _apply_down_punch(action, below)

	return action


func _apply_down_punch(action: PunchAction, target: Vector2i) -> PunchAction:
	if target.x >= 0:
		action.target = target
		action.direction = PunchDir.DOWN
	return action


func _punch_target_below(actor_pos: Vector2i) -> Vector2i:
	if _has_gem_at(actor_pos):
		return actor_pos
	var top_row := _top_gem_row_in_column(actor_pos.x)
	if top_row >= 0 and _has_gem_at(Vector2i(actor_pos.x, top_row)):
		return Vector2i(actor_pos.x, top_row)
	for y in range(actor_pos.y + 1, _grid_rows):
		if _has_gem_at(Vector2i(actor_pos.x, y)):
			return Vector2i(actor_pos.x, y)
	return Vector2i(-1, -1)


func _walk_witch_to(target: Vector2i, generation: int) -> void:
	if generation != _chase_generation:
		return
	_sync_actor_to_surface_stand(true)
	var from_pos := _actor_grid_pos(true)
	if from_pos == target and _is_column_surface_cell(target) and _actor_visual_offset_ok(true):
		return
	if not _is_column_surface_cell(target):
		return
	if not _can_actor_step_to(true, from_pos, target):
		return
	await _animate_actor_step_to(true, target, generation, true)


func _kill_actor_move_tween() -> void:
	if _actor_move_tween != null and _actor_move_tween.is_valid():
		_actor_move_tween.kill()
	_actor_move_tween = null
	if _witch:
		_witch.end_walk()


func _await_actor_move_idle(is_witch: bool) -> void:
	if is_witch:
		if _actor_move_tween != null and _actor_move_tween.is_valid():
			await _actor_move_tween.finished
	elif _wolf:
		await _wolf.await_move_finished()


func _tween_witch_move(end_pos: Vector2, scroll_end: Vector2, facing: ChaseActor.Facing, duration: float = -1.0) -> void:
	if _witch == null or _scroll_root == null:
		return
	_kill_actor_move_tween()
	_kill_scroll_tween()
	_witch.begin_walk(facing)
	var start_pos := _witch.position
	if duration < 0.0:
		duration = clampf(0.22 + start_pos.distance_to(end_pos) / 48.0 * 0.16, 0.22, 0.45)
	_actor_move_tween = create_tween().bind_node(self).set_parallel(true)
	var move := _actor_move_tween.tween_property(_witch, "position", end_pos, duration)
	if end_pos.y > start_pos.y + 0.5:
		move.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	elif end_pos.y < start_pos.y - 0.5:
		move.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		move.set_trans(Tween.TRANS_LINEAR)
	_actor_move_tween.tween_property(_scroll_root, "position", scroll_end, duration)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await _actor_move_tween.finished
	_actor_move_tween = null
	_witch.end_walk()
	_scroll_root.position = scroll_end
	sync_board_play_window()


func _animate_actor_step_to(is_witch: bool, target: Vector2i, generation: int, consume_vertical: bool = true) -> void:
	if generation != _chase_generation:
		return
	var actor_pos := _actor_grid_pos(is_witch)
	if target == actor_pos:
		return
	if not _can_actor_step_to(is_witch, actor_pos, target):
		return
	var dx: int = target.x - actor_pos.x
	_sync_board_dimensions()
	var facing: ChaseActor.Facing = _facing_for_step(actor_pos, target)
	var end_pos: Vector2 = _actor_world_pos(target)
	if is_witch:
		var end_scroll_col := _scroll_col_for_witch_col(target.x)
		var scroll_end := Vector2(_scroll_x_for_scroll_col(end_scroll_col), 0.0)
		await _tween_witch_move(end_pos, scroll_end, facing)
		if generation != _chase_generation:
			return
		if consume_vertical:
			_consume_vertical_delta(true, actor_pos, target)
		_set_actor_grid_pos(true, target, true)
		if dx != 0:
			_scroll_col = end_scroll_col
			sync_board_play_window()
			_on_witch_advanced_column()
			_build_overlay()
		else:
			sync_board_play_window()
		return
	await _wolf.walk_to(end_pos, facing)
	if generation != _chase_generation:
		return
	if consume_vertical:
		_consume_vertical_delta(false, actor_pos, target)
	_set_actor_grid_pos(false, target, true)
	_update_scroll_col_from_witch()
	sync_board_play_window()
	_build_overlay()


func _actor_visual_offset_sq(is_witch: bool) -> float:
	var actor: ChaseActor = _witch if is_witch else _wolf
	if actor == null:
		return 0.0
	var expected: Vector2 = _actor_world_pos(_actor_grid_pos(is_witch))
	return actor.position.distance_squared_to(expected)


func _actor_visual_offset_ok(is_witch: bool) -> bool:
	var threshold := maxf(16.0, float(_cell_size) * 0.45)
	return _actor_visual_offset_sq(is_witch) <= threshold * threshold


func _settle_actor_visual_to_grid(is_witch: bool, generation: int) -> void:
	if generation != _chase_generation or _actor_visual_offset_ok(is_witch):
		return
	var pos := _actor_grid_pos(is_witch)
	var expected: Vector2 = _actor_world_pos(pos)
	if is_witch:
		var facing := ChaseActor.Facing.FORWARD
		if expected.y < _witch.position.y:
			facing = ChaseActor.Facing.BACKWARD
		elif absf(expected.x - _witch.position.x) > 0.5:
			facing = ChaseActor.Facing.RIGHT if expected.x > _witch.position.x else ChaseActor.Facing.LEFT
		await _tween_witch_move(expected, _scroll_root.position, facing)
		return
	var facing := ChaseActor.Facing.FORWARD
	if expected.y < _wolf.position.y:
		facing = ChaseActor.Facing.BACKWARD
	elif absf(expected.x - _wolf.position.x) > 0.5:
		facing = ChaseActor.Facing.RIGHT if expected.x > _wolf.position.x else ChaseActor.Facing.LEFT
	await _wolf.walk_to(expected, facing)


func _walk_wolf_to(target: Vector2i, generation: int) -> void:
	if generation != _chase_generation:
		return
	_sync_actor_to_surface_stand(false)
	var from_pos := _actor_grid_pos(false)
	if from_pos == target and _is_column_surface_cell(target) and _actor_visual_offset_ok(false):
		return
	if not _is_column_surface_cell(target):
		return
	if not _can_actor_step_to(false, from_pos, target):
		return
	await _animate_actor_step_to(false, target, generation, true)


func _pick_right_step(from_pos: Vector2i, is_witch: bool) -> Vector2i:
	if not _is_column_surface_cell(from_pos):
		return from_pos
	var next_x: int = from_pos.x + 1
	if next_x >= _grid_cols:
		return from_pos
	if _must_punch_before_empty_gap(from_pos):
		return from_pos
	var next_stand := _stand_cell_in_column(next_x)
	if next_stand.x < 0:
		return from_pos
	var max_jump := _max_vertical_jump_for(is_witch)
	if _elevation_drop_to_next(from_pos) > max_jump:
		return from_pos
	# One row toward the next column surface per forward step (not a full jump to stand).
	var row_dy: int = clampi(next_stand.y - from_pos.y, -max_jump, max_jump)
	var target := Vector2i(next_x, from_pos.y + row_dy)
	if target.x == from_pos.x:
		return from_pos
	if not _can_actor_step_to(is_witch, from_pos, target):
		return from_pos
	if not _is_empty_column(next_x):
		var step_cost := _vertical_step_cost(from_pos, target)
		if step_cost > max_jump:
			return from_pos
		if not _is_forward_chase_step(from_pos, target) and step_cost > _vertical_budget_remaining(is_witch):
			return from_pos
	return target


func _is_column_surface_cell(pos: Vector2i) -> bool:
	if pos.x < 0 or pos.x >= _grid_cols or pos.y < 0 or pos.y >= _grid_rows:
		return false
	var gem_row := _top_gem_row_in_column(pos.x)
	if gem_row >= 0:
		return pos.y == gem_row and _has_gem_at(pos)
	return pos.y == _ground_row()


func _validate_actor_position(is_witch: bool) -> void:
	_snap_actor_toward_surface_sync(is_witch)


func _snap_actor_toward_surface_sync(is_witch: bool) -> void:
	while not _is_column_surface_cell(_actor_grid_pos(is_witch)):
		if not _correct_actor_one_step_sync(is_witch):
			return


func _correct_actor_toward_surface(is_witch: bool, generation: int, animated: bool) -> void:
	while generation == _chase_generation or generation < 0:
		if _is_column_surface_cell(_actor_grid_pos(is_witch)):
			return
		var moved := false
		if animated:
			moved = await _correct_actor_one_step(is_witch, generation, true)
		else:
			moved = _correct_actor_one_step_sync(is_witch)
		if not moved:
			return
		if not animated:
			continue
		if generation < 0 or generation != _chase_generation:
			return


func _correct_actor_one_step_sync(is_witch: bool, consume_vertical: bool = false) -> bool:
	var pos := _actor_grid_pos(is_witch)
	if _is_column_surface_cell(pos):
		return false
	var stand := _stand_cell_in_column(pos.x)
	if stand.x < 0:
		return false
	var target := _one_row_toward_stand(pos, stand)
	if target == pos or not _can_actor_step_to(is_witch, pos, target):
		return false
	_set_actor_grid_pos(is_witch, target, true)
	if consume_vertical:
		_consume_vertical_delta(is_witch, pos, target)
	_snap_actor_visual(is_witch)
	return true


func _correct_actor_one_step(is_witch: bool, generation: int, animated: bool, consume_vertical: bool = false) -> bool:
	if not animated or generation < 0:
		return _correct_actor_one_step_sync(is_witch, consume_vertical)
	var pos := _actor_grid_pos(is_witch)
	if _is_column_surface_cell(pos):
		return false
	var stand := _stand_cell_in_column(pos.x)
	if stand.x < 0:
		return false
	var target := _one_row_toward_stand(pos, stand)
	if target == pos or not _can_actor_step_to(is_witch, pos, target):
		return false
	await _animate_actor_step_to(is_witch, target, generation, consume_vertical)
	return _actor_grid_pos(is_witch) == target


func _one_row_toward_stand(pos: Vector2i, stand: Vector2i) -> Vector2i:
	if pos.x != stand.x:
		return pos
	if pos.y > stand.y:
		return Vector2i(pos.x, pos.y - 1)
	if pos.y < stand.y:
		return Vector2i(pos.x, pos.y + 1)
	return pos


func _actor_grid_pos(is_witch: bool) -> Vector2i:
	return _witch_pos if is_witch else _wolf_pos


func _set_actor_grid_pos(is_witch: bool, pos: Vector2i, force: bool = false) -> void:
	if not force and _chase_busy:
		var current := _actor_grid_pos(is_witch)
		var max_jump := _max_vertical_jump_for(is_witch)
		if absi(pos.x - current.x) > MAX_HORIZONTAL_STEP:
			pos.x = current.x + clampi(pos.x - current.x, -1, 1)
		if absi(pos.y - current.y) > max_jump:
			pos.y = current.y + clampi(pos.y - current.y, -max_jump, max_jump)
	if is_witch:
		_witch_pos = pos
	else:
		_wolf_pos = pos


func _snap_actor_visual(is_witch: bool) -> void:
	var actor: ChaseActor = _witch if is_witch else _wolf
	if actor == null:
		return
	var pos := _actor_grid_pos(is_witch)
	if not is_witch:
		actor.modulate = _WOLF_COLOR
	actor.set_cell_position(_actor_world_pos(pos), ChaseActor.Facing.RIGHT)


func _has_gem_at(pos: Vector2i) -> bool:
	if pos.y < 0 or pos.y >= _grid_rows:
		return false
	var gem: int = _match3_board.get_gem_at(pos)
	return gem != Match3Board.EMPTY and gem != Match3Board.LAVA_GEM


func _facing_for_step(from: Vector2i, to: Vector2i) -> ChaseActor.Facing:
	if to.x > from.x:
		return ChaseActor.Facing.RIGHT
	if to.x < from.x:
		return ChaseActor.Facing.LEFT
	if to.y < from.y:
		return ChaseActor.Facing.BACKWARD
	return ChaseActor.Facing.FORWARD


func _check_end_state() -> void:
	if not _endless_mode and _witch_pos == _exit_pos:
		_round_active = false
		level_won.emit()
		return
	if _wolf_spawned and _wolf_pos == _witch_pos:
		_round_active = false
		level_lost.emit()


func _on_witch_advanced_column() -> void:
	if not _endless_mode:
		return
	_award_distance_score()
	distance_updated.emit(get_distance_meters())
	_maybe_extend_endless_grid()


func _award_distance_score() -> void:
	var meters := get_distance_meters()
	while _distance_score_awarded_m < meters:
		_distance_score_awarded_m += METERS_PER_COLUMN
		distance_score_awarded.emit(METERS_PER_COLUMN)


func _maybe_extend_endless_grid() -> void:
	if _extending_grid or _match3_board == null:
		return
	var cols_remaining := _grid_cols - 1 - _witch_pos.x
	if cols_remaining > ENDLESS_EXTEND_TRIGGER_COLS:
		return
	_extending_grid = true
	var extended := _match3_board.extend_chase_columns(_endless_extend_chunk)
	_extending_grid = false
	if not extended:
		return
	_sync_board_dimensions()
	_exit_pos = _find_exit_cell()
	_position_board()
	_sync_actor_visuals()
	_build_overlay()


func _build_distance_ticks() -> void:
	if _overlay_layer == null or _match3_board == null:
		return
	var bounds := _camera_visible_column_bounds()
	var tick_color := Color(0.72, 0.88, 0.7, 0.95)
	for col in range(bounds.x, bounds.y + 1):
		var meters := col * METERS_PER_COLUMN
		if meters <= 0 or meters % DISTANCE_TICK_INTERVAL_M != 0:
			continue
		var ground := _stand_cell_in_column(col)
		if ground.x < 0:
			continue
		var base_pos: Vector2 = _actor_world_pos(ground)
		var tick := ColorRect.new()
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tick.color = tick_color
		var tick_w := maxf(2.0, float(_cell_size) * 0.08)
		var tick_h := maxf(8.0, float(_cell_size) * 0.22)
		tick.size = Vector2(tick_w, tick_h)
		tick.position = base_pos + Vector2(-tick_w * 0.5, tick_h * 0.15)
		_overlay_layer.add_child(tick)
		var label := Label.new()
		label.text = "%dm" % meters
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size", maxi(10, int(float(_cell_size) * 0.22)))
		label.add_theme_color_override("font_color", Color(0.86, 0.96, 0.84, 1.0))
		label.add_theme_color_override("font_outline_color", Color(0.08, 0.14, 0.1, 0.9))
		label.add_theme_constant_override("outline_size", 2)
		label.position = base_pos + Vector2(-float(_cell_size) * 0.35, tick_h * 0.45)
		_overlay_layer.add_child(label)
