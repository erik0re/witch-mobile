class_name PotionPipesBoard
extends Control
## 10×5 potion-pipe grid: vats on the top row, play tiles in the middle, bottles on the bottom.

signal feed_resolved(batch: Dictionary)
signal pour_started(batch: Dictionary)
signal board_updated

const ROWS := 10
const COLS := 5
const SOURCE_ROW := 0
const SINK_ROW := 9
const PLAY_ROW0 := 1
const PLAY_ROW1 := 8

const OPEN_N := PotionPipeCell.OPEN_N
const OPEN_E := PotionPipeCell.OPEN_E
const OPEN_S := PotionPipeCell.OPEN_S
const OPEN_W := PotionPipeCell.OPEN_W
const C_NONE := PotionPipeCell.C_NONE
const C_RED := PotionPipeCell.C_RED
const C_YELLOW := PotionPipeCell.C_YELLOW
const C_BLUE := PotionPipeCell.C_BLUE
const C_ORANGE := PotionPipeCell.C_ORANGE
const C_PURPLE := PotionPipeCell.C_PURPLE
const C_GREEN := PotionPipeCell.C_GREEN
const C_PINK := PotionPipeCell.C_PINK

const SOURCE_COLS := [0, 2, 4]
const SOURCE_COLORS := [C_RED, C_YELLOW, C_BLUE]
const FEED_DELAY := 0.28
const FILL_HOLD := 0.65
const LIQUID_LAYER_STEP := 0.04

const _DIR_BITS := [OPEN_N, OPEN_E, OPEN_S, OPEN_W]
const _DIR_DELTA := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const _DIR_OPP := [OPEN_S, OPEN_W, OPEN_N, OPEN_E]

var _cells: Array = [] ## row-major PotionPipeCell
var _input_enabled := true
var _feed_timer: Timer
var _fill_timer: Timer
var _rng := RandomNumberGenerator.new()
var _laying_out := false
var _view_size := Vector2.ZERO
var _sink_cols: Array[int] = [4]
var _cell_side := 0.0
var _pending_batch: Dictionary = {}
var _pouring := false
var _liquid_gen := 0
var _liquid_busy := false
var _flow_dist: PackedInt32Array = PackedInt32Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rng.randomize()
	_feed_timer = Timer.new()
	_feed_timer.one_shot = true
	_feed_timer.wait_time = FEED_DELAY
	_feed_timer.timeout.connect(_on_feed_timeout)
	add_child(_feed_timer)
	_fill_timer = Timer.new()
	_fill_timer.one_shot = true
	_fill_timer.wait_time = FILL_HOLD
	_fill_timer.timeout.connect(_on_fill_hold_timeout)
	add_child(_fill_timer)
	_build_grid()
	resized.connect(_on_board_resized)
	call_deferred("_on_board_resized")


func set_input_enabled(enabled: bool) -> void:
	_input_enabled = enabled
	if not enabled:
		_feed_timer.stop()
	elif not _pouring and not _liquid_busy and _any_sink_has_juice() and _feed_timer.is_stopped():
		_feed_timer.start()


func reset_board(sink_count: int = 1) -> void:
	_feed_timer.stop()
	_fill_timer.stop()
	_pouring = false
	_liquid_gen += 1
	_liquid_busy = false
	_pending_batch.clear()
	_pick_sink_cols(sink_count)
	for y in range(ROWS):
		for x in range(COLS):
			var cell := get_cell(x, y)
			if cell == null:
				continue
			if y == SOURCE_ROW:
				_setup_source_col(cell, x)
			elif y == SINK_ROW:
				if _is_sink_col(x, sink_count):
					cell.configure(Vector2i(x, y), PotionPipeCell.Kind.SINK)
					cell.set_flow_color(C_NONE)
					cell.clear_bottle()
				else:
					cell.configure(Vector2i(x, y), PotionPipeCell.Kind.EMPTY)
					cell.set_flow_color(C_NONE)
			else:
				_fill_play_cell(cell, true)
	recolor()


func get_cell(x: int, y: int) -> PotionPipeCell:
	if x < 0 or y < 0 or x >= COLS or y >= ROWS:
		return null
	return _cells[y * COLS + x] as PotionPipeCell


