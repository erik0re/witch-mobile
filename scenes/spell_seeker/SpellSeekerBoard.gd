class_name SpellSeekerBoard
extends Control

signal chain_submitted(tile_count: int, points: int, gold_tile_count: int)
signal selection_changed()
signal curse_defeat_triggered()

const MIN_CHAIN_LENGTH := 3
const POINTS_PER_TILE := 100
const DOUBLE_CLICK_MS := 400
const CELL_GAP := 4
const MATCH_FLASH_DURATION := 0.12
const MATCH_POP_DURATION := 0.18
const MATCH_FLASH_SCALE := 1.14
const FALL_ANIM_DURATION_PER_CELL := 0.11
const FALL_ANIM_MIN := 0.2

const TILE_LIGHT := Color(0.93, 0.86, 0.68, 1.0)
const TILE_DARK := Color(0.8, 0.72, 0.54, 1.0)
const TILE_BORDER := Color(0.55, 0.42, 0.28, 1.0)
const SELECTED_TILE := Color(0.74, 0.58, 0.9, 1.0)
const SELECTED_BORDER := Color(0.88, 0.78, 0.98, 1.0)
const INVALID_TILE := Color(0.88, 0.32, 0.32, 1.0)
const INVALID_BORDER := Color(0.95, 0.5, 0.5, 1.0)
const INVALID_FLASH_DURATION := 0.35
const MATCH_FLASH_COLOR := Color(1.35, 1.28, 1.05, 1.0)
const CHAIN_LINE_COLOR := Color(0.9, 0.78, 1.0, 0.95)
const CHAIN_LINE_WIDTH := 5.0
const CURSED_TILE_LIGHT := Color(0.5, 0.26, 0.58, 1.0)
const CURSED_TILE_DARK := Color(0.42, 0.2, 0.48, 1.0)
const CURSED_BORDER := Color(0.78, 0.42, 0.88, 1.0)
const CURSED_FONT := Color(0.98, 0.88, 1.0, 1.0)
const GOLD_TILE_LIGHT := Color(0.98, 0.88, 0.38, 1.0)
const GOLD_TILE_DARK := Color(0.9, 0.74, 0.22, 1.0)
const GOLD_BORDER := Color(1.0, 0.92, 0.45, 1.0)
const GOLD_FONT := Color(0.28, 0.16, 0.04, 1.0)
const GOLD_SCORE_MULTIPLIERS := {
	1: 4,
	2: 7,
	3: 10,
}
const MAX_GOLD_TILES_ON_BOARD := 5

@export var grid_cols := 6
@export var grid_rows := 7
@export var number_min := 1
@export var number_max := 4
@export var initial_cursed_count := 1
@export var shuffle_max_new_cursed := 3

var _points_per_tile := POINTS_PER_TILE
var _curses_enabled := true
var _gold_tiles_enabled := false
var _gold_spawn_roll_max := 3
var _tile_mode: SpellSeekerConfig.TileMode = SpellSeekerConfig.TileMode.NUMBERS
var _grid: Array[int] = []
var _cursed: Array[bool] = []
var _gold: Array[bool] = []
var _buttons: Array[Button] = []
var _selected: Array[Vector2i] = []
var _tile_layer: Control
var _line_overlay: Control
var _cell_size := 48
var _input_enabled := true
var _busy := false
var _last_click_time := 0
var _last_click_cell := Vector2i(-1, -1)
var _invalid_flash_cell := Vector2i(-999, -999)
var _invalid_flash_tween: Tween
var _rng := RandomNumberGenerator.new()
var _active_tween: Tween


func _ready() -> void:
	_tile_layer = Control.new()
	_tile_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tile_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_tile_layer)

	_line_overlay = Control.new()
	_line_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_line_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line_overlay.z_index = 1
	_line_overlay.draw.connect(_draw_chain_lines)
	add_child(_line_overlay)

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_fit_cells)
	call_deferred("reset_board")


func is_busy() -> bool:
	return _busy


func set_input_enabled(enabled: bool) -> void:
	_input_enabled = enabled and not _busy


