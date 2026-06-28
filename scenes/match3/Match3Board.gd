class_name Match3Board
extends Control

signal match_resolved(gem_count: int, combo: int)
signal board_busy_changed(is_busy: bool)

const EMPTY := -1
const MIN_CELL_SIZE := 32
const MAX_CELL_SIZE := 56
const GEM_INSET := 4
const DRAG_AXIS_LOCK := 6.0
const DRAG_COMMIT_RATIO := 0.25
const SWAP_ANIM_DURATION := 0.18
const SNAP_ANIM_DURATION := 0.12

@export var grid_width: int = 8
@export var grid_height: int = 8
@export var gem_type_count: int = 5
@export var cell_size: int = 44

var _grid: Array[Array] = []
var _gem_views: Array[Sprite2D] = []
var _gem_grid: Array = []
var _gem_layer: Node2D = null
var _busy := false
var _input_enabled := true
var _gem_textures: Array[Texture2D] = []
var _board_generation := 0
var _fit_area_size := Vector2.ZERO
var _active_tween: Tween = null

var _drag_active := false
var _drag_from: Vector2i = Vector2i(-1, -1)
var _drag_to: Vector2i = Vector2i(-1, -1)
var _drag_pointer_start := Vector2.ZERO
var _drag_axis := Vector2i.ZERO
var _drag_offset := Vector2.ZERO
var _drag_pointer_is_touch := false
var _selected_cell: Vector2i = Vector2i(-1, -1)

const GEM_PATHS: Array[String] = [
	"res://assets/match3/gem_red.png",
	"res://assets/match3/gem_blue.png",
	"res://assets/match3/gem_green.png",
	"res://assets/match3/gem_yellow.png",
	"res://assets/match3/gem_purple.png",
]

const SLOT_COLOR := Color(0.18, 0.2, 0.24, 0.55)


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(false)
	resized.connect(_on_board_resized)
	for path in GEM_PATHS:
		var texture := load(path) as Texture2D
		if texture:
			_gem_textures.append(texture)


func reset_board(area_size: Vector2 = Vector2.ZERO) -> void:
	grid_width = maxi(grid_width, 3)
	grid_height = maxi(grid_height, 3)
	_fit_area_size = area_size
	_board_generation += 1
	_cancel_drag()
	_cancel_selection()
	_kill_tween()
	_busy = false
	_set_busy(false)
	_input_enabled = true
	_clear_board_nodes()
	_apply_cell_size_for_area()
	_build_grid_data()
	_spawn_views()
	_update_board_size()
	_center_in_parent()
	_refresh_all_gems()


func set_input_enabled(enabled: bool) -> void:
	_input_enabled = enabled
	if not enabled:
		_cancel_drag()
		_cancel_selection()


func is_busy() -> bool:
	return _busy


func _apply_cell_size_for_area() -> void:
	var area := _fit_area_size
	if area.x <= 0.0 or area.y <= 0.0:
		var parent := get_parent() as Control
		if parent and parent.size.x > 0.0:
			area = parent.size
		else:
			area = Vector2(360, 420)
	var by_width := int(floor(area.x / float(grid_width)))
	var by_height := int(floor(area.y / float(grid_height)))
	cell_size = clampi(mini(by_width, by_height), MIN_CELL_SIZE, MAX_CELL_SIZE)


func _update_board_size() -> void:
	var board_size := Vector2(grid_width * cell_size, grid_height * cell_size)
	custom_minimum_size = board_size
	size = board_size


func _center_in_parent() -> void:
	var parent := get_parent() as Control
	if parent == null:
		position = Vector2.ZERO
		return
	position = (parent.size - size) * 0.5
	position.x = maxf(position.x, 0.0)
	position.y = maxf(position.y, 0.0)


func _build_grid_data() -> void:
	_grid.clear()
	for y in range(grid_height):
		var row: Array[int] = []
		for x in range(grid_width):
			var gem_type := _random_gem_type()
			var safety := 0
			while _would_create_match(x, y, gem_type, row) and safety < 32:
				gem_type = _random_gem_type()
				safety += 1
			row.append(gem_type)
		_grid.append(row)