func cell_side() -> float:
	return _cell_side


func sink_cells() -> Array[PotionPipeCell]:
	var out: Array[PotionPipeCell] = []
	for x in range(COLS):
		var cell := get_cell(x, SINK_ROW)
		if cell != null and cell.kind == PotionPipeCell.Kind.SINK:
			out.append(cell)
	return out


func active_sink_count() -> int:
	return sink_cells().size()


func set_sink_layout(sink_count: int) -> void:
	_feed_timer.stop()
	_fill_timer.stop()
	_pouring = false
	_pending_batch.clear()
	_pick_sink_cols(sink_count)
	for x in range(COLS):
		var cell := get_cell(x, SINK_ROW)
		if cell == null:
			continue
		if _is_sink_col(x, sink_count):
			if cell.kind != PotionPipeCell.Kind.SINK:
				cell.configure(Vector2i(x, SINK_ROW), PotionPipeCell.Kind.SINK)
				cell.set_flow_color(C_NONE)
		else:
			cell.configure(Vector2i(x, SINK_ROW), PotionPipeCell.Kind.EMPTY)
			cell.set_flow_color(C_NONE)
			cell.clear_bottle()
	recolor()


func playable_count() -> int:
	var n := 0
	for y in range(PLAY_ROW0, PLAY_ROW1 + 1):
		for x in range(COLS):
			var cell := get_cell(x, y)
			if cell != null and cell.is_playable():
				n += 1
	return n


func recolor() -> void:
	var old_dist := _flow_dist.duplicate()
	var reach: Array = []
	reach.resize(ROWS * COLS)
	for i in range(reach.size()):
		reach[i] = C_NONE
	for i in range(SOURCE_COLS.size()):
		var x: int = SOURCE_COLS[i]
		var mask: int = SOURCE_COLORS[i]
		_flood(x, SOURCE_ROW, mask, reach)
	for y in range(ROWS):
		for x in range(COLS):
			var cell := get_cell(x, y)
			if cell == null:
				continue
			if cell.kind == PotionPipeCell.Kind.SOURCE:
				continue
			if cell.kind == PotionPipeCell.Kind.EMPTY:
				cell.set_flow_color(C_NONE)
				continue
			cell.set_flow_color(int(reach[y * COLS + x]))
	_flow_dist = _compute_flow_dist(reach)
	board_updated.emit()
	if _pouring:
		return
	_liquid_gen += 1
	_sync_liquid(_liquid_gen, old_dist)


static func color_for_mask(mask: int) -> Color:
	return PotionPipeCell.color_for_mask(mask)


static func color_name(mask: int) -> String:
	match mask:
		C_RED:
			return "red"
		C_YELLOW:
			return "yellow"
		C_BLUE:
			return "blue"
		C_ORANGE:
			return "orange"
		C_PURPLE:
			return "purple"
		C_GREEN:
			return "green"
		C_PINK:
			return "pink"
		_:
			return "clear"


static func random_bottle_color(rng: RandomNumberGenerator, mix_depth: int) -> int:
	var pool: Array[int] = [C_RED, C_YELLOW, C_BLUE]
	if mix_depth >= 2:
		pool.append_array([C_ORANGE, C_PURPLE, C_GREEN])
	if mix_depth >= 3:
		pool.append(C_PINK)
	return pool[rng.randi_range(0, pool.size() - 1)]


func _build_grid() -> void:
	_cells.clear()
	for y in range(ROWS):
		for x in range(COLS):
			var cell := PotionPipeCell.new()
			cell.name = "Pipe_%d_%d" % [x, y]
			cell.rotate_requested.connect(_on_cell_rotate)
			add_child(cell)
			_cells.append(cell)
			if y == SOURCE_ROW:
				_setup_source_col(cell, x)
			elif y == SINK_ROW:
				if x == 4:
					cell.configure(Vector2i(x, y), PotionPipeCell.Kind.SINK)
				else:
					cell.configure(Vector2i(x, y), PotionPipeCell.Kind.EMPTY)
			else:
				cell.grid_pos = Vector2i(x, y)
				_fill_play_cell(cell, true)


