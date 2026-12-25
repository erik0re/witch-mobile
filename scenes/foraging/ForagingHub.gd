class_name ForagingHub
extends PetJobHubBase
## Foraging screen: a screen of the home forest as the background. Picking a
## pet sends it in at ForagingField's entrance. Tapping a pet pauses the field
## and opens its card; Swap reopens the pet list for that pet. The Levels
## drop-up, centered just above the hotbar, picks the level (what the pet
## finds). Upgrades opens the extra pet slots. MiningHub reuses this screen
## with its own field, level list, and ground.

const BG_COLOR := Color(0.47, 0.62, 0.38, 1.0)
const FIELD_MARGIN_TOP := 120.0

var _field: ForagingField
var _level_menu: SeedMenu
var _add_button: Button
var _swap_uid := ""


func _background_color() -> Color:
	return BG_COLOR


func _backdrop_focus_tile() -> Vector2:
	return Vector2(30.0, 36.0)


func _job_active() -> bool:
	return GameState.is_foraging_active()


func _job_entry() -> Dictionary:
	return GameState.get_foraging_pet()


func _job_entries() -> Array[Dictionary]:
	return GameState.get_foraging_pets()


func _assign_job_pet(uid: String) -> bool:
	if not _swap_uid.is_empty():
		return _replace_job_pet(_swap_uid, uid)
	return GameState.start_foraging(uid)


func _make_field() -> ForagingField:
	return ForagingField.new()


func _make_level_menu() -> SeedMenu:
	return ForageLevelMenu.new()


func _uses_extra_slots() -> bool:
	return true


func _slots_free() -> int:
	return GameState.forage_slots_free()


func _make_slot_upgrades() -> UpgradesPanel:
	return ForagingUpgradesPanel.new()


func _replace_job_pet(old_uid: String, uid: String) -> bool:
	return GameState.replace_foraging_pet(old_uid, uid)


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


func _owned_pet_nodes() -> Array[CottagePet]:
	var out: Array[CottagePet] = []
	if _field == null:
		return out
	for pet in _field.get_pets():
		if _is_owned_pet(pet):
			out.append(pet)
	return out


func _on_pet_swap_requested(pet: CottagePet) -> void:
	_swap_uid = pet.pet_uid if pet != null else ""
	_pet_card.close()
	open_pet_picker()


func _build_job_ui() -> void:
	_field = _make_field()
	_field.name = "Field"
	_field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_field)
	_field.pet_tapped.connect(show_pet_card)

	_level_menu = _make_level_menu()
	_level_menu.name = "LevelMenu"
	add_child(_level_menu)
	GameState.renown_changed.connect(_on_renown_changed)
	if _uses_extra_slots():
		add_upgrades(_make_slot_upgrades())
		_add_button = make_wood_button("Add a pet", 18)
		_add_button.name = "AddPetButton"
		_add_button.custom_minimum_size = Vector2(140.0, 40.0)
		_add_button.pressed.connect(_on_add_pet_pressed)
		_add_button.visible = false
		add_child(_add_button)
	_layout_field()
	_layout_field.call_deferred()
	if _job_active():
		## Deferred so the field has its laid-out size before items are scattered.
		_field.resume_pets.call_deferred(_job_entries())


func _on_renown_changed() -> void:
	if _level_menu != null and _level_menu.is_open():
		_level_menu.refresh()
	if _field != null and _job_active():
		_field.sync_pets(_job_entries())
	_refresh_add_button()


func _on_add_pet_pressed() -> void:
	_swap_uid = ""
	open_pet_picker()


func _refresh_add_button() -> void:
	if _add_button == null:
		return
	_add_button.visible = _job_active() and _slots_free() > 0 and not _picking
	if _add_button.visible:
		_add_button.position = Vector2(
			(size.x - _add_button.size.x) * 0.5,
			job_button_row_y() - _add_button.size.y - 8.0
		)


func _on_job_pet_assigned(_uid: String, _previous_uid: String) -> void:
	_swap_uid = ""
	if not _field.has_pet():
		_field.start(_job_entry(), Vector2.ZERO)
	else:
		_field.sync_pets(_job_entries())
	_refresh_add_button()


func _on_picker_opened() -> void:
	_field.set_paused(true)
	_refresh_add_button()


func _on_picker_closed() -> void:
	_swap_uid = ""
	_field.set_paused(false)
	_refresh_add_button()


func _layout_scene() -> void:
	super._layout_scene()
	_layout_field()
	_refresh_add_button()


func _layout_field() -> void:
	if _field == null:
		return
	_field.play_rect = job_play_rect(PLAY_GAP_ABOVE_HOTBAR, FIELD_MARGIN_TOP)
	place_drop_up(_level_menu, false)
