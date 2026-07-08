class_name LavaPhysicsGrid
extends RefCounted

enum Terrain { EMPTY, WALL }

enum StepResult { NONE, MOVED_DOWN, SPILLED }

var grid_width: int = 8
var grid_height: int = 8

var _terrain: Array = []
var _blobs: Dictionary = {}


func clear() -> void:
	_terrain.clear()
	_blobs.clear()


func resize(width: int, height: int) -> void:
	grid_width = width
	grid_height = height
	_terrain.clear()
	for y in range(height):
		var row: Array = []
		row.resize(width)
		row.fill(Terrain.EMPTY)
		_terrain.append(row)
	_blobs.clear()


func set_terrain(cell: Vector2i, terrain: Terrain) -> void:
	if not _in_bounds(cell):
		return
	_terrain[cell.y][cell.x] = terrain


func get_terrain(cell: Vector2i) -> Terrain:
	if not _in_bounds(cell):
		return Terrain.WALL
	return _terrain[cell.y][cell.x] as Terrain


func get_blob(cell: Vector2i) -> LavaBlob:
	return _blobs.get(cell) as LavaBlob


func place_blob(cell: Vector2i, blob: LavaBlob) -> void:
	if blob == null or not _can_hold_lava(cell):
		return
	blob.cell = cell
	_blobs[cell] = blob


func remove_blob(cell: Vector2i) -> LavaBlob:
	var blob: LavaBlob = _blobs.get(cell)
	_blobs.erase(cell)
	return blob


func has_blob(cell: Vector2i) -> bool:
	return _blobs.has(cell)


func blob_count() -> int:
	return _blobs.size()


func clear_blobs() -> void:
	_blobs.clear()


func remove_bottom_blob_in_column(x: int) -> LavaBlob:
	for y in range(grid_height - 1, -1, -1):
		var cell := Vector2i(x, y)
		if has_blob(cell):
			return remove_blob(cell)
	return null


func peek_bottom_blob_in_column(x: int) -> Vector2i:
	for y in range(grid_height - 1, -1, -1):
		var cell := Vector2i(x, y)
		if has_blob(cell):
			return cell
	return Vector2i(-1, -1)


func step_overflow_into_drain(drain_x: int) -> Dictionary:
	if drain_x < 0 or drain_x >= grid_width:
		return _make_step(StepResult.NONE, Vector2i(-1, -1), Vector2i(-1, -1), null)
	for y in range(grid_height - 1, -1, -1):
		var drain_cell := Vector2i(drain_x, y)
		if not _can_hold_lava(drain_cell):
			continue
		for offset in [-1, 1]:
			var src := Vector2i(drain_x + offset, y)
			if not has_blob(src):
				continue
			var blob := get_blob(src)
			_move_blob(blob, src, drain_cell)
			return _make_step(StepResult.SPILLED, src, drain_cell, blob)
	return _make_step(StepResult.NONE, Vector2i(-1, -1), Vector2i(-1, -1), null)


func settle_toward_drain(drain_x: int, max_steps: int = 64) -> void:
	for _i in range(max_steps):
		var overflow := step_overflow_into_drain(drain_x)
		if overflow.get("result") == StepResult.SPILLED:
			continue
		var step := step_gravity()
		if step.get("result") == StepResult.MOVED_DOWN:
			continue
		step = step_spill()
		if step.get("result") == StepResult.SPILLED:
			continue
		break


## New lava enters the topmost open micro-cell (left-to-right, top-to-bottom).
func find_pour_cell() -> Vector2i:
	for y in range(grid_height):
		for x in range(grid_width):
			var cell := Vector2i(x, y)
			if _can_hold_lava(cell):
				return cell
	return Vector2i(-1, -1)


func spawn_blob_at(cell: Vector2i) -> LavaBlob:
	if not _can_hold_lava(cell):
		return null
	var blob := LavaBlob.new()
	place_blob(cell, blob)
	return blob


func settle_all(max_steps: int = 512) -> void:
	for _i in range(max_steps):
		var step := step_gravity()
		if step.get("result") == StepResult.MOVED_DOWN:
			continue
		step = step_spill()
		if step.get("result") == StepResult.SPILLED:
			continue
		break


func step_gravity() -> Dictionary:
	for y in range(grid_height - 1):
		for x in range(grid_width):
			var cell := Vector2i(x, y)
			var blob := get_blob(cell)
			if blob == null:
				continue
			var below := Vector2i(x, y + 1)
			if _can_hold_lava(below):
				_move_blob(blob, cell, below)
				return _make_step(StepResult.MOVED_DOWN, cell, below, blob)
	return _make_step(StepResult.NONE, Vector2i(-1, -1), Vector2i(-1, -1), null)


## Spill when lava above is pressing down and there is a gap on the same row.
## Scans rows bottom-up, left-to-right so width fills before height grows.
func step_spill() -> Dictionary:
	for y in range(grid_height - 1, -1, -1):
		for x in range(grid_width):
			var cell := Vector2i(x, y)
			if not _is_pressured(cell):
				continue
			var right := Vector2i(x + 1, y)
			if _can_hold_lava(right):
				var blob := get_blob(cell)
				_move_blob(blob, cell, right)
				return _make_step(StepResult.SPILLED, cell, right, blob)
			var left := Vector2i(x - 1, y)
			if _can_hold_lava(left):
				var blob := get_blob(cell)
				_move_blob(blob, cell, left)
				return _make_step(StepResult.SPILLED, cell, left, blob)
	return _make_step(StepResult.NONE, Vector2i(-1, -1), Vector2i(-1, -1), null)


func _is_pressured(cell: Vector2i) -> bool:
	if not has_blob(cell):
		return false
	if cell.y <= 0:
		return false
	return has_blob(Vector2i(cell.x, cell.y - 1))


func _make_step(result: StepResult, from_cell: Vector2i, to_cell: Vector2i, blob: LavaBlob) -> Dictionary:
	return {
		"result": result,
		"from": from_cell,
		"to": to_cell,
		"blob": blob,
	}


func _move_blob(blob: LavaBlob, from: Vector2i, to: Vector2i) -> void:
	_blobs.erase(from)
	blob.cell = to
	_blobs[to] = blob


func _can_hold_lava(cell: Vector2i) -> bool:
	if not _in_bounds(cell):
		return false
	if get_terrain(cell) == Terrain.WALL:
		return false
	return not has_blob(cell)


func _in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < grid_width and cell.y >= 0 and cell.y < grid_height