func _setup_source_col(cell: PotionPipeCell, x: int) -> void:
	var idx := SOURCE_COLS.find(x)
	if idx < 0:
		cell.configure(Vector2i(x, SOURCE_ROW), PotionPipeCell.Kind.EMPTY)
		cell.set_flow_color(C_NONE)
		return
	cell.configure(Vector2i(x, SOURCE_ROW), PotionPipeCell.Kind.SOURCE)
	cell.color_mask = SOURCE_COLORS[idx]
	cell.queue_redraw()


func _fill_play_cell(cell: PotionPipeCell, allow_fruit: bool) -> void:
	var roll := _rng.randf()
	var kind := PotionPipeCell.Kind.ELBOW
	if roll < 0.22:
		kind = PotionPipeCell.Kind.STRAIGHT
	elif roll < 0.52:
		kind = PotionPipeCell.Kind.ELBOW
	elif roll < 0.82:
		kind = PotionPipeCell.Kind.TEE
	else:
		kind = PotionPipeCell.Kind.CROSS
	cell.configure(cell.grid_pos, kind, _rng.randi_range(0, 3))
	cell.set_flow_color(C_NONE)
	cell.fruit = PotionPipeCell.Fruit.NONE
	if allow_fruit:
		var fruit_roll := _rng.randf()
		if fruit_roll < 0.04:
			cell.fruit = PotionPipeCell.Fruit.CORE
		elif fruit_roll < 0.10:
			cell.fruit = PotionPipeCell.Fruit.STAR
		elif fruit_roll < 0.22:
			cell.fruit = PotionPipeCell.Fruit.BERRY
	cell.queue_redraw()


func apply_view_size(view: Vector2) -> void:
	if view.x < 8.0 or view.y < 8.0:
		return
	view = Vector2(floorf(view.x), floorf(view.y))
	if view.is_equal_approx(_view_size):
		return
	_view_size = view
	_layout_cells()


func _on_board_resized() -> void:
	apply_view_size(size)


func _layout_cells() -> void:
	if _laying_out or _cells.is_empty():
		return
	var view := _view_size
	if view.x < 8.0 or view.y < 8.0:
		return
	_laying_out = true
	var gap := 0.0
	var fit_w := (view.x - gap * float(COLS - 1)) / float(COLS)
	var fit_h := (view.y - gap * float(ROWS - 1)) / float(ROWS)
	var side := floorf(minf(fit_w, fit_h))
	var pipe_px := float(PotionPipeCell.PIPE_PX)
	var snapped := floorf(side / pipe_px) * pipe_px
	if snapped >= pipe_px:
		side = snapped
	if side < 8.0:
		_laying_out = false
		return
	_cell_side = side
	var grid_w := side * float(COLS) + gap * float(COLS - 1)
	var origin := Vector2(
		floorf(maxf(0.0, (view.x - grid_w) * 0.5)),
		0.0
	)
	for y in range(ROWS):
		for x in range(COLS):
			var cell := get_cell(x, y)
			if cell == null:
				continue
			cell.position = origin + Vector2(float(x) * (side + gap), float(y) * (side + gap))
			cell.size = Vector2(side, side)
	_laying_out = false
	board_updated.emit()


func _on_cell_rotate(cell: PotionPipeCell) -> void:
	if not _input_enabled or _pouring or cell == null or cell.locked:
		return
	_feed_timer.stop()
	cell.rotate_clockwise()
	recolor()


func _flood(start_x: int, start_y: int, mask: int, reach: Array) -> void:
	var start := get_cell(start_x, start_y)
	if start == null or start.kind == PotionPipeCell.Kind.EMPTY:
		return
	var queue: Array[Vector2i] = [Vector2i(start_x, start_y)]
	var seen := {}
	while not queue.is_empty():
		var pos: Vector2i = queue.pop_front()
		var key := _key(pos)
		if seen.has(key):
			continue
		seen[key] = true
		var idx := pos.y * COLS + pos.x
		reach[idx] = int(reach[idx]) | mask
		var cell := get_cell(pos.x, pos.y)
		if cell == null:
			continue
		for d in range(4):
			if not cell.opens(_DIR_BITS[d]):
				continue
			var next_pos: Vector2i = pos + _DIR_DELTA[d]
			var next := get_cell(next_pos.x, next_pos.y)
			if next == null or next.kind == PotionPipeCell.Kind.EMPTY:
				continue
			if not next.opens(_DIR_OPP[d]):
				continue
			if not seen.has(_key(next_pos)):
				queue.append(next_pos)


