class_name MiningHub
extends ForagingHub
## Mining screen. The foraging screen with a dark cracked ground and the mining
## level ladder. Pets come in at the entrance and dig the nearest ores, stones,
## and fossils, one find at a time. Upgrades buys an extra pet slot once mining
## opens, and only shows while a slot can be bought.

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


func _job_location() -> String:
	return GameState.PET_LOCATION_MINING


func _job_active() -> bool:
	return GameState.is_mining_active()


func _job_entry() -> Dictionary:
	return GameState.get_mining_pet()


func _job_entries() -> Array[Dictionary]:
	return GameState.get_mining_pets()


func _assign_job_pet(uid: String) -> bool:
	if not _swap_uid.is_empty():
		return GameState.replace_mining_pet(_swap_uid, uid)
	return GameState.start_mining(uid)


func _uses_extra_slots() -> bool:
	return true


func _slots_free() -> int:
	return GameState.mining_slots_free()


func _job_slot_count() -> int:
	return GameState.mining_slot_limit()


func _slot_job() -> String:
	return "mining"


func _make_slot_upgrades() -> UpgradesPanel:
	return MiningUpgradesPanel.new()


func _replace_job_pet(old_uid: String, uid: String) -> bool:
	return GameState.replace_mining_pet(old_uid, uid)


func _make_field() -> ForagingField:
	return MiningField.new()


func _make_level_menu() -> LevelSelectMenu:
	return MineLevelMenu.new()


func _current_level_id() -> String:
	return GameState.mine_level


func _apply_level(level_id: String) -> void:
	GameState.set_mine_level(level_id)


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
