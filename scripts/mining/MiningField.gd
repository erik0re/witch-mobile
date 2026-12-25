class_name MiningField
extends ForagingField
## Mining play area. Same harvest loop as foraging: the pet comes in at the
## top entrance, walks to the nearest free find, and leaves at the bottom
## exit. Finds come from MineCatalog.


func _circle_job() -> String:
	return CircleBuffs.MINE


func _enter_tree() -> void:
	GameState.set_job_live(IdleSim.JOB_MINING, true)


func _exit_tree() -> void:
	GameState.set_job_live(IdleSim.JOB_MINING, false)


func entrance_point() -> Vector2:
	var area := _area()
	return Vector2(area.get_center().x, area.position.y + SPOT_RADIUS)


func exit_point() -> Vector2:
	var area := _area()
	return Vector2(area.get_center().x, area.end.y - SPOT_RADIUS)


func _inward() -> Vector2:
	return Vector2(0.0, SPOT_RADIUS + 8.0)


func _reach_mult(uid: String) -> float:
	return PetLevels.mining_gather_radius_mult(uid)


func _gather_radius() -> float:
	var pet := _radius_pet if _radius_pet != null else get_pet()
	if pet == null:
		return 0.0
	return GATHER_RADIUS_TILES * _tile_px() * PetLevels.mining_gather_radius_mult(pet.pet_uid)


func _roll_find() -> Dictionary:
	return MineCatalog.pick(_rng, GameState.mine_level)
