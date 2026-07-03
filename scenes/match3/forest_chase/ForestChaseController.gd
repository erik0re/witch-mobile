class_name ForestChaseController
extends Control

signal level_won
signal level_lost
signal intro_finished
signal chase_action_state_changed

enum PunchDir { RIGHT, DOWN }

class PunchAction:
	var target: Vector2i = Vector2i(-1, -1)
	var direction: PunchDir = PunchDir.RIGHT

const _WOLF_COLOR := Color(0.55, 0.18, 0.14, 1.0)
const _EXIT_COLOR := Color(0.35, 0.78, 0.42, 1.0)
const VISIBLE_COLS := 7
const WOLF_SPAWN_TURN := 4
const MAX_VERTICAL_STEP := 1
const CHASE_GRID_ROWS := 10
const _PUNCH_LUNGE_RATIO := 0.38
const _SCROLL_PAN_DURATION := 0.28
const _ACTOR_HEIGHT_RATIO := 1.2
const _COUNTDOWN_BASE_FONT_SIZE := 18
const _COUNTDOWN_PULSE_FONT_SIZE := 30

@onready var _match3_board: Match3Board = %Match3Board
@onready var _witch: ChaseActor = %WitchActor
@onready var _wolf: ChaseActor = %WolfActor
@onready var _overlay_layer: Control = %ChaseOverlay
@onready var _exit_marker: ColorRect = %ExitMarker
@onready var _wolf_countdown_label: Label = %WolfCountdownLabel

var _scroll_root: Node2D
var _scroll_tween: Tween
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


func _ready() -> void:
	_setup_scroll_root()
	resized.connect(_layout_arena)
	_match3_board.move_committed.connect(_on_player_move_committed)
	_match3_board.board_busy_changed.connect(_on_board_busy_changed)
	call_deferred("_layout_arena")


func _setup_scroll_root() -> void:
	if _scroll_root != null:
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


func reset_chase() -> void:
	_actors_ready = false
	_hide_actors()
	_chase_generation += 1
	_chase_busy = false
	_pending_turns = 0
	_chase_turn = 0
	_wolf_spawned = false
	_displayed_countdown_turns = -1
	_kill_countdown_pulse_tween()
	_round_active = true
	_kill_scroll_tween()
	_scroll_col = 0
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
	_witch_pos = _ground_spawn_cell(0)
	_wolf_pos = _ground_spawn_cell(0)
	_exit_pos = Vector2i(_grid_cols - 1, _ground_row())


func _ground_row() -> int:
	return maxi(0, _grid_rows - 1)


func _exit_row() -> int:
	return _ground_row()


func _ground_spawn_cell(col: int) -> Vector2i:
	return Vector2i(col, _ground_row())


func _column_top_cell(col: int) -> Vector2i:
	var row := _top_stand_row_in_column(col)
	if row < 0:
		row = 0
	return Vector2i(col, row)


func set_round_active(active: bool) -> void:
	_round_active = active


func is_intro_playing() -> bool:
	return false


func is_chase_busy() -> bool:
	return _chase_busy


func sync_layout_from_board_refit() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_fit_cell_size()
	_sync_camera_to_witch(true)
	_build_overlay()
	_sync_actor_visuals()


func setup_start() -> void:
	_witch_pos = _ground_spawn_cell(0)
	_hide_wolf()
	_layout_arena()
	_actors_ready = true
	_sync_actor_visuals()
	_refresh_scroll_layout()
	_refresh_wolf_countdown()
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
	var bounds := _camera_visible_column_bounds()
	_match3_board.set_playable_column_range(bounds.x, bounds.y)


func _camera_visible_column_bounds() -> Vector2i:
	if size.x <= 0.0 or _grid_cols <= 0:
		return Vector2i(0, mini(_visible_col_span() - 1, _grid_cols - 1))
	var stride := _board_stride()
	var cell_w := float(_cell_size)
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
		min_col = _scroll_col
		max_col = mini(_scroll_col + _visible_col_span() - 1, _grid_cols - 1)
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
	_sync_board_dimensions()
	_exit_pos = Vector2i(_grid_cols - 1, _exit_row())
	_fit_cell_size()
	_position_board()
	_build_overlay()
	_sync_actor_visuals()
	_sync_camera_to_witch(true)