func _compute_flow_dist(reach: Array) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(ROWS * COLS)
	dist.fill(-1)
	var queue: Array[Vector2i] = []
	for i in range(SOURCE_COLS.size()):
		var x: int = SOURCE_COLS[i]
		var src := get_cell(x, SOURCE_ROW)
		if src == null or src.kind != PotionPipeCell.Kind.SOURCE:
			continue
		dist[SOURCE_ROW * COLS + x] = 0
		queue.append(Vector2i(x, SOURCE_ROW))
	while not queue.is_empty():
		var pos: Vector2i = queue.pop_front()
		var cell := get_cell(pos.x, pos.y)
		if cell == null:
			continue
		var d0 := dist[pos.y * COLS + pos.x]
		for d in range(4):
			if not cell.opens(_DIR_BITS[d]):
				continue
			var next_pos: Vector2i = pos + _DIR_DELTA[d]
			var next := get_cell(next_pos.x, next_pos.y)
			if next == null or next.kind == PotionPipeCell.Kind.EMPTY:
				continue
			if not next.opens(_DIR_OPP[d]):
				continue
			var nidx := next_pos.y * COLS + next_pos.x
			if dist[nidx] >= 0:
				continue
			if next.kind != PotionPipeCell.Kind.SOURCE and int(reach[nidx]) == C_NONE:
				continue
			dist[nidx] = d0 + 1
			queue.append(next_pos)
	return dist


func _sync_liquid(gen: int, old_dist: PackedInt32Array) -> void:
	_liquid_busy = true
	_feed_timer.stop()
	var drains: Array[Dictionary] = []
	var fills: Array[Dictionary] = []
	for y in range(ROWS):
		for x in range(COLS):
			var cell := get_cell(x, y)
			if cell == null or cell.kind == PotionPipeCell.Kind.EMPTY:
				continue
			var idx := y * COLS + x
			var od := old_dist[idx] if idx < old_dist.size() else -1
			var nd := _flow_dist[idx] if idx < _flow_dist.size() else -1
			## Drive the art toward the current connection, not the last mask
			## transition. Cancelled waves leave cells half-stacked; those still
			## need to fill or drain to match color_mask.
			if cell.color_mask == C_NONE:
				if cell.has_liquid():
					drains.append({"cell": cell, "dist": od if od >= 0 else 99})
			elif not cell.is_liquid_full():
				fills.append({"cell": cell, "dist": nd if nd >= 0 else 99})
	await _animate_flow_change(drains, fills, gen)
	if gen != _liquid_gen:
		return
	_liquid_busy = false
	if _pouring:
		return
	if _any_sink_has_juice() and _input_enabled:
		_feed_timer.start()
	else:
		_feed_timer.stop()


func _animate_flow_change(drains: Array[Dictionary], fills: Array[Dictionary], gen: int) -> void:
	## Drain the old branch and fill the new one on the same clock. Waiting for
	## every disconnected pipe to empty first is what made a turned elbow sit
	## idle for a couple of seconds before the other side started filling.
	var drain_waves := _group_dist_waves(drains)
	var fill_waves := _group_dist_waves(fills)
	var di := 0
	var fi := 0
	var drain_wave: Array[PotionPipeCell] = []
	var fill_wave: Array[PotionPipeCell] = []
	var step_cap := PotionPipeCell.LIQUID_LAYERS + 2
	var drain_steps := 0
	var fill_steps := 0
	while true:
		if gen != _liquid_gen:
			return
		if drain_wave.is_empty() and di < drain_waves.size():
			drain_wave = drain_waves[di]
			di += 1
			drain_steps = 0
		if fill_wave.is_empty() and fi < fill_waves.size():
			fill_wave = fill_waves[fi]
			fi += 1
			fill_steps = 0
		if drain_wave.is_empty() and fill_wave.is_empty():
			return
		var waited := false
		if not drain_wave.is_empty():
			var drain_done := true
			for cell in drain_wave:
				if not cell.peel_liquid_layer():
					drain_done = false
			drain_steps += 1
			if drain_done or drain_steps >= step_cap:
				drain_wave = []
			else:
				waited = true
		if not fill_wave.is_empty():
			var fill_done := true
			for cell in fill_wave:
				if not cell.add_liquid_layer():
					fill_done = false
			fill_steps += 1
			if fill_done or fill_steps >= step_cap:
				fill_wave = []
			else:
				waited = true
		if waited:
			await get_tree().create_timer(LIQUID_LAYER_STEP).timeout