func _clear_board_nodes() -> void:
	for child in get_children():
		child.queue_free()
	_gem_layer = null
	_gem_views.clear()
	_gem_grid.clear()
	_grid.clear()


func _spawn_views() -> void:
	_gem_layer = Node2D.new()
	_gem_layer.name = "GemLayer"
	add_child(_gem_layer)

	_gem_grid.clear()
	for y in range(grid_height):
		var row: Array = []
		for x in range(grid_width):
			row.append(null)
		_gem_grid.append(row)

	for y in range(grid_height):
		for x in range(grid_width):
			_spawn_cell_views(x, y)


func _spawn_cell_views(x: int, y: int) -> void:
	var grid_pos := Vector2i(x, y)
	var slot_pos := Vector2(x * cell_size, y * cell_size)

	var slot := ColorRect.new()
	slot.name = "Slot_%d_%d" % [x, y]
	slot.position = slot_pos
	slot.size = Vector2(cell_size, cell_size)
	slot.color = SLOT_COLOR
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(slot)
	move_child(slot, 0)

	var gem_size := float(cell_size - GEM_INSET * 2)
	var center := slot_pos + Vector2(cell_size, cell_size) * 0.5

	var gem := Sprite2D.new()
	gem.name = "Gem_%d_%d" % [x, y]
	gem.centered = true
	gem.position = center
	gem.set_meta("grid_pos", grid_pos)
	gem.set_meta("base_pos", center)
	gem.set_meta("gem_size", gem_size)
	gem.z_index = 1
	_gem_layer.add_child(gem)
	_gem_views.append(gem)
	_gem_grid[y][x] = gem