func _sync_board_dimensions() -> void:
	if _match3_board == null:
		return
	_match3_board.clamp_grid_dimensions()
	_grid_cols = _match3_board.grid_width
	_grid_rows = _match3_board.grid_height


func _fit_cell_size() -> void:
	var visible_cols := mini(VISIBLE_COLS, _grid_cols)
	var gap := float(Match3Board.GRID_GAP)
	var avail_w := size.x
	var avail_h := size.y
	var max_w := int(floor((avail_w - gap * float(visible_cols - 1)) / float(visible_cols)))
	var max_h := int(floor((avail_h - gap * float(_grid_rows - 1)) / float(_grid_rows)))
	_cell_size = clampi(mini(max_w, max_h), Match3Board.MIN_CELL_SIZE, Match3Board.MAX_CELL_SIZE)
	_match3_board.size = Vector2(_axis_span_cols(), _axis_span_rows(_grid_rows))
	var actor_h := float(_cell_size) * _ACTOR_HEIGHT_RATIO
	if _witch:
		_witch.setup_sprite_height(actor_h)
	if _wolf:
		_wolf.setup_sprite_height(actor_h)
	_sync_camera_to_witch(true)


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
	return maxf(0.0, (size.y - total_span) * 0.5)


func _apply_board_vertical_offset() -> void:
	if _match3_board == null:
		return
	_match3_board.position = Vector2(0.0, _board_vertical_offset())


func _visible_col_span() -> int:
	return mini(VISIBLE_COLS, _grid_cols)


func _scroll_col_for_witch_col(witch_col: int) -> int:
	var visible_cols := _visible_col_span()
	var max_scroll := maxi(0, _grid_cols - visible_cols)
	var lead_col := visible_cols / 2
	return clampi(witch_col - lead_col, 0, max_scroll)


func _update_scroll_col_from_witch() -> void:
	_scroll_col = _scroll_col_for_witch_col(_witch_pos.x)


func _needs_horizontal_scroll() -> bool:
	return _grid_cols > _visible_col_span()


func _scroll_x_for_scroll_col(col: int) -> float:
	if not _needs_horizontal_scroll():
		return 0.0
	var stride := _board_stride()
	var board_w := _board_width_px()
	var target := -float(col) * stride
	return maxf(size.x - board_w, target)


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
		var exit_top: Vector2 = _actor_world_pos(_exit_pos)
		var marker_w := float(_cell_size)
		_exit_marker.position = exit_top + Vector2(-marker_w * 0.5, -marker_w * 0.15)
		_exit_marker.size = Vector2(marker_w, marker_w * 0.35)
		_exit_marker.color = _EXIT_COLOR
		_exit_marker.visible = true


func _sync_actor_visuals() -> void:
	if not _actors_ready:
		_hide_actors()
		return
	if _witch:
		_witch.visible = true
		_witch.set_cell_position(_actor_world_pos(_witch_pos), ChaseActor.Facing.RIGHT)
	if _wolf and _wolf_spawned:
		_wolf.modulate = _WOLF_COLOR
		_wolf.set_cell_position(_actor_world_pos(_wolf_pos), ChaseActor.Facing.RIGHT)


func _actor_world_pos(pos: Vector2i) -> Vector2:
	return _match3_board.get_cell_top_center(pos)


func _on_player_move_committed() -> void:
	if not _round_active:
		return
	_pending_turns += 1


func skip_turn() -> void:
	if not _round_active or _chase_busy:
		return
	if _match3_board.is_busy():
		return
	_pending_turns += 1
	_try_run_chase_turns()


func can_skip_turn() -> bool:
	return _round_active and not _chase_busy and not _match3_board.is_busy()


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
	_chase_turn += 1
	_refresh_wolf_countdown()
	_maybe_spawn_wolf()
	if generation != _chase_generation or not _round_active:
		return
	await _apply_actor_gravity(_witch_pos, generation, true)
	if generation != _chase_generation or not _round_active:
		return
	await _advance_actor_right(generation, true)
	if generation != _chase_generation or not _round_active:
		return
	await _apply_actor_gravity(_witch_pos, generation, true)
	if generation != _chase_generation or not _round_active:
		return
	if _wolf_can_move():
		await _apply_actor_gravity(_wolf_pos, generation, false)
		if generation != _chase_generation or not _round_active:
			return
		await _advance_actor_right(generation, false)
		if generation != _chase_generation or not _round_active:
			return
	_check_end_state()