func apply_config(config: SpellSeekerConfig) -> void:
	if config == null:
		return
	_tile_mode = config.tile_mode
	grid_cols = config.grid_cols
	grid_rows = config.grid_rows
	number_min = config.number_min
	number_max = config.number_max
	_points_per_tile = maxi(1, config.points_per_tile)
	_curses_enabled = config.curses_enabled
	initial_cursed_count = config.initial_cursed_count if config.curses_enabled else 0
	shuffle_max_new_cursed = config.shuffle_max_new_cursed if config.curses_enabled else 0
	_gold_tiles_enabled = config.gold_tiles_enabled
	_gold_spawn_roll_max = maxi(1, config.gold_spawn_roll_max)


func get_points_per_tile() -> int:
	return _points_per_tile


func get_selection_gold_count() -> int:
	return _count_gold_in_cells(_selected)


func get_selection_score_multiplier() -> int:
	return _gold_score_multiplier(_count_gold_in_cells(_selected))


func gold_score_multiplier_for_count(gold_count: int) -> int:
	return _gold_score_multiplier(gold_count)


func reset_board() -> void:
	_kill_tween()
	_busy = false
	_selected.clear()
	_build_grid_data()
	_rebuild_buttons()
	_ensure_playable_board()
	_reset_all_tile_positions()
	_refresh_visuals()
	selection_changed.emit()


func shuffle_board() -> void:
	if _busy:
		return
	_selected.clear()
	for y in grid_rows:
		for x in grid_cols:
			if not _is_cursed(x, y):
				_set_cell(x, y, _random_value())
	if _curses_enabled:
		_add_shuffle_curses()
	_ensure_playable_board()
	_reset_all_tile_positions()
	_refresh_all_button_text()
	_refresh_visuals()
	selection_changed.emit()


func get_selection_values() -> Array[int]:
	var values: Array[int] = []
	for cell in _selected:
		values.append(_get_cell(cell.x, cell.y))
	return values


func get_selection_points() -> int:
	if not is_selection_valid():
		return 0
	var base_points := _selected.size() * _points_per_tile
	return base_points * _gold_score_multiplier(_count_gold_in_cells(_selected))


func is_selection_valid() -> bool:
	return _is_valid_numbers_chain(get_selection_values())


func submit_selection() -> bool:
	if _busy or not _input_enabled or not is_selection_valid():
		return false
	_resolve_chain()
	return true


func _resolve_chain() -> void:
	_busy = true
	set_input_enabled(false)
	var cells := _selected.duplicate()
	var cleared := cells.size()
	var gold_count := _count_gold_in_cells(cells)
	var points := cleared * _points_per_tile * _gold_score_multiplier(gold_count)
	_selected.clear()
	_refresh_visuals()
	selection_changed.emit()
	if _line_overlay != null:
		_line_overlay.queue_redraw()
	_resolve_chain_async(cells, cleared, points, gold_count)


func _resolve_chain_async(
	cells: Array[Vector2i], cleared: int, points: int, gold_count: int
) -> void:
	await _animate_match_clear(cells)
	_clear_cells(cells)
	var gravity_moves := _compute_gravity_moves()
	_apply_gravity_to_grid()
	await _animate_gravity_moves(gravity_moves)
	_sync_tiles_after_gravity(gravity_moves)
	var refill_spawns := _compute_refill_spawns()
	for spawn in refill_spawns:
		_set_cell(spawn.x, spawn.to_y, spawn.value)
		_set_cursed(spawn.x, spawn.to_y, false)
		_set_gold(spawn.x, spawn.to_y, false)
	await _animate_refill_spawns(refill_spawns)
	if _gold_tiles_enabled:
		_maybe_spawn_gold_after_cast()
	var curse_defeat := false
	if _curses_enabled:
		await _advance_cursed_tiles()
		curse_defeat = _has_cursed_on_bottom_row()
	_sync_board_state()
	_refresh_visuals()
	_busy = false
	set_input_enabled(true)
	chain_submitted.emit(cleared, points, gold_count)
	if curse_defeat:
		curse_defeat_triggered.emit()
	selection_changed.emit()


