class_name MiningHub
extends ForagingHub
## Mining screen. The foraging screen with a dark cracked ground and the mining
## level ladder. One chosen pet comes in at the entrance and digs the nearest
## ores, stones, and fossils, one find at a time.

const MINE_BG_COLOR := Color(0.22, 0.08, 0.05, 1.0)
const GROUND_TEX := preload("res://assets/foraging/mining/ground.png")


func _background_color() -> Color:
	return MINE_BG_COLOR


func _backdrop_focus_tile() -> Vector2:
	return Vector2(-1.0, -1.0)


func _tutorial_place() -> StringName:
	return HomeButtonCatalog.MINING


func _tutorial_targets(step: String) -> Array:
	if step == Tutorial.MINE_LEVELS:
		return [_level_menu.header()] if not _home_menu.is_open() else []
	return super(step)


func _tutorial_poll(step: String) -> void:
	if step == Tutorial.MINE_LEVELS and _level_menu.is_open():
		Tutorial.finish(step)
		return
	super(step)


func _job_active() -> bool:
	return GameState.is_mining_active()


func _job_entry() -> Dictionary:
	return GameState.get_mining_pet()


func _job_entries() -> Array[Dictionary]:
	var pet := GameState.get_mining_pet()
	var out: Array[Dictionary] = []
	if not pet.is_empty():
		out.append(pet)
	return out


func _assign_job_pet(uid: String) -> bool:
	if not _swap_uid.is_empty() or GameState.get_mining_pet().is_empty():
		return GameState.start_mining(uid)
	return GameState.start_mining(uid)


func _uses_forage_slots() -> bool:
	return false


func _make_field() -> ForagingField:
	return MiningField.new()


func _make_level_menu() -> SeedMenu:
	return MineLevelMenu.new()


func _build_job_ui() -> void:
	var ground := TextureRect.new()
	ground.name = "MiningGround"
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ground.stretch_mode = TextureRect.STRETCH_TILE
	ground.texture = GROUND_TEX
	add_child(ground)
	move_child(ground, 0)
	super._build_job_ui()
	## Mining keeps its single pet, and swap still replaces that one miner.
	_swap_uid = ""