func _group_dist_waves(items: Array[Dictionary]) -> Array:
	var waves: Array = []
	if items.is_empty():
		return waves
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("dist", 0)) < int(b.get("dist", 0))
	)
	var i := 0
	while i < items.size():
		var wave_dist := int(items[i].get("dist", 0))
		var wave: Array[PotionPipeCell] = []
		while i < items.size() and int(items[i].get("dist", 0)) == wave_dist:
			var cell := items[i].get("cell") as PotionPipeCell
			if cell != null:
				wave.append(cell)
			i += 1
		if not wave.is_empty():
			waves.append(wave)
	return waves


func _animate_layer_waves(items: Array[Dictionary], peel: bool, gen: int) -> void:
	if peel:
		await _animate_flow_change(items, [], gen)
	else:
		await _animate_flow_change([], items, gen)


func _any_sink_has_juice() -> bool:
	for cell in sink_cells():
		if cell.bottle_color != C_NONE and cell.color_mask != C_NONE:
			return true
	return false


func _on_feed_timeout() -> void:
	if not _input_enabled or _pouring:
		return
	var fed: Array[Dictionary] = []
	var used_keys := {}
	for cell in sink_cells():
		if cell.bottle_color == C_NONE or cell.color_mask == C_NONE:
			continue
		var component := _component_from(cell.grid_pos)
		var used: Array[PotionPipeCell] = []
		var fruit_bonus := 0
		for member in component:
			if member.kind == PotionPipeCell.Kind.SOURCE or member.kind == PotionPipeCell.Kind.SINK:
				used_keys[_key(member.grid_pos)] = true
			if member.is_playable() and member.color_mask != C_NONE:
				used.append(member)
				used_keys[_key(member.grid_pos)] = true
				match member.fruit:
					PotionPipeCell.Fruit.BERRY:
						fruit_bonus += 10
					PotionPipeCell.Fruit.STAR:
						fruit_bonus += 25
					PotionPipeCell.Fruit.CORE:
						fruit_bonus -= 10
					_:
						pass
		fed.append({
			"col": cell.grid_pos.x,
			"juice": cell.color_mask,
			"bottle": cell.bottle_color,
			"pipes": used.size(),
			"fruit": fruit_bonus,
			"match": cell.color_mask == cell.bottle_color,
			"used": used,
			"component": component,
		})
	if fed.is_empty():
		return
	var used_all := used_keys.size() >= playable_count() and playable_count() > 0
	_pouring = true
	_pending_batch = {
		"feeds": fed,
		"used_all": used_all,
	}
	var flush: Array[Dictionary] = []
	var seen_flush := {}
	for result in fed:
		var component: Array = result.get("component", result.get("used", []))
		for member_v in component:
			var member := member_v as PotionPipeCell
			if member == null or member.kind == PotionPipeCell.Kind.EMPTY:
				continue
			var key := _key(member.grid_pos)
			if seen_flush.has(key):
				continue
			seen_flush[key] = true
			var idx := member.grid_pos.y * COLS + member.grid_pos.x
			var nd := _flow_dist[idx] if idx < _flow_dist.size() else 99
			flush.append({"cell": member, "dist": nd if nd >= 0 else 99})
	_liquid_gen += 1
	var gen := _liquid_gen
	_liquid_busy = true
	await _animate_layer_waves(flush, true, gen)
	_liquid_busy = false
	if not _pouring:
		return
	pour_started.emit(_pending_batch)
	_fill_timer.start()


