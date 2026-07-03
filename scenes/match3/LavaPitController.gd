class_name LavaPitController
extends Control

signal level_won
signal level_lost

const MIN_CHAMBER_ROWS := 6

enum PitState { RUNNING, DRAINING, WON, LOST }

const _TEX_IDLE: Texture2D = preload("res://assets/characters/walk/front_2.png")
const _TEX_LOST: Texture2D = preload("res://assets/characters/walk/back_2.png")
const _LAVA_COLOR := Color(1.0, 0.48, 0.08, 0.95)
const _WALL_COLOR := Color(0.34, 0.3, 0.28, 1.0)
const _LAVA_MOVE_DURATION := 0.22

const LAVA_MICRO_POUR_BATCH := 3

@export var lava_pour_interval: float = 0.38
@export var lava_ticks_per_move: int = 10
@export var gravity_interval: float = 0.28
@export var drain_interval: float = 0.48
@export var drain_fall_duration: float = 0.58

@onready var _outer_border: Control = %OuterBorder
@onready var _chamber_layer: Control = %ChamberLayer
@onready var _witch: Sprite2D = %WitchSprite
@onready var _match3_board: Match3Board = %Match3Board

var _state: PitState = PitState.RUNNING
var _physics: LavaPhysicsGrid = LavaPhysicsGrid.new()
var _lava_views: Array = []
var _wall_views: Array = []
var _cell_size := 40
var _grid_cols := 6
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


func _ready() -> void:
	resized.connect(_layout_pit)
	_match3_board.lava_refill_enabled = true
	_match3_board.show_cell_backgrounds = false
	_match3_board.drain_path_opened.connect(_on_drain_path_opened)
	_match3_board.move_committed.connect(_on_player_move)
	if _outer_border:
		_outer_border.visible = false
	call_deferred("_layout_pit")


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
	set_process(true)
	_set_witch_scared(false)
	_match3_board.cancel_lava_animations()
	_layout_pit()


func _cancel_pit_animations() -> void:
	_drain_busy = false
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
	match _state:
		PitState.RUNNING:
			_process_running(delta)
		PitState.DRAINING:
			_process_draining(delta)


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


func _process_draining(delta: float) -> void:
	if _drain_busy:
		return
	_drain_timer += delta
	if _drain_timer < drain_interval:
		return
	_drain_timer = 0.0
	_run_drain_step()


func _run_drain_step() -> void:
	if _drain_column < 0:
		_finish_drain_win()
		return
	var board_lava := _match3_board.peek_bottom_lava_in_column(_drain_column)
	if board_lava.x >= 0:
		_drain_board_lava_async(board_lava)
		return
	var chamber_cell := _physics.peek_bottom_blob_in_column(_drain_column)
	if chamber_cell.x >= 0:
		_drain_chamber_lava_async(chamber_cell)
		return
	_finish_drain_win()


func _drain_board_lava_async(pos: Vector2i) -> void:
	var gen := _pit_generation
	_drain_busy = true
	await _match3_board.animate_lava_fall_out(pos, drain_fall_duration)
	if gen != _pit_generation:
		_drain_busy = false
		return
	_match3_board.settle_lava_in_column(_drain_column)
	_match3_board.refresh_lava_visuals()
	_drain_busy = false


func _drain_chamber_lava_async(cell: Vector2i) -> void:
	var gen := _pit_generation
	_drain_busy = true
	_physics.remove_blob(cell)
	var macro := LavaMicro.macro_cell(cell)
	var sub := Vector2i(cell.x % LavaMicro.STRIDE, cell.y % LavaMicro.STRIDE)
	var sub_idx := LavaMicro.sub_index(sub.x, sub.y)
	var view: ColorRect = null
	if macro.y < _lava_views.size() and macro.x < _lava_views[macro.y].size():
		view = _lava_views[macro.y][macro.x][sub_idx] as ColorRect
	var square := _micro_square_rect(macro.x, macro.y, sub.x, sub.y)
	if view:
		view.visible = true
		var fall := float((_chamber_rows - macro.y + _play_rows + 2) * _cell_size)
		var duration := drain_fall_duration
		if gen == _pit_generation and is_instance_valid(view):
			var tween := create_tween().bind_node(self)
			tween.set_parallel(true)
			tween.tween_property(view, "position:y", view.position.y + fall, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tween.tween_property(view, "modulate:a", 0.0, duration)
			await tween.finished
		if gen != _pit_generation:
			_drain_busy = false
			return
		if is_instance_valid(view):
			view.visible = false
			view.modulate = Color(1.0, 1.0, 1.0, 1.0)
			view.position = square.position
			view.size = square.size
	_sync_chamber_visuals()
	_drain_busy = false


func _finish_drain_win() -> void:
	_state = PitState.WON
	set_process(false)


func _on_drain_path_opened() -> void:
	_begin_drain()


func _begin_drain() -> void:
	if _state != PitState.RUNNING:
		return
	_state = PitState.DRAINING
	_drain_column = _match3_board.get_drain_column()
	_drain_timer = 0.0
	_drain_busy = false
	_match3_board.settle_lava_in_column(_drain_column)
	_match3_board.refresh_lava_visuals()
	_sync_chamber_visuals()
	_announce_win_when_board_idle()


func _announce_win_when_board_idle() -> void:
	if _win_announced:
		return
	_wait_for_board_idle_then_win()


func _wait_for_board_idle_then_win() -> void:
	var gen := _pit_generation
	while _match3_board.is_busy() or _match3_board.is_lava_animating():
		if gen != _pit_generation:
			return
		await get_tree().process_frame
	if gen != _pit_generation or _win_announced:
		return
	await get_tree().process_frame
	if gen != _pit_generation or _win_announced:
		return
	_win_announced = true
	level_won.emit()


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


func _layout_pit() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_sync_board_dimensions_from_exports()
	if _outer_border:
		_outer_border.visible = false
	var border := float(Match3Board.GRID_GAP)
	var avail_w := size.x - border * 2.0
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
	_position_witch()
	_sync_chamber_visuals()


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
	_witch.texture = _TEX_IDLE
	var stride_x := float(_cell_size + Match3Board.GRID_GAP)
	var ledge_x := float(_grid_cols - 2) * stride_x
	var ledge_y := float(_witch_row * _cell_size)
	var center := _grid_origin + Vector2(ledge_x + float(_cell_size), ledge_y + _cell_size * 0.35)
	_witch.position = center
	var tex_size := _TEX_IDLE.get_size()
	if tex_size.y > 0.0:
		var fit := (float(_cell_size) * 2.2) / tex_size.y
		_witch.scale = Vector2(fit, fit)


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
					lava.position = square.position
					lava.size = square.size
					lava.visible = false
					lava.mouse_filter = Control.MOUSE_FILTER_IGNORE
					_chamber_layer.add_child(lava)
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
							view.position = square.position
							view.size = square.size
			if macro_y < _wall_views.size() and macro_x < _wall_views[macro_y].size():
				_wall_views[macro_y][macro_x].visible = false


func _set_witch_scared(scared: bool) -> void:
	if _witch:
		_witch.texture = _TEX_LOST if scared else _TEX_IDLE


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
