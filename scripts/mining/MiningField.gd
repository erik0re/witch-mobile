class_name MiningField
extends ForagingField
## Mining play area. Same gather loop as foraging, and the same dirt path
## sheet. The path runs from the top of the screen to the bottom, and the
## finds come from MineCatalog.


func _circle_job() -> String:
	return CircleBuffs.MINE


func _enter_tree() -> void:
	GameState.set_job_live(IdleSim.JOB_MINING, true)


func _exit_tree() -> void:
	GameState.set_job_live(IdleSim.JOB_MINING, false)


func _begin_leaving() -> void:
	_state = State.LEAVING
	_leave_target = Vector2(_pet.position.x, size.y + OFFSCREEN_PX)


func _gather_radius() -> float:
	if _pet == null:
		return 0.0
	return GATHER_RADIUS_TILES * _tile_px() * PetLevels.mining_gather_radius_mult(_pet.pet_uid)


func _layout_route(cells: Array[Vector2i], cols: int, rows: int, origin: Vector2, tile: float, feet: Vector2) -> void:
	var col := _rng.randi_range(floori(cols * 0.25), cols - 1 - floori(cols * 0.25))
	## Turns never happen in back-to-back rows (or the first / last one), so
	## the path stays one tile wide and enters / exits vertically.
	var turned_last := true
	for row in rows:
		cells.append(Vector2i(col, row))
		if row == rows - 1 or turned_last or _rng.randf() >= TURN_CHANCE:
			turned_last = false
			continue
		turned_last = true
		var dir := -1 if _rng.randf() < 0.5 else 1
		for _i in _rng.randi_range(1, MAX_TURN_RUN):
			if col + dir < 0 or col + dir >= cols:
				break
			col += dir
			cells.append(Vector2i(col, row))

	var entry := _cell_center(cells[0], origin, tile)
	_route.append(Vector2(entry.x, -OFFSCREEN_PX) + feet)
	for i in cells.size():
		var prev := cells[i] + Vector2i.UP if i == 0 else cells[i - 1]
		var next := cells[i] + Vector2i.DOWN if i == cells.size() - 1 else cells[i + 1]
		_add_path_cell(cells[i], [prev - cells[i], next - cells[i]], origin, tile)
		_route.append(_cell_center(cells[i], origin, tile) + feet)
	_route.append(Vector2(_route[_route.size() - 1].x, size.y + OFFSCREEN_PX))


func _roll_find() -> Dictionary:
	return MineCatalog.pick(_rng, GameState.mine_level)