func _on_fill_hold_timeout() -> void:
	var batch := _pending_batch
	_pending_batch = {}
	if batch.is_empty():
		_pouring = false
		return
	var fed: Array = batch.get("feeds", [])
	for result in fed:
		var used_cells: Array = result.get("used", [])
		for member_v in used_cells:
			var member := member_v as PotionPipeCell
			if member != null:
				_fill_play_cell(member, true)
		var sink := get_cell(int(result.get("col", -1)), SINK_ROW)
		if sink != null:
			sink.clear_bottle()
			sink.set_flow_color(C_NONE)
	_pouring = false
	recolor()
	feed_resolved.emit(batch)


func _component_from(start: Vector2i) -> Array[PotionPipeCell]:
	var out: Array[PotionPipeCell] = []
	var queue: Array[Vector2i] = [start]
	var seen := {}
	while not queue.is_empty():
		var pos: Vector2i = queue.pop_front()
		var key := _key(pos)
		if seen.has(key):
			continue
		seen[key] = true
		var cell := get_cell(pos.x, pos.y)
		if cell == null or cell.kind == PotionPipeCell.Kind.EMPTY:
			continue
		out.append(cell)
		for d in range(4):
			if not cell.opens(_DIR_BITS[d]):
				continue
			var next_pos: Vector2i = pos + _DIR_DELTA[d]
			var next := get_cell(next_pos.x, next_pos.y)
			if next == null or next.kind == PotionPipeCell.Kind.EMPTY:
				continue
			if not next.opens(_DIR_OPP[d]):
				continue
			if not seen.has(_key(next_pos)):
				queue.append(next_pos)
	return out


func ensure_colors_solvable() -> void:
	## Stamp a hidden route for every waiting bottle so its exact mix can reach
	## it, then park those fittings off the solution so juice does not auto-pour.
	var solution := {}
	for cell in sink_cells():
		if cell.bottle_color == C_NONE:
			continue
		_stamp_color_path(cell.grid_pos.x, cell.bottle_color, solution)
	for key_v in solution.keys():
		var key := int(key_v)
		var pos := Vector2i(key % COLS, key / COLS)
		var cell := get_cell(pos.x, pos.y)
		if cell == null or not _in_play(pos):
			continue
		var need := int(solution[key])
		var kind := _kind_for_openings(need)
		var fruit := cell.fruit
		cell.configure(pos, kind, _parked_rotation(kind, need))
		cell.fruit = fruit
		cell.set_flow_color(C_NONE)
		cell.queue_redraw()


func _stamp_color_path(sink_x: int, color_mask: int, solution: Dictionary) -> void:
	var needed: Array[int] = []
	for i in range(SOURCE_COLS.size()):
		if (color_mask & SOURCE_COLORS[i]) != 0:
			needed.append(SOURCE_COLS[i])
	if needed.is_empty():
		return
	var mix_row := clampi(
		_mix_row_for_sink(sink_x) + _rng.randi_range(-1, 1),
		PLAY_ROW0 + 2,
		PLAY_ROW1 - 2
	)
	var junction := Vector2i(sink_x, mix_row)
	for sx in needed:
		var from_vat := _routed_path(Vector2i(sx, PLAY_ROW0), junction)
		_stamp_polyline(solution, from_vat, OPEN_N, 0)
	var to_bottle := _routed_path(junction, Vector2i(sink_x, PLAY_ROW1))
	_stamp_polyline(solution, to_bottle, 0, OPEN_S)


func _mix_row_for_sink(sink_x: int) -> int:
	var slot := SOURCE_COLS.find(sink_x)
	if slot < 0:
		slot = posmod(sink_x, SOURCE_COLS.size())
	return clampi(2 + slot * 2, PLAY_ROW0 + 1, PLAY_ROW1 - 1)


func _routed_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = [from]
	var x := from.x
	var y := from.y
	var guard := 0
	while (x != to.x or y != to.y) and guard < 48:
		guard += 1
		var room_down := to.y - y
		if x == to.x and room_down >= 2 and _rng.randf() < 0.85:
			var side := _jog_side(x)
			if side != 0:
				x += side
				path.append(Vector2i(x, y))
				y += 1
				path.append(Vector2i(x, y))
				x -= side
				path.append(Vector2i(x, y))
				if y < to.y:
					y += 1
					path.append(Vector2i(x, y))
				continue
		if y < to.y and (x == to.x or _rng.randf() < 0.45):
			y += 1
		elif x != to.x:
			x += 1 if to.x > x else -1
		elif y > to.y:
			y -= 1
		else:
			y += 1
		path.append(Vector2i(x, y))
	return path


