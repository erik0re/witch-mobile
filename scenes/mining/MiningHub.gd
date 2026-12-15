class_name MiningHub
extends PetJobHubBase
## Mining screen. A dark cracked ground, a top-to-bottom path, and a Levels
## menu for the mining ladder. A chosen pet walks the path and gathers ores,
## stones, and fossils.

const BG_COLOR := Color(0.22, 0.08, 0.05, 1.0)
const FIELD_MARGIN_TOP := 120.0
const FIELD_GAP_ABOVE_HOTBAR := 54.0

var _field: MiningField
var _level_menu: MineLevelMenu
var _ground: TextureRect


func _background_color() -> Color:
	return BG_COLOR


func _backdrop_focus_tile() -> Vector2:
	return Vector2(-1.0, -1.0)


func _job_active() -> bool:
	return GameState.is_mining_active()


func _job_pet_uid() -> String:
	return str(GameState.get_mining_pet().get("uid", ""))


func _job_pet_node() -> CottagePet:
	return _field.get_pet() if _field != null else null


func _assign_job_pet(uid: String) -> bool:
	return GameState.start_mining(uid)


func _build_job_ui() -> void:
	_ground = TextureRect.new()
	_ground.name = "MiningGround"
	_ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ground.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ground.stretch_mode = TextureRect.STRETCH_TILE
	_ground.texture = load("res://assets/foraging/mining/ground.png")
	add_child(_ground)
	move_child(_ground, 0)

	_field = MiningField.new()
	_field.name = "MiningField"
	_field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_field)
	_field.pet_tapped.connect(show_pet_card)

	_level_menu = MineLevelMenu.new()
	_level_menu.name = "LevelMenu"
	add_child(_level_menu)
	GameState.renown_changed.connect(func() -> void:
		if _level_menu.is_open():
			_level_menu.refresh()
	)
	_layout_field()
	_layout_field.call_deferred()
	if _job_active():
		_field.resume.call_deferred(GameState.get_mining_pet())


func _on_job_pet_assigned(uid: String, previous_uid: String) -> void:
	var entry := GameState.get_mining_pet()
	if not _field.has_pet():
		_field.start(entry, _choose_button.get_rect().get_center())
	elif uid != previous_uid:
		_field.replace_pet(entry)


func _on_picker_opened() -> void:
	_field.set_paused(true)


func _on_picker_closed() -> void:
	_field.set_paused(false)


func _layout_scene() -> void:
	super._layout_scene()
	_layout_field()


func _layout_field() -> void:
	if _field == null:
		return
	_field.play_rect = Rect2(
		0.0,
		FIELD_MARGIN_TOP,
		size.x,
		maxf(0.0, size.y - FIELD_MARGIN_TOP - MenuPanelLayout.hotbar_reserve() - FIELD_GAP_ABOVE_HOTBAR)
	)
	if _hotbar != null and _level_menu != null:
		var bar := _hotbar.get_global_rect()
		_level_menu.position = Vector2(
			bar.position.x + (bar.size.x - _level_menu.size.x) * 0.5,
			bar.position.y - _level_menu.size.y
		)