func _gui_input(event: InputEvent) -> void:
	if not _input_enabled or _busy:
		return
	if event is InputEventScreenTouch:
		if event.pressed and not _drag_active:
			_drag_pointer_is_touch = true
			if _try_begin_drag_at(event.position):
				accept_event()
		elif not event.pressed and _drag_active:
			_finish_drag()
			accept_event()
	elif event is InputEventScreenDrag and _drag_active:
		_update_drag(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and not _drag_active:
			_drag_pointer_is_touch = false
			if _try_begin_drag_at(event.position):
				accept_event()
		elif not event.pressed and _drag_active:
			_finish_drag()
			accept_event()
	elif event is InputEventMouseMotion and _drag_active:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_update_drag(event.position)


func _process(_delta: float) -> void:
	if not _drag_active:
		set_process(false)
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		if not _drag_pointer_is_touch:
			_finish_drag()
			return
	_update_drag(get_local_mouse_position())


func _try_begin_drag_at(local_pos: Vector2) -> bool:
	if not _is_local_on_board(local_pos):
		return false
	var grid_pos := _local_to_grid(local_pos)
	if _gem_at(grid_pos) == null:
		return false
	_start_drag(grid_pos, local_pos)
	return true


func _is_local_on_board(local_pos: Vector2) -> bool:
	return local_pos.x >= 0.0 and local_pos.y >= 0.0 and local_pos.x < size.x and local_pos.y < size.y


func _local_to_grid(local_pos: Vector2) -> Vector2i:
	return Vector2i(
		clampi(int(local_pos.x / float(cell_size)), 0, grid_width - 1),
		clampi(int(local_pos.y / float(cell_size)), 0, grid_height - 1)
	)


func _start_drag(grid_pos: Vector2i, local_pos: Vector2) -> void:
	_clear_selection()
	_drag_active = true
	_drag_from = grid_pos
	_drag_to = grid_pos
	_drag_axis = Vector2i.ZERO
	_drag_offset = Vector2.ZERO
	_drag_pointer_start = local_pos
	_set_gem_highlight(_drag_from, true)
	_apply_drag_visuals()
	set_process(true)


func refit_layout() -> void:
	_center_in_parent()


func _on_board_resized() -> void:
	_center_in_parent()


func _update_drag(local_pos: Vector2) -> void:
	var delta := local_pos - _drag_pointer_start
	if _drag_axis == Vector2i.ZERO:
		if delta.length() < DRAG_AXIS_LOCK:
			_drag_offset = delta
			_drag_to = _drag_from
			_apply_drag_visuals()
			return
		if absf(delta.x) > absf(delta.y):
			_drag_axis = Vector2i(1, 0) if delta.x > 0.0 else Vector2i(-1, 0)
		else:
			_drag_axis = Vector2i(0, 1) if delta.y > 0.0 else Vector2i(0, -1)

	var axis_vec := Vector2(_drag_axis)
	var projected := axis_vec * delta.dot(axis_vec)
	projected = projected.limit_length(float(cell_size))
	_drag_offset = projected

	var target := _drag_from + _drag_axis
	if _is_in_bounds(target):
		_drag_to = target
	else:
		_drag_to = _drag_from
		_drag_offset = Vector2.ZERO
	_apply_drag_visuals()


func _apply_drag_visuals() -> void:
	var offset := _drag_offset
	_reset_gem_positions(false)
	var from_gem := _gem_at(_drag_from)
	if from_gem:
		from_gem.position = from_gem.get_meta("base_pos") + offset
		from_gem.z_index = 2
		from_gem.modulate = Color(1.2, 1.2, 1.2, 1.0)
	if _drag_to != _drag_from:
		var to_gem := _gem_at(_drag_to)
		if to_gem:
			to_gem.position = to_gem.get_meta("base_pos") - offset


func _finish_drag() -> void:
	if not _drag_active or _busy:
		return
	set_process(false)
	var from := _drag_from
	var to := _drag_to
	var offset := _drag_offset
	_drag_active = false
	_set_gem_highlight(from, false)
	var should_swap := to != from and offset.length() >= float(cell_size) * DRAG_COMMIT_RATIO
	if should_swap:
		_run_swap(from, to)
	elif offset.length() < DRAG_AXIS_LOCK:
		_reset_gem_positions()
		_handle_tap(from)
	else:
		_run_snap_back(from, to)


func _handle_tap(grid_pos: Vector2i) -> void:
	if not _is_in_bounds(grid_pos):
		return
	if _selected_cell.x < 0:
		_selected_cell = grid_pos
		_set_gem_highlight(grid_pos, true)
		return
	if _selected_cell == grid_pos:
		_clear_selection()
		return
	if _is_adjacent(_selected_cell, grid_pos):
		var from := _selected_cell
		var to := grid_pos
		_clear_selection()
		_run_swap(from, to)
		return
	_clear_selection()
	_selected_cell = grid_pos
	_set_gem_highlight(grid_pos, true)


func _clear_selection() -> void:
	if _is_in_bounds(_selected_cell):
		_set_gem_highlight(_selected_cell, false)
	_selected_cell = Vector2i(-1, -1)


func _run_snap_back(from: Vector2i, to: Vector2i) -> void:
	_set_busy(true)
	await _animate_gems_to_bases(from, to, SNAP_ANIM_DURATION)
	_reset_gem_positions()
	_set_busy(false)


func _run_swap(from: Vector2i, to: Vector2i) -> void:
	_clear_selection()
	if not _is_adjacent(from, to):
		_reset_gem_positions()
		return
	var generation := _board_generation
	_set_busy(true)
	await _animate_gem_positions(from, to, SWAP_ANIM_DURATION)
	_swap_gems(from, to)
	_reset_gem_positions()
	_refresh_all_gems()
	if _find_matches().is_empty():
		await _animate_gem_positions(from, to, SWAP_ANIM_DURATION)
		_swap_gems(from, to)
		_reset_gem_positions()
		_refresh_all_gems()
		_set_busy(false)
		return
	await _resolve_board(generation)
	if _is_generation_current(generation):
		_set_busy(false)


func _animate_gem_positions(from: Vector2i, to: Vector2i, duration: float) -> void:
	var from_gem := _gem_at(from)
	var to_gem := _gem_at(to)
	if from_gem == null or to_gem == null:
		return
	_kill_tween()
	var from_target: Vector2 = to_gem.get_meta("base_pos")
	var to_target: Vector2 = from_gem.get_meta("base_pos")
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(from_gem, "position", from_target, duration)
	_active_tween.tween_property(to_gem, "position", to_target, duration)
	await _active_tween.finished
	_active_tween = null


func _animate_gems_to_bases(from: Vector2i, to: Vector2i, duration: float) -> void:
	var from_gem := _gem_at(from)
	var to_gem := _gem_at(to)
	if from_gem == null and (to_gem == null or to == from):
		return
	_kill_tween()
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if from_gem:
		_active_tween.tween_property(from_gem, "position", from_gem.get_meta("base_pos"), duration)
	if to_gem and to != from:
		_active_tween.tween_property(to_gem, "position", to_gem.get_meta("base_pos"), duration)
	await _active_tween.finished
	_active_tween = null


func _reset_gem_positions(clear_drag_offset: bool = true) -> void:
	for gem in _gem_views:
		gem.position = gem.get_meta("base_pos")
		gem.z_index = 1
		if not _drag_active:
			gem.modulate = Color.WHITE
	if clear_drag_offset:
		_drag_offset = Vector2.ZERO


func _cancel_drag() -> void:
	_drag_active = false
	_drag_pointer_is_touch = false
	_drag_from = Vector2i(-1, -1)
	_drag_to = Vector2i(-1, -1)
	_drag_axis = Vector2i.ZERO
	set_process(false)
	_reset_gem_positions()


func _cancel_selection() -> void:
	_clear_selection()


func _kill_tween() -> void:
	if _active_tween and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null


func _swap_gems(a: Vector2i, b: Vector2i) -> void:
	var temp := _get_gem(a)
	_set_gem(a, _get_gem(b))
	_set_gem(b, temp)


func _resolve_board(generation: int) -> void:
	var combo := 0
	while _is_generation_current(generation):
		var matches := _find_matches()
		if matches.is_empty():
			break
		combo += 1
		var cleared := 0
		for pos in matches:
			if _get_gem(pos) != EMPTY:
				_set_gem(pos, EMPTY)
				cleared += 1
		_refresh_matched_gems(matches)
		match_resolved.emit(cleared, combo)
		await _wait_if_current(generation, 0.15)
		if not _is_generation_current(generation):
			return
		_apply_gravity()
		_refill_board()
		_refresh_all_gems()
		await _wait_if_current(generation, 0.15)


func _apply_gravity() -> void:
	for x in range(grid_width):
		var write_y := grid_height - 1
		for y in range(grid_height - 1, -1, -1):
			var gem := _get_gem(Vector2i(x, y))
			if gem != EMPTY:
				_set_gem(Vector2i(x, write_y), gem)
				if write_y != y:
					_set_gem(Vector2i(x, y), EMPTY)
				write_y -= 1
		for y in range(write_y, -1, -1):
			_set_gem(Vector2i(x, y), EMPTY)


func _refill_board() -> void:
	for y in range(grid_height):
		for x in range(grid_width):
			if _get_gem(Vector2i(x, y)) != EMPTY:
				continue
			var gem_type := _random_gem_type()
			var safety := 0
			while _would_create_match(x, y, gem_type) and safety < 32:
				gem_type = _random_gem_type()
				safety += 1
			_set_gem(Vector2i(x, y), gem_type)


func _find_matches() -> Array[Vector2i]:
	var matched: Dictionary = {}
	if not _is_grid_valid():
		return []
	for y in range(grid_height):
		var run_start := 0
		var run_type := _get_gem(Vector2i(0, y))
		for x in range(1, grid_width + 1):
			var curr_type := _get_gem(Vector2i(x, y)) if x < grid_width else EMPTY - 1
			if x < grid_width and curr_type == run_type and run_type != EMPTY:
				continue
			if x - run_start >= 3 and run_type != EMPTY:
				for rx in range(run_start, x):
					matched[Vector2i(rx, y)] = true
			if x < grid_width:
				run_start = x
				run_type = curr_type
	for x in range(grid_width):
		var run_start := 0
		var run_type := _get_gem(Vector2i(x, 0))
		for y in range(1, grid_height + 1):
			var curr_type := _get_gem(Vector2i(x, y)) if y < grid_height else EMPTY - 1
			if y < grid_height and curr_type == run_type and run_type != EMPTY:
				continue
			if y - run_start >= 3 and run_type != EMPTY:
				for ry in range(run_start, y):
					matched[Vector2i(x, ry)] = true
			if y < grid_height:
				run_start = y
				run_type = curr_type
	var result: Array[Vector2i] = []
	for key in matched.keys():
		result.append(key)
	return result


func _would_create_match(x: int, y: int, gem_type: int, row: Array[int] = []) -> bool:
	if gem_type == EMPTY:
		return false
	if x >= 2 and row.size() >= x:
		if row[x - 1] == gem_type and row[x - 2] == gem_type:
			return true
	if y >= 2:
		if not row.is_empty() and _grid.size() > y - 1:
			if int(_grid[y - 1][x]) == gem_type and int(_grid[y - 2][x]) == gem_type:
				return true
		elif row.is_empty() and _is_grid_valid():
			if _get_gem(Vector2i(x, y - 1)) == gem_type and _get_gem(Vector2i(x, y - 2)) == gem_type:
				return true
	return false


func _random_gem_type() -> int:
	var type_count := mini(gem_type_count, _gem_textures.size())
	if type_count <= 0:
		type_count = mini(gem_type_count, GEM_PATHS.size())
	if type_count <= 0:
		return 0
	return randi() % type_count


func _get_gem(pos: Vector2i) -> int:
	if not _is_in_bounds(pos):
		return EMPTY - 1
	return int(_grid[pos.y][pos.x])


func _set_gem(pos: Vector2i, gem_type: int) -> void:
	if not _is_in_bounds(pos):
		return
	_grid[pos.y][pos.x] = gem_type


func _is_in_bounds(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < grid_width and pos.y >= 0 and pos.y < grid_height


func _is_grid_valid() -> bool:
	if _grid.size() != grid_height:
		return false
	for y in range(grid_height):
		if _grid[y].size() != grid_width:
			return false
	return true


func _is_generation_current(generation: int) -> bool:
	return generation == _board_generation and _is_grid_valid()


func _wait_if_current(generation: int, seconds: float) -> void:
	if not _is_generation_current(generation):
		return
	await get_tree().create_timer(seconds).timeout


func _refresh_all_gems() -> void:
	for gem in _gem_views:
		_update_gem_visual(gem)


func _refresh_matched_gems(matches: Array[Vector2i]) -> void:
	for pos in matches:
		var gem := _gem_at(pos)
		if gem:
			_update_gem_visual(gem)


func _update_gem_visual(gem: Sprite2D) -> void:
	if not _is_grid_valid():
		return
	var pos: Vector2i = gem.get_meta("grid_pos")
	if not _is_in_bounds(pos):
		return
	var gem_type := _get_gem(pos)
	var gem_size: float = gem.get_meta("gem_size")
	if gem_type == EMPTY:
		gem.visible = false
	elif _gem_textures.is_empty():
		gem.visible = false
	else:
		var texture := _gem_textures[gem_type % _gem_textures.size()]
		gem.texture = texture
		var tex_size := texture.get_size()
		if tex_size.x > 0.0 and tex_size.y > 0.0:
			var fit := gem_size / maxf(tex_size.x, tex_size.y)
			gem.scale = Vector2(fit, fit)
		gem.visible = true
		gem.modulate = Color.WHITE


func _set_gem_highlight(pos: Vector2i, enabled: bool) -> void:
	var gem := _gem_at(pos)
	if gem:
		gem.modulate = Color(1.2, 1.2, 1.2, 1.0) if enabled else Color.WHITE


func _gem_at(pos: Vector2i) -> Sprite2D:
	if not _is_in_bounds(pos):
		return null
	if _gem_grid.size() != grid_height:
		return null
	if _gem_grid[pos.y].size() != grid_width:
		return null
	return _gem_grid[pos.y][pos.x]


func _is_adjacent(a: Vector2i, b: Vector2i) -> bool:
	return abs(a.x - b.x) + abs(a.y - b.y) == 1


func _set_busy(value: bool) -> void:
	_busy = value
	board_busy_changed.emit(value)
