class_name ForagingHub
extends PetJobHubBase
## Foraging screen: a screen of the home forest as the background. Picking a
## pet sends it along ForagingField's generated path. Tapping the pet pauses
## it and reopens the pet list to swap. The Levels drop-up, centered just
## above the hotbar, picks the level (what the pet finds). MiningHub reuses
## this screen with its own field, level list, and ground.

const BG_COLOR := Color(0.47, 0.62, 0.38, 1.0)
## The walking path has no upgrades arrow, so it starts right below the top bar.
const FIELD_MARGIN_TOP := 120.0

var _field: ForagingField
var _level_menu: SeedMenu


func _background_color() -> Color:
	return BG_COLOR


func _backdrop_focus_tile() -> Vector2:
	return Vector2(30.0, 36.0)


func _job_active() -> bool:
	return GameState.is_foraging_active()


func _job_entry() -> Dictionary:
	return GameState.get_foraging_pet()


func _assign_job_pet(uid: String) -> bool:
	return GameState.start_foraging(uid)


func _make_field() -> ForagingField:
	return ForagingField.new()


func _make_level_menu() -> SeedMenu:
	return ForageLevelMenu.new()


func _tutorial_place() -> StringName:
	return HomeButtonCatalog.FORAGING


func _configure_tutorial(guide: TutorialGuide) -> void:
	guide.field = _field


func _tutorial_targets(step: String) -> Array:
	if step == Tutorial.HOLD_PLANT:
		var hint := _field.hint_item_node()
		return [hint] if hint != null else []
	return super(step)


func _tutorial_poll(step: String) -> void:
	## The first path's popups wait for the pet to be on the field.
	if step == Tutorial.CHOOSE_PET:
		if _field.has_pet():
			Tutorial.finish(step)
		return
	super(step)


func _job_pet_uid() -> String:
	return str(_job_entry().get("uid", ""))


func _job_pet_node() -> CottagePet:
	return _field.get_pet() if _field != null else null


func _build_job_ui() -> void:
	_field = _make_field()
	_field.name = "Field"
	_field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_field)
	_field.pet_tapped.connect(show_pet_card)

	_level_menu = _make_level_menu()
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
		_field.resume.call_deferred(_job_entry())


func _on_job_pet_assigned(uid: String, previous_uid: String) -> void:
	var entry := _job_entry()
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
	_field.play_rect = job_play_rect(PLAY_GAP_ABOVE_HOTBAR, FIELD_MARGIN_TOP)
	place_drop_up(_level_menu, false)
