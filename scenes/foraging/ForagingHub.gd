class_name ForagingHub
extends PetJobHubBase
## Foraging screen: a screen of the home forest as the background. Picking a pet sends it foraging along
## ForagingField's generated paths. Tapping the pet pauses it and reopens the
## pet list to swap foragers. The Levels drop-up, centered just above the
## hotbar, picks the foraging level (what the pet finds).

const BG_COLOR := Color(0.47, 0.62, 0.38, 1.0)
## Play area below the top bar and above the Levels menu.
const FIELD_MARGIN_TOP := 120.0
## Room above the hotbar for the drop-up menu.
const FIELD_GAP_ABOVE_HOTBAR := 54.0

var _field: ForagingField
var _level_menu: ForageLevelMenu


func _background_color() -> Color:
	return BG_COLOR


func _backdrop_focus_tile() -> Vector2:
	return Vector2(30.0, 36.0)


func _job_active() -> bool:
	return GameState.is_foraging_active()


func _job_pet_uid() -> String:
	return str(GameState.get_foraging_pet().get("uid", ""))


func _job_pet_node() -> CottagePet:
	return _field.get_pet() if _field != null else null


func _assign_job_pet(uid: String) -> bool:
	return GameState.start_foraging(uid)


func _build_job_ui() -> void:
	_field = ForagingField.new()
	_field.name = "ForagingField"
	_field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_field)
	_field.pet_tapped.connect(show_pet_card)

	_level_menu = ForageLevelMenu.new()
	_level_menu.name = "LevelMenu"
	add_child(_level_menu)
	GameState.renown_changed.connect(func() -> void:
		if _level_menu.is_open():
			_level_menu.refresh()
	)
	_layout_field()
	_layout_field.call_deferred()
	if _job_active():
		## Deferred so the field has its laid-out size before the path is generated.
		_field.resume.call_deferred(GameState.get_foraging_pet())


func _on_job_pet_assigned(uid: String, previous_uid: String) -> void:
	var entry := GameState.get_foraging_pet()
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