func _build_grid_data() -> void:
	_grid.clear()
	_cursed.clear()
	_gold.clear()
	_grid.resize(grid_cols * grid_rows)
	_cursed.resize(grid_cols * grid_rows)
	_gold.resize(grid_cols * grid_rows)
	for i in _grid.size():
		_grid[i] = _random_value()
		_cursed[i] = false
		_gold[i] = false
	if _curses_enabled:
		_spawn_initial_curses()


func _rebuild_buttons() -> void:
	for button in _buttons:
		button.queue_free()
	_buttons.clear()
	for y in grid_rows:
		for x in grid_cols:
			var button := Button.new()
			button.focus_mode = Control.FOCUS_NONE
			button.text = _tile_label(x, y)
			var cell := Vector2i(x, y)
			button.pressed.connect(_on_tile_pressed.bind(cell))
			_tile_layer.add_child(button)
			_buttons.append(button)
	call_deferred("_fit_cells")


func _fit_cells() -> void:
	if _buttons.is_empty() or size.x <= 0.0 or size.y <= 0.0:
		return
	var cell_w := floori((size.x - (grid_cols - 1) * CELL_GAP) / float(grid_cols))
	var cell_h := floori((size.y - (grid_rows - 1) * CELL_GAP) / float(grid_rows))
	_cell_size = maxi(36, mini(cell_w, cell_h))
	_reset_all_tile_positions()
	if _line_overlay != null:
		_line_overlay.queue_redraw()


func _cell_origin(x: int, y: int) -> Vector2:
	return Vector2(x * (_cell_size + CELL_GAP), y * (_cell_size + CELL_GAP))


func _reset_all_tile_positions() -> void:
	_sync_board_state()


func _on_tile_pressed(cell: Vector2i) -> void:
	if not _input_enabled or _busy:
		return
	var now := Time.get_ticks_msec()
	var is_double := cell == _last_click_cell and now - _last_click_time <= DOUBLE_CLICK_MS
	_last_click_time = now
	_last_click_cell = cell

	if not _selected.is_empty() and cell == _selected[0] and is_double:
		_selected.clear()
		_dismiss_invalid_flash()
		_refresh_visuals()
		selection_changed.emit()
		return

	if _selected.is_empty():
		_selected = [cell]
	elif _is_cell_in_selection(cell):
		_truncate_selection_to(cell)
	elif _is_adjacent(_selected[-1], cell):
		if _is_valid_step(_selected[-1], cell):
			_selected.append(cell)
		else:
			_show_invalid_cell(cell)
			_refresh_visuals()
			selection_changed.emit()
			return
	else:
		_selected = [cell]

	_dismiss_invalid_flash()
	_refresh_visuals()
	selection_changed.emit()


func _is_cell_in_selection(cell: Vector2i) -> bool:
	for selected_cell in _selected:
		if selected_cell == cell:
			return true
	return false


func _truncate_selection_to(cell: Vector2i) -> void:
	var idx := -1
	for i in range(_selected.size()):
		if _selected[i] == cell:
			idx = i
			break
	if idx < 0:
		return
	var truncated: Array[Vector2i] = []
	for i in range(idx + 1):
		truncated.append(_selected[i])
	_selected = truncated


func _show_invalid_cell(cell: Vector2i) -> void:
	if _invalid_flash_tween != null and _invalid_flash_tween.is_valid():
		_invalid_flash_tween.kill()
	_invalid_flash_cell = cell
	_refresh_visuals()
	_invalid_flash_tween = create_tween()
	_invalid_flash_tween.tween_interval(INVALID_FLASH_DURATION)
	_invalid_flash_tween.tween_callback(_clear_invalid_flash)


func _clear_invalid_flash() -> void:
	_invalid_flash_cell = Vector2i(-999, -999)
	_refresh_visuals()


func _dismiss_invalid_flash() -> void:
	if _invalid_flash_tween != null and _invalid_flash_tween.is_valid():
		_invalid_flash_tween.kill()
	_invalid_flash_cell = Vector2i(-999, -999)


func _is_adjacent(a: Vector2i, b: Vector2i) -> bool:
	var dx := absi(a.x - b.x)
	var dy := absi(a.y - b.y)
	return dx <= 1 and dy <= 1 and (dx + dy) > 0


