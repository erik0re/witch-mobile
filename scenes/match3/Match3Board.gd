class_name Match3Board
extends Control

signal match_resolved(gem_count: int, combo: int)
signal board_busy_changed(is_busy: bool)
signal drain_path_opened

const EMPTY := -1
const LAVA_GEM := 5
const MATCH_GEM_TYPES := 5
const MIN_CELL_SIZE := 32
const MAX_CELL_SIZE := 56
const GEM_INSET := 4
const DRAG_AXIS_LOCK := 6.0
const DRAG_COMMIT_RATIO := 0.25
const SWAP_ANIM_DURATION := 0.18
const SNAP_ANIM_DURATION := 0.12
const MATCH_FLASH_DURATION := 0.12
const MATCH_POP_DURATION := 0.18
const MATCH_FLASH_BRIGHTNESS := 2.2
const MATCH_FLASH_SCALE := 1.14
const FALL_ANIM_DURATION_PER_CELL := 0.11
const FALL_ANIM_MIN := 0.2
const CASCADE_PAUSE := 0.08
const SHUFFLE_FADE_DURATION := 0.14
const SHUFFLE_ANNOUNCE_FLASH_DURATION := 0.12
const SHUFFLE_ANNOUNCE_HOLD := 0.4
const MAX_BOARD_BUILD_ATTEMPTS := 64
const MAX_SHUFFLE_ATTEMPTS := 64

@export var grid_width: int = 8
@export var grid_height: int = 8
@export var gem_type_count: int = 5
@export var cell_size: int = 44
@export var lava_refill_enabled: bool = false
@export var show_cell_backgrounds: bool = false

var _grid: Array[Array] = []
var _gem_views: Array[Sprite2D] = []
var _gem_grid: Array = []
var _lava_micro: Array = []
var _lava_micro_views: Array = []
var _gem_layer: Node2D = null
var _busy := false
var _match_clear_in_progress := false
var _input_enabled := true
var _gem_textures: Array[Texture2D] = []
var _board_generation := 0
var _fit_area_size := Vector2.ZERO
var _active_tween: Tween = null
var _lava_tweens: Array[Tween] = []
var _lava_settle_animating := false
var _shuffle_label: Label = null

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
const LAVA_SQUARE_COLOR := Color(1.0, 0.48, 0.08, 0.95)
const LAVA_SQUARE_INSET := 0.08
const LAVA_MICRO_POUR_BATCH := 3
const LAVA_SETTLE_MOVE_DURATION := 0.1
const LAVA_SETTLE_MOVE_PER_ROW := 0.07


func _ready() -> void:
	clip_contents = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_input_enabled = false
	set_process(false)
	resized.connect(_on_board_resized)
	for path in GEM_PATHS:
		var texture := load(path) as Texture2D
		if texture:
			_gem_textures.append(texture)


func reset_board(area_size: Vector2 = Vector2.ZERO, forced_cell_size: int = -1) -> void:
	grid_width = maxi(grid_width, 3)
	grid_height = maxi(grid_height, 3)
	_fit_area_size = area_size
	_board_generation += 1
	_cancel_drag()
	_cancel_selection()
	_kill_tween()
	cancel_lava_animations()
	_busy = false
	_match_clear_in_progress = false
	_lava_settle_animating = false
	_set_busy(false)
	_input_enabled = true
	_clear_board_nodes()
	_apply_cell_size_for_area()
	if forced_cell_size > 0:
		cell_size = forced_cell_size
	_build_grid_data()
	_spawn_views()
	_update_board_size()
	_refresh_all_gems()


func refit_to_area(area_size: Vector2, forced_cell_size: int = -1) -> void:
	if area_size.x <= 0.0 or area_size.y <= 0.0:
		return
	if _gem_views.is_empty():
		return
	_fit_area_size = area_size
	if forced_cell_size > 0:
		cell_size = forced_cell_size
	else:
		_apply_cell_size_for_area()
	_update_board_size()
	_update_cell_layouts()
	_reset_gem_positions()
	_refresh_all_gems()


func refit_layout() -> void:
	refit_to_area(_fit_area_size)


func _update_cell_layouts() -> void:
	var gem_draw_size := float(cell_size - GEM_INSET * 2)
	for y in range(grid_height):
		for x in range(grid_width):
			var slot_pos := Vector2(x * cell_size, y * cell_size)
			var center := slot_pos + Vector2(cell_size, cell_size) * 0.5
			var slot := get_node_or_null("Slot_%d_%d" % [x, y]) as ColorRect
			if slot:
				slot.position = slot_pos
				slot.size = Vector2(cell_size, cell_size)
			var gem := _gem_at(Vector2i(x, y))
			if gem:
				gem.set_meta("base_pos", center)
				gem.set_meta("gem_size", gem_draw_size)
			if _lava_micro_views.size() > y and _lava_micro_views[y].size() > x:
				var micro_views: Array = _lava_micro_views[y][x]
				for sub_idx in range(LavaMicro.COUNT):
					var micro_view: ColorRect = micro_views[sub_idx]
					if micro_view:
						var sub := LavaMicro.sub_coords(sub_idx)
						var square := LavaMicro.square_rect(cell_size, LAVA_SQUARE_INSET, x, y, sub.x, sub.y)
						micro_view.position = square.position
						micro_view.size = square.size


func set_input_enabled(enabled: bool) -> void:
	_input_enabled = enabled
	if not enabled:
		_cancel_drag()
		_cancel_selection()


func is_busy() -> bool:
	return _busy or _match_clear_in_progress


func is_lava_animating() -> bool:
	if _lava_settle_animating:
		return true
	for tween in _lava_tweens:
		if tween and tween.is_valid() and tween.is_running():
			return true
	return false


func is_board_ready() -> bool:
	return _is_grid_valid() and not _gem_views.is_empty()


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
	while cell_size > MIN_CELL_SIZE:
		if grid_width * cell_size <= area.x and grid_height * cell_size <= area.y:
			break
		cell_size -= 1


func _update_board_size() -> void:
	var board_size := Vector2(grid_width * cell_size, grid_height * cell_size)
	custom_minimum_size = board_size
	size = board_size
	_position_shuffle_label()