func _refresh_wolf_countdown() -> void:
	if _wolf_countdown_label == null:
		return
	var turns_left := maxi(0, WOLF_SPAWN_TURN - _chase_turn)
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
	if _wolf_spawned or _chase_turn < WOLF_SPAWN_TURN:
		return
	_wolf_spawned = true
	_wolf_pos = _ground_spawn_cell(0)
	if _wolf:
		_wolf.visible = true
		_wolf.modulate = _WOLF_COLOR
		_wolf.set_cell_position(_actor_world_pos(_wolf_pos), ChaseActor.Facing.RIGHT)


func _wolf_can_move() -> bool:
	return _wolf_spawned and _chase_turn > WOLF_SPAWN_TURN


func _apply_actor_gravity(actor_pos: Vector2i, generation: int, is_witch: bool) -> void:
	var pos := _witch_pos if is_witch else _wolf_pos
	if _has_gem_at(pos):
		return
	var target := _fall_target_in_column(pos)
	if target == pos:
		return
	if is_witch:
		await _walk_witch_to(target, generation)
	else:
		await _walk_wolf_to(target, generation)


func _fall_target_in_column(from: Vector2i) -> Vector2i:
	for y in range(from.y + 1, _grid_rows):
		if _has_gem_at(Vector2i(from.x, y)):
			return Vector2i(from.x, y)
	return Vector2i(from.x, _grid_rows - 1)


func _advance_actor_right(generation: int, is_witch: bool) -> void:
	var from_pos := _witch_pos if is_witch else _wolf_pos
	var next := _pick_right_step(from_pos)
	if next != from_pos:
		if is_witch:
			await _walk_witch_to(next, generation)
		else:
			await _walk_wolf_to(next, generation)
		return
	await _execute_punch(generation, is_witch)


func _execute_punch(generation: int, is_witch: bool) -> void:
	var actor_pos := _witch_pos if is_witch else _wolf_pos
	var action := _resolve_punch_action(actor_pos)
	if action.target.x < 0:
		return
	var actor: ChaseActor = _witch if is_witch else _wolf
	if actor == null:
		return
	var home: Vector2 = _actor_world_pos(actor_pos)
	var lunge: Vector2 = _punch_lunge_offset(action.direction)
	var facing: ChaseActor.Facing = _punch_facing(action.direction)
	var impact: Vector2 = home + lunge
	await actor.punch_bounce(home, lunge, facing)
	if generation != _chase_generation:
		return
	ChasePunchVfx.play_burst(_scroll_root, impact, lunge)
	sync_board_play_window()
	await _match3_board.punch_destroy_at(action.target)
	if generation != _chase_generation:
		return
	await _apply_actor_gravity(actor_pos, generation, is_witch)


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


func _resolve_punch_action(actor_pos: Vector2i) -> PunchAction:
	var action := PunchAction.new()
	var next_x: int = actor_pos.x + 1
	if next_x < _grid_cols:
		var top_row: int = _top_stand_row_in_column(next_x)
		if top_row >= 0 and top_row - actor_pos.y > MAX_VERTICAL_STEP:
			action.target = _punch_target_below(actor_pos)
			if action.target.x >= 0:
				action.direction = PunchDir.DOWN
				return action
	var forward: Vector2i = _punch_target_in_front(actor_pos)
	if forward.x >= 0:
		action.target = forward
		action.direction = PunchDir.RIGHT
		return action
	action.target = _punch_target_below(actor_pos)
	if action.target.x >= 0:
		action.direction = PunchDir.DOWN
	return action


func _punch_target_below(actor_pos: Vector2i) -> Vector2i:
	for y in range(actor_pos.y + 1, _grid_rows):
		if _has_gem_at(Vector2i(actor_pos.x, y)):
			return Vector2i(actor_pos.x, y)
	return Vector2i(-1, -1)