func _is_valid_step(from_cell: Vector2i, to_cell: Vector2i) -> bool:
	return absi(_get_cell(to_cell.x, to_cell.y) - _get_cell(from_cell.x, from_cell.y)) == 1


func _is_valid_numbers_chain(values: Array[int]) -> bool:
	if values.size() < MIN_CHAIN_LENGTH:
		return false
	for i in range(1, values.size()):
		if absi(values[i] - values[i - 1]) != 1:
			return false
	return true


func _clear_cells(cells: Array[Vector2i]) -> void:
	for cell in cells:
		_set_cell(cell.x, cell.y, -1)
		_set_cursed(cell.x, cell.y, false)
		_set_gold(cell.x, cell.y, false)


func _compute_gravity_moves() -> Array:
	var moves: Array = []
	for x in grid_cols:
		moves.append_array(_compute_gravity_moves_for_column(x))
	return moves


func _compute_gravity_moves_for_column(x: int) -> Array:
	var tiles: Array = []
	for y in grid_rows:
		var value := _get_cell(x, y)
		if value >= 0:
			tiles.append({
				"from_y": y, "value": value,
				"cursed": _is_cursed(x, y), "gold": _is_gold(x, y)
			})
	var slots: Array[int] = []
	for y in range(grid_rows - 1, -1, -1):
		slots.append(y)
	var moves: Array = []
	var count := mini(tiles.size(), slots.size())
	for i in range(count):
		var entry: Dictionary = tiles[tiles.size() - 1 - i]
		var from_y: int = entry.from_y
		var to_y: int = slots[i]
		if from_y != to_y:
			moves.append({
				"x": x, "from_y": from_y, "to_y": to_y,
				"value": entry.value, "cursed": entry.cursed, "gold": entry.gold
			})
	return moves


func _apply_gravity_to_grid() -> void:
	for x in grid_cols:
		var entries: Array = []
		for y in grid_rows:
			var value := _get_cell(x, y)
			if value >= 0:
				entries.append({
					"value": value, "cursed": _is_cursed(x, y), "gold": _is_gold(x, y)
				})
		for y in grid_rows:
			_set_cell(x, y, -1)
			_set_cursed(x, y, false)
			_set_gold(x, y, false)
		var write_y := grid_rows - 1
		for i in range(entries.size() - 1, -1, -1):
			var entry: Dictionary = entries[i]
			_set_cell(x, write_y, entry.value)
			_set_cursed(x, write_y, entry.cursed)
			_set_gold(x, write_y, entry.gold)
			write_y -= 1


func _compute_refill_spawns() -> Array:
	var spawns: Array = []
	for x in grid_cols:
		for y in grid_rows:
			if _get_cell(x, y) < 0:
				spawns.append({"x": x, "to_y": y, "value": _random_value(), "cursed": false})
	return spawns