func _build_grid_data() -> void:
	for _attempt in range(MAX_BOARD_BUILD_ATTEMPTS):
		_fill_grid_without_matches()
		if _find_matches().is_empty() and _has_possible_moves():
			return
	_shuffle_until_playable()


func _fill_grid_without_matches() -> void:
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
	_lava_micro.clear()
	_lava_micro_views.clear()
	_grid.clear()
	_shuffle_label = null


func _spawn_views() -> void:
	_gem_layer = Node2D.new()
	_gem_layer.name = "GemLayer"
	add_child(_gem_layer)

	_gem_grid.clear()
	_lava_micro.clear()
	_lava_micro_views.clear()
	for y in range(grid_height):
		var row: Array = []
		var micro_row: Array = []
		var micro_view_row: Array = []
		for x in range(grid_width):
			row.append(null)
			micro_row.append(LavaMicro.new_slots())
			micro_view_row.append(null)
		_gem_grid.append(row)
		_lava_micro.append(micro_row)
		_lava_micro_views.append(micro_view_row)

	for y in range(grid_height):
		for x in range(grid_width):
			_spawn_cell_views(x, y)


func _spawn_cell_views(x: int, y: int) -> void:
	var grid_pos := Vector2i(x, y)
	var slot_pos := Vector2(x * cell_size, y * cell_size)

	if show_cell_backgrounds:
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

	var micro_views: Array = []
	micro_views.resize(LavaMicro.COUNT)
	for sub_y in range(LavaMicro.STRIDE):
		for sub_x in range(LavaMicro.STRIDE):
			var micro_rect := ColorRect.new()
			micro_rect.name = "LavaMicro_%d_%d_%d_%d" % [x, y, sub_x, sub_y]
			var square := LavaMicro.square_rect(cell_size, LAVA_SQUARE_INSET, x, y, sub_x, sub_y)
			micro_rect.position = square.position
			micro_rect.size = square.size
			micro_rect.color = LAVA_SQUARE_COLOR
			micro_rect.visible = false
			micro_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(micro_rect)
			micro_views[LavaMicro.sub_index(sub_x, sub_y)] = micro_rect
	_lava_micro_views[y][x] = micro_views
	_lava_micro[y][x] = LavaMicro.new_slots()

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
	if not _input_enabled or _busy or not is_board_ready():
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
	if not _is_match_gem(_get_gem(grid_pos)):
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


func _on_board_resized() -> void:
	pass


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
	if not _is_match_gem(_get_gem(grid_pos)):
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
	if not _is_generation_current(generation):
		return
	_set_busy(false)
	if lava_refill_enabled and has_drain_path():
		await get_tree().process_frame
		if _is_generation_current(generation):
			drain_path_opened.emit()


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
			var pos: Vector2i = gem.get_meta("grid_pos")
			if _is_in_bounds(pos):
				gem.visible = _get_gem(pos) != EMPTY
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


func cancel_lava_animations() -> void:
	for tween in _lava_tweens:
		if tween and tween.is_valid():
			tween.kill()
	_lava_tweens.clear()
	_lava_settle_animating = false


func _track_lava_tween(tween: Tween) -> Tween:
	if tween == null:
		return null
	_lava_tweens.append(tween)
	tween.finished.connect(func() -> void:
		_lava_tweens.erase(tween)
	)
	return tween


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
		await _animate_match_clear(matches, generation)
		if not _is_generation_current(generation):
			return
		await _wait_if_current(generation, CASCADE_PAUSE)
		if not _is_generation_current(generation):
			return
		match_resolved.emit(cleared, combo)
		await _animate_gravity_and_refill(generation)
		if not _is_generation_current(generation):
			return
	if _is_generation_current(generation):
		await _ensure_playable_board(generation)


func _cell_center(grid_pos: Vector2i) -> Vector2:
	var slot_pos := Vector2(grid_pos.x * cell_size, grid_pos.y * cell_size)
	return slot_pos + Vector2(cell_size, cell_size) * 0.5


func _fall_duration(cell_distance: int) -> float:
	return maxf(FALL_ANIM_MIN, float(cell_distance) * FALL_ANIM_DURATION_PER_CELL)


func _lava_micro_square_pos(macro_x: int, macro_y: int, sub_x: int, sub_y: int) -> Vector2:
	return LavaMicro.square_rect(cell_size, LAVA_SQUARE_INSET, macro_x, macro_y, sub_x, sub_y).position


func _lava_square_pos(x: int, y: int) -> Vector2:
	return _lava_micro_square_pos(x, y, 0, 0)