func _jog_side(x: int) -> int:
	var options: Array[int] = []
	for side in [-1, 1]:
		var nx: int = x + int(side)
		if nx >= 0 and nx < COLS:
			options.append(int(side))
	if options.is_empty():
		return 0
	var prefer: Array[int] = []
	for side in options:
		if SOURCE_COLS.find(x + side) < 0:
			prefer.append(side)
	var pool := prefer if not prefer.is_empty() else options
	return pool[_rng.randi_range(0, pool.size() - 1)]


func _stamp_polyline(solution: Dictionary, cells: Array[Vector2i], extra_first: int, extra_last: int) -> void:
	var pts: Array[Vector2i] = []
	for cell in cells:
		if not _in_play(cell):
			continue
		if pts.is_empty():
			pts.append(cell)
			continue
		var prev: Vector2i = pts[pts.size() - 1]
		if prev == cell:
			continue
		while prev != cell:
			if prev.x != cell.x:
				prev.x += 1 if cell.x > prev.x else -1
			elif prev.y != cell.y:
				prev.y += 1 if cell.y > prev.y else -1
			else:
				break
			if _in_play(prev):
				pts.append(prev)
	if pts.is_empty():
		return
	for i in range(pts.size()):
		var mask := 0
		if i == 0:
			mask |= extra_first
		if i == pts.size() - 1:
			mask |= extra_last
		if i > 0:
			mask |= _dir_from_to(pts[i], pts[i - 1])
		if i < pts.size() - 1:
			mask |= _dir_from_to(pts[i], pts[i + 1])
		_sol_add(solution, pts[i].x, pts[i].y, mask)


func _dir_from_to(from: Vector2i, to: Vector2i) -> int:
	var delta := to - from
	if delta == Vector2i(0, -1):
		return OPEN_N
	if delta == Vector2i(1, 0):
		return OPEN_E
	if delta == Vector2i(0, 1):
		return OPEN_S
	if delta == Vector2i(-1, 0):
		return OPEN_W
	return 0


func _sol_add(solution: Dictionary, x: int, y: int, mask: int) -> void:
	if not _in_play(Vector2i(x, y)):
		return
	var key := _key(Vector2i(x, y))
	solution[key] = int(solution.get(key, 0)) | mask


func _kind_for_openings(mask: int) -> PotionPipeCell.Kind:
	var bits := 0
	for dir_bit in _DIR_BITS:
		if (mask & dir_bit) != 0:
			bits += 1
	if bits >= 4:
		return PotionPipeCell.Kind.CROSS
	if bits == 3:
		return PotionPipeCell.Kind.TEE
	if mask == OPEN_N | OPEN_S or mask == OPEN_E | OPEN_W:
		return PotionPipeCell.Kind.STRAIGHT
	return PotionPipeCell.Kind.ELBOW


func _parked_rotation(kind: PotionPipeCell.Kind, avoid_mask: int) -> int:
	for rot in range(4):
		if (PotionPipeCell.openings_for(kind, rot) & avoid_mask) != avoid_mask:
			return rot
	return _rng.randi_range(0, 3)


func _in_play(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < COLS and pos.y >= PLAY_ROW0 and pos.y <= PLAY_ROW1


func _pick_sink_cols(sink_count: int) -> void:
	var count := clampi(sink_count, 1, COLS)
	var pool: Array[int] = []
	for x in range(COLS):
		pool.append(x)
	_sink_cols.clear()
	for _i in range(count):
		var pick := _rng.randi_range(0, pool.size() - 1)
		_sink_cols.append(pool[pick])
		pool.remove_at(pick)


func _is_sink_col(x: int, _sink_count: int = 0) -> bool:
	return _sink_cols.has(x)


func _key(pos: Vector2i) -> int:
	return pos.y * COLS + pos.x