func _animate_match_clear(cells: Array[Vector2i]) -> void:
	if cells.is_empty():
		return
	_kill_tween()
	var targets: Array[Button] = []
	for cell in cells:
		targets.append(_button_at(cell.x, cell.y))
	_active_tween = create_tween().set_parallel(true)
	for button in targets:
		button.visible = true
		button.modulate = Color.WHITE
		button.scale = Vector2.ONE
		button.pivot_offset = Vector2.ZERO
		button.z_index = 2
		_active_tween.tween_property(
			button, "scale", Vector2(MATCH_FLASH_SCALE, MATCH_FLASH_SCALE), MATCH_FLASH_DURATION
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_active_tween.tween_property(
			button, "modulate", MATCH_FLASH_COLOR, MATCH_FLASH_DURATION
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await _active_tween.finished
	_active_tween = null

	_active_tween = create_tween().set_parallel(true)
	for button in targets:
		_active_tween.tween_property(button, "modulate:a", 0.0, MATCH_POP_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_active_tween.tween_property(
			button, "scale", Vector2(0.5, 0.5), MATCH_POP_DURATION
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await _active_tween.finished
	_active_tween = null

	for button in targets:
		button.visible = false
		button.scale = Vector2.ONE
		button.modulate = Color.WHITE
		button.z_index = 0


func _prepare_gravity_visuals(moves: Array) -> void:
	var moving_sources: Dictionary = {}
	var moving_dests: Dictionary = {}
	var affected_cols: Dictionary = {}
	for move in moves:
		var source := Vector2i(move.x, move.from_y)
		var dest := Vector2i(move.x, move.to_y)
		moving_sources[source] = true
		moving_dests[dest] = true
		affected_cols[move.x] = true

	for x_key in affected_cols.keys():
		var x: int = x_key
		for y in grid_rows:
			var cell := Vector2i(x, y)
			if moving_sources.has(cell):
				continue
			var button := _button_at(x, y)
			if moving_dests.has(cell):
				button.visible = false
				continue
			var value := _get_cell(x, y)
			if value < 0:
				button.visible = false
			else:
				button.text = _tile_display_text(x, y, false)
				button.visible = true
				button.position = _cell_origin(x, y)
				button.scale = Vector2.ONE
				button.modulate = Color.WHITE
				button.pivot_offset = Vector2.ZERO
				button.z_index = 0
				_apply_tile_style_flags(
					button, false, _is_cursed(x, y), _is_gold(x, y), (x + y) % 2 == 0
				)


func _animate_gravity_moves(moves: Array) -> void:
	if moves.is_empty():
		return
	_kill_tween()
	_prepare_gravity_visuals(moves)
	var fall_sources: Dictionary = {}
	for move in moves:
		fall_sources[Vector2i(move.x, move.from_y)] = true

	_active_tween = create_tween().set_parallel(true)
	for move in moves:
		var x: int = move.x
		var from_y: int = move.from_y
		var to_y: int = move.to_y
		var value: int = move.value
		var is_cursed: bool = move.get("cursed", false)
		var is_gold: bool = move.get("gold", false)
		var button := _button_at(x, from_y)
		button.text = _format_tile_text(value, is_cursed, is_gold)
		button.visible = true
		button.modulate = Color.WHITE
		button.scale = Vector2.ONE
		button.pivot_offset = Vector2.ZERO
		button.z_index = 2
		button.position = _cell_origin(x, from_y)
		_apply_tile_style_flags(button, false, is_cursed, is_gold, (x + from_y) % 2 == 0)
		var target := _cell_origin(x, to_y)
		var duration := maxf(FALL_ANIM_MIN, absi(to_y - from_y) * FALL_ANIM_DURATION_PER_CELL)
		_active_tween.tween_property(button, "position", target, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if to_y != from_y:
			var dest_key := Vector2i(x, to_y)
			if fall_sources.has(dest_key):
				continue
			var dest_button := _button_at(x, to_y)
			dest_button.visible = false
	await _active_tween.finished
	_active_tween = null


func _sync_tiles_after_gravity(moves: Array) -> void:
	var source_cells: Dictionary = {}
	for move in moves:
		source_cells[Vector2i(move.x, move.from_y)] = true
	_sync_board_state()
	for key in source_cells.keys():
		if _get_cell(key.x, key.y) < 0:
			_button_at(key.x, key.y).visible = false


func _sync_board_state() -> void:
	for y in grid_rows:
		for x in grid_cols:
			var button := _button_at(x, y)
			var value := _get_cell(x, y)
			button.position = _cell_origin(x, y)
			button.scale = Vector2.ONE
			button.modulate = Color.WHITE
			button.pivot_offset = Vector2.ZERO
			button.z_index = 0
			button.custom_minimum_size = Vector2(_cell_size, _cell_size)
			button.size = Vector2(_cell_size, _cell_size)
			if value < 0:
				button.text = ""
				button.visible = false
	_refresh_visuals()


func _animate_refill_spawns(spawns: Array) -> void:
	if spawns.is_empty():
		return
	_kill_tween()
	_active_tween = create_tween().set_parallel(true)
	for spawn in spawns:
		var x: int = spawn.x
		var to_y: int = spawn.to_y
		var value: int = spawn.value
		var button := _button_at(x, to_y)
		button.text = str(value)
		button.visible = true
		button.modulate = Color.WHITE
		button.scale = Vector2.ONE
		button.pivot_offset = Vector2.ZERO
		button.z_index = 2
		_apply_tile_style_flags(button, false, false, false, (x + to_y) % 2 == 0)
		var target := _cell_origin(x, to_y)
		var start_y := to_y - grid_rows
		button.position = _cell_origin(x, start_y)
		var duration := maxf(FALL_ANIM_MIN, absi(to_y - start_y) * FALL_ANIM_DURATION_PER_CELL)
		_active_tween.tween_property(button, "position", target, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _active_tween.finished
	_active_tween = null


func _refresh_all_button_text() -> void:
	_sync_board_state()


func _refresh_visuals() -> void:
	for y in grid_rows:
		for x in grid_cols:
			var button := _button_at(x, y)
			var cell := Vector2i(x, y)
			var value := _get_cell(x, y)
			if value < 0:
				continue
			var selected := _is_cell_in_selection(cell)
			button.text = _tile_display_text(x, y, selected)
			button.visible = true
			button.modulate = Color.WHITE
			_apply_tile_style(button, cell, selected)
	if _line_overlay != null:
		_line_overlay.queue_redraw()


func _apply_tile_style(button: Button, cell: Vector2i, selected: bool) -> void:
	var value := _get_cell(cell.x, cell.y)
	if value < 0:
		return
	if cell == _invalid_flash_cell:
		_apply_invalid_tile_style(button)
		return
	_apply_tile_style_flags(
		button,
		selected,
		_is_cursed(cell.x, cell.y),
		_is_gold(cell.x, cell.y),
		(cell.x + cell.y) % 2 == 0,
	)


func _apply_invalid_tile_style(button: Button) -> void:
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(6)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.bg_color = INVALID_TILE
	style.border_color = INVALID_BORDER
	button.add_theme_color_override("font_color", Color(0.15, 0.1, 0.08, 1.0))
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", style)
	button.add_theme_stylebox_override("pressed", style)
	button.add_theme_font_size_override("font_size", 20)


func _apply_tile_style_flags(
	button: Button,
	selected: bool,
	cursed: bool,
	gold: bool,
	light_square: bool,
) -> void:
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(6)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	if selected:
		style.bg_color = SELECTED_TILE
		style.border_color = SELECTED_BORDER
		style.set_content_margin_all(2)
		button.add_theme_color_override("font_color", Color(0.15, 0.1, 0.08, 1.0))
	elif cursed:
		if light_square:
			style.bg_color = CURSED_TILE_LIGHT
		else:
			style.bg_color = CURSED_TILE_DARK
		style.border_color = CURSED_BORDER
		button.add_theme_color_override("font_color", CURSED_FONT)
	elif gold:
		if light_square:
			style.bg_color = GOLD_TILE_LIGHT
		else:
			style.bg_color = GOLD_TILE_DARK
		style.border_color = GOLD_BORDER
		button.add_theme_color_override("font_color", GOLD_FONT)
	elif light_square:
		style.bg_color = TILE_LIGHT
		style.border_color = TILE_BORDER
		button.add_theme_color_override("font_color", Color(0.15, 0.1, 0.08, 1.0))
	else:
		style.bg_color = TILE_DARK
		style.border_color = TILE_BORDER
		button.add_theme_color_override("font_color", Color(0.15, 0.1, 0.08, 1.0))
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", style)
	button.add_theme_stylebox_override("pressed", style)
	button.add_theme_font_size_override("font_size", 20)


func _draw_chain_lines() -> void:
	if _selected.size() < 2:
		return
	for i in range(_selected.size() - 1):
		var from := _cell_center_local(_selected[i])
		var to := _cell_center_local(_selected[i + 1])
		_line_overlay.draw_line(from, to, CHAIN_LINE_COLOR, CHAIN_LINE_WIDTH, true)


func _cell_center_local(cell: Vector2i) -> Vector2:
	return _cell_origin(cell.x, cell.y) + Vector2(_cell_size, _cell_size) * 0.5


func _button_at(x: int, y: int) -> Button:
	return _buttons[y * grid_cols + x]


func _random_value() -> int:
	return _rng.randi_range(number_min, number_max)


func _kill_tween() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null


func _ensure_playable_board() -> void:
	var attempts := 0
	while not _has_valid_move() and attempts < 40:
		for y in grid_rows:
			for x in grid_cols:
				if not _is_cursed(x, y):
					_set_cell(x, y, _random_value())
		attempts += 1
	_refresh_all_button_text()


func _has_valid_move() -> bool:
	for y in grid_rows:
		for x in grid_cols:
			if _can_form_chain_from(Vector2i(x, y)):
				return true
	return false


func _can_form_chain_from(start: Vector2i) -> bool:
	return _dfs_chain(start, [_get_cell(start.x, start.y)], [start])


func _dfs_chain(cell: Vector2i, values: Array[int], visited: Array[Vector2i]) -> bool:
	if values.size() >= MIN_CHAIN_LENGTH:
		return true
	var current_value := values[-1]
	for next_cell in _neighbor_cells(cell):
		if next_cell in visited:
			continue
		var next_value := _get_cell(next_cell.x, next_cell.y)
		if absi(next_value - current_value) != 1:
			continue
		var next_values := values.duplicate()
		next_values.append(next_value)
		var next_visited := visited.duplicate()
		next_visited.append(next_cell)
		if _dfs_chain(next_cell, next_values, next_visited):
			return true
	return false


func _cell_index(x: int, y: int) -> int:
	return y * grid_cols + x


func _get_cell(x: int, y: int) -> int:
	return _grid[_cell_index(x, y)]


func _set_cell(x: int, y: int, value: int) -> void:
	_grid[_cell_index(x, y)] = value


func _is_cursed(x: int, y: int) -> bool:
	return _cursed[_cell_index(x, y)]


func _set_cursed(x: int, y: int, cursed: bool) -> void:
	_cursed[_cell_index(x, y)] = cursed


func _is_gold(x: int, y: int) -> bool:
	return _gold[_cell_index(x, y)]


func _set_gold(x: int, y: int, gold: bool) -> void:
	_gold[_cell_index(x, y)] = gold


func _tile_display_text(x: int, y: int, selected: bool) -> String:
	var value := _get_cell(x, y)
	if value < 0:
		return ""
	if selected:
		return str(value)
	if _is_cursed(x, y):
		return "%d*" % value
	return str(value)


func _tile_label(x: int, y: int) -> String:
	return _tile_display_text(x, y, false)


func _format_tile_text(value: int, cursed: bool, _gold: bool = false) -> String:
	if value < 0:
		return ""
	if cursed:
		return "%d*" % value
	return str(value)


func _spawn_initial_curses() -> void:
	for _i in initial_cursed_count:
		for _attempt in 24:
			var x := _rng.randi_range(0, grid_cols - 1)
			var y := _rng.randi_range(0, grid_rows - 1)
			if _get_cell(x, y) < 0 or _is_gold(x, y) or _is_cursed(x, y):
				continue
			_set_cursed(x, y, true)
			break


func _add_shuffle_curses() -> void:
	var count := _rng.randi_range(0, shuffle_max_new_cursed)
	for _i in count:
		var x := _rng.randi_range(0, grid_cols - 1)
		if _get_cell(x, 0) < 0 or _is_gold(x, 0):
			continue
		_set_cursed(x, 0, true)


func _maybe_spawn_gold_after_cast() -> void:
	if _count_gold_on_board() >= MAX_GOLD_TILES_ON_BOARD:
		return
	var roll := _rng.randi_range(0, _gold_spawn_roll_max)
	if roll == 0:
		return
	for _attempt in grid_cols * 2:
		var x := _rng.randi_range(0, grid_cols - 1)
		if _get_cell(x, 0) < 0 or _is_cursed(x, 0) or _is_gold(x, 0):
			continue
		_set_gold(x, 0, true)
		return


func _count_gold_on_board() -> int:
	var count := 0
	for y in grid_rows:
		for x in grid_cols:
			if _get_cell(x, y) >= 0 and _is_gold(x, y):
				count += 1
	return count


func _count_gold_in_cells(cells: Array[Vector2i]) -> int:
	var count := 0
	for cell in cells:
		if _is_gold(cell.x, cell.y):
			count += 1
	return count


func _gold_score_multiplier(gold_count: int) -> int:
	if not _gold_tiles_enabled or gold_count <= 0:
		return 1
	var capped := mini(gold_count, 3)
	return GOLD_SCORE_MULTIPLIERS.get(capped, 1)


func _has_cursed_on_bottom_row() -> bool:
	var bottom_y := grid_rows - 1
	for x in grid_cols:
		if _get_cell(x, bottom_y) >= 0 and _is_cursed(x, bottom_y):
			return true
	return false


func _advance_cursed_tiles() -> void:
	var swaps := _compute_cursed_descent_swaps()
	if swaps.is_empty():
		return
	await _animate_cursed_swaps(swaps)
	_apply_cursed_descent_swaps(swaps)
	_sync_board_state()


func _compute_cursed_descent_swaps() -> Array:
	var swaps: Array = []
	for x in grid_cols:
		for y in range(grid_rows - 2, -1, -1):
			if _get_cell(x, y) < 0:
				continue
			if not _is_cursed(x, y):
				continue
			swaps.append({"x": x, "from_y": y, "to_y": y + 1})
	return swaps


func _apply_cursed_descent_swaps(swaps: Array) -> void:
	for swap in swaps:
		_swap_tiles(swap.x, swap.from_y, swap.x, swap.to_y)


func _swap_tiles(x1: int, y1: int, x2: int, y2: int) -> void:
	var value_a := _get_cell(x1, y1)
	var value_b := _get_cell(x2, y2)
	var cursed_a := _is_cursed(x1, y1)
	var cursed_b := _is_cursed(x2, y2)
	var gold_a := _is_gold(x1, y1)
	var gold_b := _is_gold(x2, y2)
	_set_cell(x1, y1, value_b)
	_set_cell(x2, y2, value_a)
	_set_cursed(x1, y1, cursed_b)
	_set_cursed(x2, y2, cursed_a)
	_set_gold(x1, y1, gold_b)
	_set_gold(x2, y2, gold_a)


func _animate_cursed_swaps(swaps: Array) -> void:
	if swaps.is_empty():
		return
	_kill_tween()
	_active_tween = create_tween().set_parallel(true)
	for swap in swaps:
		var x: int = swap.x
		var from_y: int = swap.from_y
		var to_y: int = swap.to_y
		var top_button := _button_at(x, from_y)
		var bottom_button := _button_at(x, to_y)
		top_button.text = _tile_label(x, from_y)
		bottom_button.text = _tile_label(x, to_y)
		top_button.visible = true
		bottom_button.visible = true
		top_button.modulate = Color.WHITE
		bottom_button.modulate = Color.WHITE
		top_button.scale = Vector2.ONE
		bottom_button.scale = Vector2.ONE
		top_button.pivot_offset = Vector2.ZERO
		bottom_button.pivot_offset = Vector2.ZERO
		top_button.z_index = 2
		bottom_button.z_index = 2
		top_button.position = _cell_origin(x, from_y)
		bottom_button.position = _cell_origin(x, to_y)
		_apply_tile_style(top_button, Vector2i(x, from_y), false)
		_apply_tile_style(bottom_button, Vector2i(x, to_y), false)
		var duration := maxf(FALL_ANIM_MIN, FALL_ANIM_DURATION_PER_CELL)
		_active_tween.tween_property(
			top_button, "position", _cell_origin(x, to_y), duration
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_active_tween.tween_property(
			bottom_button, "position", _cell_origin(x, from_y), duration
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _active_tween.finished
	_active_tween = null


func _neighbor_cells(cell: Vector2i) -> Array[Vector2i]:
	var neighbors: Array[Vector2i] = []
	var candidates := [
		Vector2i(cell.x + 1, cell.y),
		Vector2i(cell.x - 1, cell.y),
		Vector2i(cell.x, cell.y + 1),
		Vector2i(cell.x, cell.y - 1),
		Vector2i(cell.x + 1, cell.y + 1),
		Vector2i(cell.x + 1, cell.y - 1),
		Vector2i(cell.x - 1, cell.y + 1),
		Vector2i(cell.x - 1, cell.y - 1),
	]
	for next in candidates:
		if next.x >= 0 and next.y >= 0 and next.x < grid_cols and next.y < grid_rows:
			neighbors.append(next)
	return neighbors