func _animate_match_clear(matches: Array[Vector2i], generation: int) -> void:
	if matches.is_empty() or not _is_generation_current(generation):
		return
	_match_clear_in_progress = true
	_kill_tween()
	var flash_targets: Array[Dictionary] = []
	for pos in matches:
		var gem := _gem_at(pos)
		if gem == null:
			continue
		var base_scale := gem.scale
		gem.visible = true
		gem.modulate = Color.WHITE
		gem.scale = base_scale
		flash_targets.append({
			"gem": gem,
			"base_scale": base_scale,
		})
	if flash_targets.is_empty():
		_match_clear_in_progress = false
		return
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true)
	for entry in flash_targets:
		var gem: Sprite2D = entry.gem
		var base_scale: Vector2 = entry.base_scale
		_active_tween.tween_property(
			gem, "modulate", Color(MATCH_FLASH_BRIGHTNESS, MATCH_FLASH_BRIGHTNESS, MATCH_FLASH_BRIGHTNESS, 1.0), MATCH_FLASH_DURATION
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_active_tween.tween_property(
			gem, "scale", base_scale * MATCH_FLASH_SCALE, MATCH_FLASH_DURATION
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await _active_tween.finished
	_active_tween = null
	if not _is_generation_current(generation):
		_match_clear_in_progress = false
		return
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true)
	for entry in flash_targets:
		var gem: Sprite2D = entry.gem
		var base_scale: Vector2 = entry.base_scale
		_active_tween.tween_property(gem, "modulate:a", 0.0, MATCH_POP_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_active_tween.tween_property(gem, "scale", base_scale * 0.5, MATCH_POP_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await _active_tween.finished
	_active_tween = null
	if not _is_generation_current(generation):
		_match_clear_in_progress = false
		return
	for entry in flash_targets:
		var gem: Sprite2D = entry.gem
		if gem:
			gem.visible = false
			gem.modulate = Color.WHITE
			gem.scale = entry.base_scale
	_match_clear_in_progress = false


func _compute_gravity_moves_for_column(x: int) -> Array:
	var gems: Array = []
	for y in range(grid_height):
		var gem_type := _get_gem(Vector2i(x, y))
		if _is_match_gem(gem_type):
			gems.append({"from_y": y, "type": gem_type})
	var slots: Array[int] = []
	for y in range(grid_height - 1, -1, -1):
		if _get_gem(Vector2i(x, y)) != LAVA_GEM:
			slots.append(y)
	var moves: Array = []
	var count := mini(gems.size(), slots.size())
	for i in range(count):
		var gem_entry: Dictionary = gems[gems.size() - 1 - i]
		var from_y: int = gem_entry.from_y
		var to_y: int = slots[i]
		if from_y != to_y:
			moves.append({"from_y": from_y, "to_y": to_y, "type": gem_entry.type})
	return moves


func _compute_refill_spawns_for_column(x: int) -> Array:
	var spawns: Array = []
	if lava_refill_enabled:
		return spawns
	for y in range(grid_height):
		if _get_gem(Vector2i(x, y)) != EMPTY:
			continue
		var gem_type := _random_gem_type()
		var safety := 0
		while _would_create_match(x, y, gem_type) and safety < 32:
			gem_type = _random_gem_type()
			safety += 1
		spawns.append({"to_y": y, "type": gem_type})
	return spawns


func _animate_gravity_and_refill(generation: int) -> void:
	if not _is_generation_current(generation):
		return
	var gravity_moves: Array = []
	for x in range(grid_width):
		var column_moves := _compute_gravity_moves_for_column(x)
		for move in column_moves:
			gravity_moves.append({"x": x, "from_y": move.from_y, "to_y": move.to_y, "type": move.type})
		_apply_gravity_column(x)
	if not gravity_moves.is_empty():
		await _animate_gravity_moves(gravity_moves, generation)
		if not _is_generation_current(generation):
			return
		_sync_gems_after_gravity(gravity_moves)
	var refill_spawns: Array = []
	for x in range(grid_width):
		var column_spawns := _compute_refill_spawns_for_column(x)
		for spawn in column_spawns:
			refill_spawns.append({"x": x, "to_y": spawn.to_y, "type": spawn.type})
			_set_gem(Vector2i(x, spawn.to_y), spawn.type)
	if refill_spawns.is_empty():
		_refresh_all_gems()
		_reset_gem_positions()
		if lava_refill_enabled:
			await _settle_all_lava_internal(generation)
		return
	await _animate_refill_spawns(refill_spawns, generation)
	if not _is_generation_current(generation):
		return
	_refresh_all_gems()
	_reset_gem_positions()


func _animate_gravity_moves(moves: Array, generation: int) -> void:
	if moves.is_empty() or not _is_generation_current(generation):
		return
	_kill_tween()
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true)
	var fall_sources: Dictionary = {}
	for move in moves:
		fall_sources[Vector2i(move.x, move.from_y)] = true
	for move in moves:
		var x: int = move.x
		var from_y: int = move.from_y
		var to_y: int = move.to_y
		var gem := _gem_at(Vector2i(x, from_y))
		if gem == null:
			continue
		_set_gem_visual_type(gem, move.type)
		gem.visible = true
		gem.modulate = Color.WHITE
		gem.position = _cell_center(Vector2i(x, from_y))
		var target := _cell_center(Vector2i(x, to_y))
		var distance := absi(to_y - from_y)
		var duration := _fall_duration(distance)
		_active_tween.tween_property(gem, "position", target, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if to_y != from_y:
			var dest_key := Vector2i(x, to_y)
			if fall_sources.has(dest_key):
				continue
			var dest := _gem_at(dest_key)
			if dest and dest != gem:
				dest.visible = false
	await _active_tween.finished
	_active_tween = null


func _sync_gems_after_gravity(moves: Array) -> void:
	var source_cells: Dictionary = {}
	for move in moves:
		source_cells[Vector2i(move.x, move.from_y)] = true
	_refresh_all_gems()
	_reset_gem_positions()
	for key in source_cells.keys():
		if _get_gem(key) == EMPTY:
			var gem := _gem_at(key)
			if gem:
				gem.visible = false


func _animate_refill_spawns(spawns: Array, generation: int) -> void:
	if spawns.is_empty() or not _is_generation_current(generation):
		return
	var gem_spawns: Array = []
	var lava_spawns: Array = []
	for spawn in spawns:
		if spawn.type == LAVA_GEM:
			lava_spawns.append(spawn)
		else:
			gem_spawns.append(spawn)
	if not gem_spawns.is_empty():
		await _animate_gem_refill_spawns(gem_spawns, generation)
		if not _is_generation_current(generation):
			return
	if not lava_spawns.is_empty():
		await _animate_lava_refill_spawns(lava_spawns, generation)


func _animate_gem_refill_spawns(spawns: Array, generation: int) -> void:
	if spawns.is_empty() or not _is_generation_current(generation):
		return
	_kill_tween()
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true)
	for spawn in spawns:
		var x: int = spawn.x
		var to_y: int = spawn.to_y
		var gem := _gem_at(Vector2i(x, to_y))
		if gem == null:
			continue
		_set_gem_visual_type(gem, spawn.type)
		var target := _cell_center(Vector2i(x, to_y))
		var start_y := to_y - grid_height
		var start := _cell_center(Vector2i(x, start_y))
		gem.position = start
		gem.visible = true
		gem.modulate = Color.WHITE
		var distance := absi(to_y - start_y)
		var duration := _fall_duration(distance)
		_active_tween.tween_property(gem, "position", target, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _active_tween.finished
	_active_tween = null


func _animate_lava_refill_spawns(spawns: Array, generation: int) -> void:
	if spawns.is_empty() or not _is_generation_current(generation):
		return
	for spawn in spawns:
		var x: int = spawn.x
		var to_y: int = spawn.to_y
		_refresh_lava_micro_cell(x, to_y)
	if not _is_generation_current(generation):
		return
	_refresh_all_gems()
	_reset_gem_positions()


func _apply_gravity_column(x: int) -> void:
	var gems: Array = []
	for y in range(grid_height):
		var gem_type := _get_gem(Vector2i(x, y))
		if _is_match_gem(gem_type):
			gems.append({"from_y": y, "type": gem_type})
	for entry in gems:
		_set_gem(Vector2i(x, entry.from_y), EMPTY)
	var slots: Array[int] = []
	for y in range(grid_height - 1, -1, -1):
		if _get_gem(Vector2i(x, y)) != LAVA_GEM:
			slots.append(y)
	for i in range(mini(gems.size(), slots.size())):
		var gem_entry: Dictionary = gems[gems.size() - 1 - i]
		_set_gem(Vector2i(x, slots[i]), gem_entry.type)


func _find_matches() -> Array[Vector2i]:
	# Union of every horizontal and vertical run of 3+ (includes L and T shapes).
	var matched: Dictionary = {}
	if not _is_grid_valid():
		return []
	_mark_line_runs(matched, true)
	_mark_line_runs(matched, false)
	var result: Array[Vector2i] = []
	for key in matched.keys():
		result.append(key)
	return result


func _mark_line_runs(matched: Dictionary, horizontal: bool) -> void:
	if horizontal:
		for y in range(grid_height):
			var run_start := 0
			var run_type := _get_gem(Vector2i(0, y))
			for x in range(1, grid_width + 1):
				var curr_type := _get_gem(Vector2i(x, y)) if x < grid_width else EMPTY - 1
				if x < grid_width and curr_type == run_type and _is_match_gem(run_type):
					continue
				if x - run_start >= 3 and _is_match_gem(run_type):
					for rx in range(run_start, x):
						matched[Vector2i(rx, y)] = true
				if x < grid_width:
					run_start = x
					run_type = curr_type
	else:
		for x in range(grid_width):
			var run_start := 0
			var run_type := _get_gem(Vector2i(x, 0))
			for y in range(1, grid_height + 1):
				var curr_type := _get_gem(Vector2i(x, y)) if y < grid_height else EMPTY - 1
				if y < grid_height and curr_type == run_type and _is_match_gem(run_type):
					continue
				if y - run_start >= 3 and _is_match_gem(run_type):
					for ry in range(run_start, y):
						matched[Vector2i(x, ry)] = true
				if y < grid_height:
					run_start = y
					run_type = curr_type


func _would_create_match(x: int, y: int, gem_type: int, row: Array[int] = []) -> bool:
	if gem_type == EMPTY:
		return false
	if x >= 2 and row.size() >= x:
		if row[x - 1] == gem_type and row[x - 2] == gem_type:
			return true
	if y >= 2 and _is_grid_valid() and _grid.size() > y - 1 and _grid[y - 1].size() > x:
		if not row.is_empty():
			if int(_grid[y - 1][x]) == gem_type and _grid.size() > y - 2 and _grid[y - 2].size() > x and int(_grid[y - 2][x]) == gem_type:
				return true
		elif _get_gem(Vector2i(x, y - 1)) == gem_type and _get_gem(Vector2i(x, y - 2)) == gem_type:
			return true
	return false


func _has_possible_moves() -> bool:
	if not _is_grid_valid():
		return false
	for y in range(grid_height):
		for x in range(grid_width):
			var pos := Vector2i(x, y)
			if not _is_match_gem(_get_gem(pos)):
				continue
			for offset in [Vector2i(1, 0), Vector2i(0, 1)]:
				var neighbor: Vector2i = pos + offset
				if not _is_in_bounds(neighbor):
					continue
				if not _is_match_gem(_get_gem(neighbor)):
					continue
				if _swap_would_create_match(pos, neighbor):
					return true
	return false


func _swap_would_create_match(a: Vector2i, b: Vector2i) -> bool:
	_swap_gems(a, b)
	var matched := not _find_matches().is_empty()
	_swap_gems(a, b)
	return matched


func _collect_gem_types() -> Array[int]:
	var types: Array[int] = []
	for y in range(grid_height):
		for x in range(grid_width):
			var gem_type := _get_gem(Vector2i(x, y))
			if _is_match_gem(gem_type):
				types.append(gem_type)
	return types


func _apply_gem_types(types: Array[int]) -> void:
	var index := 0
	for y in range(grid_height):
		for x in range(grid_width):
			var pos := Vector2i(x, y)
			if not _is_match_gem(_get_gem(pos)):
				continue
			_set_gem(pos, types[index])
			index += 1


func _shuffle_until_playable() -> bool:
	var types := _collect_gem_types()
	if types.is_empty():
		return false
	for _attempt in range(MAX_SHUFFLE_ATTEMPTS):
		types.shuffle()
		_apply_gem_types(types)
		if _find_matches().is_empty() and _has_possible_moves():
			return true
	return false


func _ensure_playable_board(generation: int) -> void:
	if not _is_generation_current(generation):
		return
	if has_drain_path():
		return
	if _has_possible_moves():
		return
	await _wait_for_lava_idle(generation)
	if not _is_generation_current(generation):
		return
	if has_drain_path():
		return
	if _has_possible_moves():
		return
	await _animate_board_shuffle(generation)


func _wait_for_lava_idle(generation: int) -> void:
	while _is_generation_current(generation) and is_lava_animating():
		await get_tree().process_frame


func _animate_board_shuffle(generation: int) -> void:
	if not _is_generation_current(generation):
		return
	if has_drain_path():
		return
	await _animate_shuffle_announcement(generation)
	if not _is_generation_current(generation):
		return
	_kill_tween()
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true)
	for gem in _gem_views:
		if not gem.visible:
			continue
		_active_tween.tween_property(gem, "modulate:a", 0.25, SHUFFLE_FADE_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await _active_tween.finished
	_active_tween = null
	if not _is_generation_current(generation):
		_set_shuffle_label_visible(false)
		return
	if not _shuffle_until_playable():
		_fill_grid_without_matches()
		while not _find_matches().is_empty() or not _has_possible_moves():
			_fill_grid_without_matches()
			if not _shuffle_until_playable():
				break
	_refresh_all_gems()
	_reset_gem_positions()
	if not _is_generation_current(generation):
		_set_shuffle_label_visible(false)
		return
	_kill_tween()
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true)
	for gem in _gem_views:
		if not gem.visible:
			continue
		_active_tween.tween_property(gem, "modulate:a", 1.0, SHUFFLE_FADE_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _active_tween.finished
	_active_tween = null
	_set_shuffle_label_visible(false)


func _animate_shuffle_announcement(generation: int) -> void:
	_ensure_shuffle_label()
	_set_shuffle_label_visible(true)
	var flash_targets := _collect_match_gem_flash_targets()
	if flash_targets.is_empty():
		await _wait_if_current(generation, SHUFFLE_ANNOUNCE_HOLD)
		return
	_kill_tween()
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true)
	for entry in flash_targets:
		var gem: Sprite2D = entry.gem
		var base_scale: Vector2 = entry.base_scale
		_active_tween.tween_property(
			gem, "modulate", Color(MATCH_FLASH_BRIGHTNESS, MATCH_FLASH_BRIGHTNESS, MATCH_FLASH_BRIGHTNESS, 1.0), SHUFFLE_ANNOUNCE_FLASH_DURATION
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_active_tween.tween_property(
			gem, "scale", base_scale * MATCH_FLASH_SCALE, SHUFFLE_ANNOUNCE_FLASH_DURATION
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await _active_tween.finished
	_active_tween = null
	if not _is_generation_current(generation):
		return
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true)
	for entry in flash_targets:
		var gem: Sprite2D = entry.gem
		var base_scale: Vector2 = entry.base_scale
		_active_tween.tween_property(gem, "modulate", Color.WHITE, SHUFFLE_ANNOUNCE_FLASH_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_active_tween.tween_property(gem, "scale", base_scale, SHUFFLE_ANNOUNCE_FLASH_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await _active_tween.finished
	_active_tween = null
	if not _is_generation_current(generation):
		return
	await _wait_if_current(generation, SHUFFLE_ANNOUNCE_HOLD)


func _collect_match_gem_flash_targets() -> Array[Dictionary]:
	var flash_targets: Array[Dictionary] = []
	for y in range(grid_height):
		for x in range(grid_width):
			if not _is_match_gem(_get_gem(Vector2i(x, y))):
				continue
			var gem := _gem_at(Vector2i(x, y))
			if gem == null or not gem.visible:
				continue
			var base_scale := gem.scale
			gem.modulate = Color.WHITE
			gem.scale = base_scale
			flash_targets.append({
				"gem": gem,
				"base_scale": base_scale,
			})
	return flash_targets


func _ensure_shuffle_label() -> void:
	if _shuffle_label != null and is_instance_valid(_shuffle_label):
		_position_shuffle_label()
		return
	_shuffle_label = Label.new()
	_shuffle_label.name = "ShuffleLabel"
	_shuffle_label.text = "Shuffling"
	_shuffle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shuffle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_shuffle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shuffle_label.add_theme_font_size_override("font_size", 28)
	_shuffle_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.82, 1.0))
	_shuffle_label.add_theme_color_override("font_outline_color", Color(0.12, 0.1, 0.08, 1.0))
	_shuffle_label.add_theme_constant_override("outline_size", 6)
	_shuffle_label.z_index = 20
	add_child(_shuffle_label)
	_position_shuffle_label()


func _position_shuffle_label() -> void:
	if _shuffle_label == null:
		return
	_shuffle_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shuffle_label.set_offsets_preset(Control.PRESET_FULL_RECT)
	_shuffle_label.size = size


func _set_shuffle_label_visible(visible: bool) -> void:
	if _shuffle_label == null or not is_instance_valid(_shuffle_label):
		return
	_shuffle_label.visible = visible


func _random_gem_type() -> int:
	var type_count := mini(gem_type_count, _gem_textures.size())
	if type_count <= 0:
		type_count = mini(gem_type_count, GEM_PATHS.size())
	if type_count <= 0:
		return 0
	return randi() % type_count


func _get_gem(pos: Vector2i) -> int:
	if not _is_in_bounds(pos) or not _is_grid_valid():
		return EMPTY - 1
	return int(_grid[pos.y][pos.x])


func _set_gem(pos: Vector2i, gem_type: int) -> void:
	if not _is_in_bounds(pos) or not _is_grid_valid():
		return
	_grid[pos.y][pos.x] = gem_type


func _is_match_gem(gem_type: int) -> bool:
	return gem_type >= 0 and gem_type < MATCH_GEM_TYPES


func count_lava_cells() -> int:
	if not is_board_ready():
		return 0
	var total := 0
	for y in range(grid_height):
		for x in range(grid_width):
			if _get_gem(Vector2i(x, y)) == LAVA_GEM:
				total += 1
	return total


func has_drain_path() -> bool:
	if not is_board_ready():
		return false
	return get_drain_column() >= 0


func get_drain_column() -> int:
	if not is_board_ready():
		return -1
	for x in range(grid_width):
		var column_open := true
		for y in range(grid_height):
			if _is_match_gem(_get_gem(Vector2i(x, y))):
				column_open = false
				break
		if column_open:
			return x
	return -1


func accept_lava_from_above(x: int) -> bool:
	return accept_lava_into_column(x)


func accept_lava_into_column(x: int) -> bool:
	if not is_board_ready() or is_busy() or x < 0 or x >= grid_width:
		return false
	var poured := false
	for _i in range(LAVA_MICRO_POUR_BATCH):
		var entry := _find_pour_target_in_column(x)
		if entry.x < 0:
			break
		if _pour_lava_micro_into_cell(entry):
			poured = true
		else:
			break
	return poured


func _pour_lava_micro_into_cell(cell: Vector2i) -> bool:
	if not _is_in_bounds(cell) or _is_match_gem(_get_gem(cell)):
		return false
	if _get_gem(cell) == EMPTY:
		_set_gem(cell, LAVA_GEM)
		_lava_micro[cell.y][cell.x] = LavaMicro.new_slots()
	if LavaMicro.filled_count(_lava_micro[cell.y][cell.x]) >= LavaMicro.COUNT:
		return false
	for sub_y in range(LavaMicro.STRIDE - 1, -1, -1):
		for sub_x in range(LavaMicro.STRIDE):
			var idx := LavaMicro.sub_index(sub_x, sub_y)
			if _lava_micro[cell.y][cell.x][idx]:
				continue
			_lava_micro[cell.y][cell.x][idx] = true
			_refresh_lava_micro_cell(cell.x, cell.y)
			return true
	return false


func _find_pour_target_in_column(x: int) -> Vector2i:
	# First gap or partial lava below the orb stack (top-down), skipping orb cells.
	for y in range(grid_height):
		var pos := Vector2i(x, y)
		var gem_type := _get_gem(pos)
		if _is_match_gem(gem_type):
			continue
		if gem_type == EMPTY:
			return pos
		if gem_type == LAVA_GEM and LavaMicro.filled_count(_lava_micro[y][x]) < LavaMicro.COUNT:
			return pos
	return Vector2i(-1, -1)


func _find_lava_entry_cell(x: int) -> Vector2i:
	return _find_pour_target_in_column(x)


func settle_lava_column(x: int) -> void:
	_settle_lava_micro_column(x)


func _settle_lava_micro_column(x: int) -> Array:
	if x < 0 or x >= grid_width:
		return []
	var moves: Array = []
	var guard := 0
	while guard < 512:
		guard += 1
		var changed := false
		var gap_move := _try_gap_fill_move(x)
		if not gap_move.is_empty():
			moves.append(gap_move)
			changed = true
		var spill_move := _micro_spill_step_column(x)
		if not spill_move.is_empty():
			moves.append(spill_move)
			changed = true
		if not changed:
			break
	return moves


func _try_gap_fill_move(x: int) -> Dictionary:
	for y in range(grid_height - 1):
		var gap := Vector2i(x, y)
		if _get_gem(gap) != EMPTY:
			continue
		var source_y := -1
		for sy in range(y + 1, grid_height):
			if _get_gem(Vector2i(x, sy)) == LAVA_GEM and LavaMicro.filled_count(_lava_micro[sy][x]) > 0:
				source_y = sy
				break
		if source_y < 0:
			continue
		var from := Vector2i(x, source_y)
		var from_sub := _topmost_filled_micro_index(_lava_micro[source_y][x])
		if from_sub < 0:
			continue
		var sub_x: int = LavaMicro.sub_coords(from_sub).x
		_set_gem(gap, LAVA_GEM)
		_lava_micro[gap.y][gap.x] = LavaMicro.new_slots()
		var land_sub_y := LavaMicro.lowest_empty_sub_y(_lava_micro[gap.y][gap.x], sub_x)
		if land_sub_y < 0:
			_sync_lava_macro_from_micro(gap)
			continue
		var to_sub := LavaMicro.sub_index(sub_x, land_sub_y)
		_lava_micro[from.y][from.x][from_sub] = false
		_lava_micro[gap.y][gap.x][to_sub] = true
		_sync_lava_macro_from_micro(from)
		_sync_lava_macro_from_micro(gap)
		return {"from": from, "from_sub": from_sub, "to": gap, "to_sub": to_sub}
	return {}


func _topmost_filled_micro_index(slots: Array) -> int:
	for sub_y in range(LavaMicro.STRIDE):
		for sub_x in range(LavaMicro.STRIDE):
			var idx := LavaMicro.sub_index(sub_x, sub_y)
			if bool(slots[idx]):
				return idx
	return -1


func _micro_spill_step_column(x: int) -> Dictionary:
	for macro_y in range(grid_height):
		if _get_gem(Vector2i(x, macro_y)) != LAVA_GEM:
			continue
		var slots: Array = _lava_micro[macro_y][x]
		for sub_y in range(1, LavaMicro.STRIDE):
			for sub_x in range(LavaMicro.STRIDE):
				var idx := LavaMicro.sub_index(sub_x, sub_y)
				if not slots[idx]:
					continue
				var above_idx := LavaMicro.sub_index(sub_x, sub_y - 1)
				if not slots[above_idx]:
					continue
				for dir in [1, -1]:
					var nx: int = sub_x + dir
					if nx < 0 or nx >= LavaMicro.STRIDE:
						continue
					var spill_idx := LavaMicro.sub_index(nx, sub_y)
					if slots[spill_idx]:
						continue
					slots[idx] = false
					slots[spill_idx] = true
					var cell := Vector2i(x, macro_y)
					return {"from": cell, "from_sub": idx, "to": cell, "to_sub": spill_idx}
	return {}


func _sync_lava_macro_from_micro(cell: Vector2i) -> void:
	if not _is_in_bounds(cell):
		return
	if LavaMicro.filled_count(_lava_micro[cell.y][cell.x]) <= 0:
		_set_gem(cell, EMPTY)
		_lava_micro[cell.y][cell.x] = LavaMicro.new_slots()
	else:
		_set_gem(cell, LAVA_GEM)


func settle_all_lava() -> void:
	if not is_board_ready() or is_busy() or _lava_settle_animating:
		return
	_run_lava_settle_animation(-1)


func _settle_all_lava_internal(generation: int) -> void:
	await _run_lava_settle_animation(generation)


func _refresh_lava_micro_cell(x: int, y: int) -> void:
	if not _is_in_bounds(Vector2i(x, y)):
		return
	var micro_views: Array = _lava_micro_views[y][x]
	var slots: Array = _lava_micro[y][x]
	var gem_type := _get_gem(Vector2i(x, y))
	for sub_idx in range(LavaMicro.COUNT):
		var view: ColorRect = micro_views[sub_idx]
		if view == null:
			continue
		var filled: bool = gem_type == LAVA_GEM and bool(slots[sub_idx])
		view.visible = filled
		if filled:
			var sub := LavaMicro.sub_coords(sub_idx)
			var square := LavaMicro.square_rect(cell_size, LAVA_SQUARE_INSET, x, y, sub.x, sub.y)
			view.position = square.position
			view.size = square.size
			view.modulate = Color(1.0, 1.0, 1.0, 1.0)
	var gem := _gem_at(Vector2i(x, y))
	if gem:
		_set_gem_visual_type(gem, gem_type)


func _refresh_lava_column_visuals(x: int) -> void:
	if _lava_settle_animating:
		return
	for y in range(grid_height):
		_refresh_lava_micro_cell(x, y)


func _run_lava_settle_animation(generation: int) -> void:
	if not is_board_ready():
		return
	if generation >= 0 and not _is_generation_current(generation):
		return
	if _lava_settle_animating:
		return
	_lava_settle_animating = true
	var all_moves: Array = []
	for x in range(grid_width):
		all_moves.append_array(_settle_lava_micro_column(x))
	if generation >= 0 and not all_moves.is_empty() and _is_generation_current(generation):
		await _animate_lava_settle_moves(all_moves, generation)
	else:
		_refresh_all_lava_visuals()
	_lava_settle_animating = false


func _animate_lava_settle_moves(moves: Array, generation: int) -> void:
	if moves.is_empty() or not _is_generation_current(generation):
		return
	_refresh_all_lava_visuals()
	var tween := create_tween().bind_node(self).set_parallel(true)
	for move in moves:
		var from: Vector2i = move.from
		var to: Vector2i = move.to
		var from_sub: int = move.from_sub
		var to_sub: int = move.to_sub
		var view := _micro_view_at(to, to_sub)
		if view == null:
			continue
		var from_coords := LavaMicro.sub_coords(from_sub)
		var to_coords := LavaMicro.sub_coords(to_sub)
		var start_square := LavaMicro.square_rect(
			cell_size, LAVA_SQUARE_INSET, from.x, from.y, from_coords.x, from_coords.y
		)
		var end_square := LavaMicro.square_rect(
			cell_size, LAVA_SQUARE_INSET, to.x, to.y, to_coords.x, to_coords.y
		)
		view.position = start_square.position
		view.size = end_square.size
		view.visible = true
		view.modulate = Color(1.0, 1.0, 1.0, 1.0)
		var row_dist := maxi(1, absi(to.y - from.y))
		var duration := LAVA_SETTLE_MOVE_DURATION + float(row_dist - 1) * LAVA_SETTLE_MOVE_PER_ROW
		tween.tween_property(view, "position", end_square.position, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var tracked := _track_lava_tween(tween)
	await tracked.finished
	if not _is_generation_current(generation):
		return
	_refresh_all_lava_visuals()


func refresh_lava_visuals() -> void:
	_refresh_all_lava_visuals()


func _refresh_all_lava_visuals() -> void:
	if not is_board_ready():
		return
	for x in range(grid_width):
		_refresh_lava_column_visuals(x)


func step_lava_gravity() -> Dictionary:
	if not is_board_ready() or _busy:
		return {"result": "none"}
	settle_all_lava()
	return {"result": "settled"}


func _find_bottom_micro_in_column(x: int) -> Dictionary:
	for y in range(grid_height - 1, -1, -1):
		if _get_gem(Vector2i(x, y)) != LAVA_GEM:
			continue
		var slots: Array = _lava_micro[y][x]
		for sub_y in range(LavaMicro.STRIDE - 1, -1, -1):
			for sub_x in range(LavaMicro.STRIDE):
				var idx := LavaMicro.sub_index(sub_x, sub_y)
				if slots[idx]:
					return {"macro": Vector2i(x, y), "sub_idx": idx}
	return {}


func _micro_view_at(macro: Vector2i, sub_idx: int) -> ColorRect:
	if not _is_in_bounds(macro):
		return null
	if _lava_micro_views.size() <= macro.y or _lava_micro_views[macro.y].size() <= macro.x:
		return null
	var micro_views: Array = _lava_micro_views[macro.y][macro.x]
	if sub_idx < 0 or sub_idx >= micro_views.size():
		return null
	return micro_views[sub_idx] as ColorRect


func _remove_micro_unit(macro: Vector2i, sub_idx: int) -> void:
	if not _is_in_bounds(macro):
		return
	_lava_micro[macro.y][macro.x][sub_idx] = false
	_sync_lava_macro_from_micro(macro)


func _transfer_one_micro_unit(from: Vector2i, to: Vector2i, from_sub_idx: int, to_sub_idx: int) -> bool:
	if _get_gem(from) != LAVA_GEM or not _lava_micro[from.y][from.x][from_sub_idx]:
		return false
	if _get_gem(to) == EMPTY:
		_set_gem(to, LAVA_GEM)
		_lava_micro[to.y][to.x] = LavaMicro.new_slots()
	elif _get_gem(to) != LAVA_GEM:
		return false
	if _lava_micro[to.y][to.x][to_sub_idx]:
		return false
	_lava_micro[from.y][from.x][from_sub_idx] = false
	_lava_micro[to.y][to.x][to_sub_idx] = true
	_sync_lava_macro_from_micro(from)
	_sync_lava_macro_from_micro(to)
	return true


func _pick_spill_micro_from_src(src_x: int, y: int, drain_x: int) -> int:
	var edge_sub_x: int = LavaMicro.STRIDE - 1 if src_x < drain_x else 0
	for sub_y in range(LavaMicro.STRIDE - 1, -1, -1):
		var idx := LavaMicro.sub_index(edge_sub_x, sub_y)
		if _lava_micro[y][src_x][idx]:
			return idx
	return -1


func _pick_spill_micro_into_dest(dest_x: int, y: int, src_x: int) -> int:
	var edge_sub_x: int = 0 if src_x < dest_x else LavaMicro.STRIDE - 1
	for sub_y in range(LavaMicro.STRIDE - 1, -1, -1):
		var idx := LavaMicro.sub_index(edge_sub_x, sub_y)
		if not _lava_micro[y][dest_x][idx]:
			return idx
	return -1


func drain_lava_from_column(x: int) -> bool:
	if not is_board_ready() or x < 0 or x >= grid_width:
		return false
	var found := _find_bottom_micro_in_column(x)
	if found.is_empty():
		return false
	var macro: Vector2i = found.macro
	var sub_idx: int = found.sub_idx
	_remove_micro_unit(macro, sub_idx)
	_refresh_lava_micro_cell(macro.x, macro.y)
	return true


func peek_bottom_lava_in_column(x: int) -> Vector2i:
	if not is_board_ready() or x < 0 or x >= grid_width:
		return Vector2i(-1, -1)
	var found := _find_bottom_micro_in_column(x)
	if found.is_empty():
		return Vector2i(-1, -1)
	return found.macro


func spill_lava_toward_column(drain_x: int) -> bool:
	if not is_board_ready() or drain_x < 0 or drain_x >= grid_width:
		return false
	for y in range(grid_height - 1, -1, -1):
		var drain_pos := Vector2i(drain_x, y)
		var drain_type := _get_gem(drain_pos)
		if drain_type != EMPTY and drain_type != LAVA_GEM:
			continue
		if drain_type == LAVA_GEM and LavaMicro.filled_count(_lava_micro[y][drain_x]) >= LavaMicro.COUNT:
			continue
		for offset in [-1, 1]:
			var src := Vector2i(drain_x + offset, y)
			if _get_gem(src) != LAVA_GEM:
				continue
			var from_sub := _pick_spill_micro_from_src(src.x, y, drain_x)
			if from_sub < 0:
				continue
			var to_sub := _pick_spill_micro_into_dest(drain_x, y, src.x)
			if to_sub < 0:
				continue
			var from_view := _micro_view_at(src, from_sub)
			var start_pos := from_view.position if from_view else Vector2.ZERO
			if not _transfer_one_micro_unit(src, drain_pos, from_sub, to_sub):
				continue
			var to_view := _micro_view_at(drain_pos, to_sub)
			if to_view:
				var sub := LavaMicro.sub_coords(to_sub)
				var end_square := LavaMicro.square_rect(cell_size, LAVA_SQUARE_INSET, drain_x, y, sub.x, sub.y)
				to_view.position = start_pos
				to_view.size = end_square.size
				to_view.visible = true
				var spill_tween := create_tween().bind_node(self)
				spill_tween.tween_property(to_view, "position", end_square.position, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				_track_lava_tween(spill_tween)
			_refresh_lava_micro_cell(src.x, y)
			_refresh_lava_micro_cell(drain_x, y)
			return true
	return false


func settle_lava_toward_drain(drain_x: int, max_passes: int = 32) -> void:
	if not is_board_ready() or drain_x < 0:
		return
	for _pass in range(max_passes):
		var spilled := false
		while spill_lava_toward_column(drain_x):
			spilled = true
		settle_all_lava()
		if not spilled:
			break


func animate_lava_fall_out(pos: Vector2i, fall_duration: float = 0.58) -> void:
	if not is_board_ready():
		return
	var generation := _board_generation
	var found := _find_bottom_micro_in_column(pos.x)
	if found.is_empty():
		if _is_in_bounds(pos):
			_set_gem(pos, EMPTY)
			_refresh_cell_visual(pos)
		return
	var macro: Vector2i = found.macro
	var sub_idx: int = found.sub_idx
	var view := _micro_view_at(macro, sub_idx)
	var sub := LavaMicro.sub_coords(sub_idx)
	var home_square := LavaMicro.square_rect(cell_size, LAVA_SQUARE_INSET, macro.x, macro.y, sub.x, sub.y)
	_remove_micro_unit(macro, sub_idx)
	if view == null:
		_refresh_lava_micro_cell(macro.x, macro.y)
		return
	var fall_cells := (grid_height - macro.y) + 2
	var fall_pixels := float(fall_cells * cell_size)
	var target := home_square.position + Vector2(0.0, fall_pixels)
	view.visible = true
	view.modulate = Color(1.0, 1.0, 1.0, 1.0)
	var tween := _track_lava_tween(create_tween().bind_node(self))
	tween.set_parallel(true)
	tween.tween_property(view, "position", target, fall_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(view, "modulate:a", 0.0, fall_duration)
	await tween.finished
	if generation != _board_generation or not is_instance_valid(view):
		return
	view.visible = false
	view.modulate = Color(1.0, 1.0, 1.0, 1.0)
	view.position = home_square.position
	view.size = home_square.size
	_refresh_lava_micro_cell(macro.x, macro.y)


func settle_lava_in_column(x: int) -> void:
	if not is_board_ready() or x < 0 or x >= grid_width:
		return
	for _i in range(grid_height):
		settle_lava_column(x)


func animate_lava_drain(pos: Vector2i, extra_cells: int = 2) -> void:
	await animate_lava_fall_out(pos)


func column_has_match_gems(x: int) -> bool:
	if not is_board_ready() or x < 0 or x >= grid_width:
		return true
	for y in range(grid_height):
		if _is_match_gem(_get_gem(Vector2i(x, y))):
			return true
	return false


func _refresh_cell_visual(pos: Vector2i) -> void:
	var gem := _gem_at(pos)
	if gem:
		_set_gem_visual_type(gem, _get_gem(pos))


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
	_set_gem_visual_type(gem, gem_type)


func _set_gem_visual_type(gem: Sprite2D, gem_type: int) -> void:
	var gem_size: float = gem.get_meta("gem_size")
	var pos: Vector2i = gem.get_meta("grid_pos")
	if not _lava_settle_animating and _is_in_bounds(pos):
		var micro_views: Array = _lava_micro_views[pos.y][pos.x]
		var slots: Array = _lava_micro[pos.y][pos.x]
		for sub_idx in range(LavaMicro.COUNT):
			var view: ColorRect = micro_views[sub_idx]
			if view == null:
				continue
			var filled: bool = gem_type == LAVA_GEM and bool(slots[sub_idx])
			view.visible = filled
			if filled:
				var sub := LavaMicro.sub_coords(sub_idx)
				var square := LavaMicro.square_rect(cell_size, LAVA_SQUARE_INSET, pos.x, pos.y, sub.x, sub.y)
				view.position = square.position
				view.size = square.size
	if gem_type == EMPTY:
		gem.visible = false
		gem.texture = null
	elif gem_type == LAVA_GEM:
		gem.visible = false
		gem.texture = null
	elif _gem_textures.is_empty():
		gem.visible = false
		gem.texture = null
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