func _punch_target_in_front(actor_pos: Vector2i) -> Vector2i:
	var col: int = actor_pos.x + 1
	if col >= _grid_cols:
		return Vector2i(-1, -1)
	if _has_gem_at(Vector2i(col, actor_pos.y)):
		return Vector2i(col, actor_pos.y)
	var top_row := _top_stand_row_in_column(col)
	if top_row >= 0 and _has_gem_at(Vector2i(col, top_row)):
		return Vector2i(col, top_row)
	return Vector2i(-1, -1)


func _walk_witch_to(target: Vector2i, generation: int) -> void:
	if generation != _chase_generation or target == _witch_pos:
		return
	var facing: ChaseActor.Facing = _facing_for_step(_witch_pos, target)
	var end_pos: Vector2 = _actor_world_pos(target)
	var end_scroll_col := _scroll_col_for_witch_col(target.x)
	var scroll_end := Vector2(_scroll_x_for_scroll_col(end_scroll_col), 0.0)
	await _tween_witch_move(end_pos, scroll_end, facing)
	if generation != _chase_generation:
		return
	_witch_pos = target
	_scroll_col = end_scroll_col
	sync_board_play_window()
	_build_overlay()


func _tween_witch_move(end_pos: Vector2, scroll_end: Vector2, facing: ChaseActor.Facing) -> void:
	if _witch == null or _scroll_root == null:
		return
	_kill_scroll_tween()
	_witch.begin_walk(facing)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_witch, "position", end_pos, 0.24).set_trans(Tween.TRANS_LINEAR)
	tween.tween_property(_scroll_root, "position", scroll_end, 0.24)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	_witch.end_walk()
	_scroll_root.position = scroll_end
	sync_board_play_window()


func _walk_wolf_to(target: Vector2i, generation: int) -> void:
	if generation != _chase_generation or target == _wolf_pos:
		return
	var facing: ChaseActor.Facing = _facing_for_step(_wolf_pos, target)
	await _wolf.walk_to(_actor_world_pos(target), facing)
	if generation != _chase_generation:
		return
	_wolf_pos = target
	_update_scroll_col_from_witch()
	sync_board_play_window()
	_build_overlay()


func _pick_right_step(from_pos: Vector2i) -> Vector2i:
	var next_x: int = from_pos.x + 1
	if next_x >= _grid_cols:
		return from_pos
	var surface_y := _column_surface_stand_row(next_x)
	var dy := clampi(surface_y - from_pos.y, -MAX_VERTICAL_STEP, MAX_VERTICAL_STEP)
	var target := Vector2i(next_x, from_pos.y + dy)
	if _can_step_right(from_pos, target):
		return target
	return from_pos


func _can_step_right(from: Vector2i, to: Vector2i) -> bool:
	if to.x != from.x + 1:
		return false
	if absi(to.y - from.y) > MAX_VERTICAL_STEP:
		return false
	if not _can_stand(from):
		return false
	return _is_column_surface_cell(to)


func _column_surface_stand_row(x: int) -> int:
	return _top_stand_row_in_column(x)


func _is_column_surface_cell(pos: Vector2i) -> bool:
	if not _can_stand(pos):
		return false
	if not _has_gem_at(pos):
		return pos.y == _ground_row()
	if pos.y <= 0:
		return true
	return not _has_gem_at(Vector2i(pos.x, pos.y - 1))


func _top_stand_row_in_column(x: int) -> int:
	if x < 0 or x >= _grid_cols:
		return -1
	for y in range(_grid_rows):
		if _has_gem_at(Vector2i(x, y)):
			return y
	return _grid_rows - 1


func _can_stand(pos: Vector2i) -> bool:
	if pos.x < 0 or pos.x >= _grid_cols or pos.y < 0 or pos.y >= _grid_rows:
		return false
	if _has_gem_at(pos):
		return true
	return pos.y == _grid_rows - 1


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
	if _witch_pos == _exit_pos:
		_round_active = false
		level_won.emit()
		return
	if _wolf_spawned and _wolf_pos == _witch_pos:
		_round_active = false
		level_lost.emit()
