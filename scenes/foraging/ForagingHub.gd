class_name ForagingHub
extends PetJobHubBase
## Foraging screen: a screen of the home forest as the background. Picking a
## pet sends it in at ForagingField's entrance. Tapping a pet shows the
## heart-eyes emote. The Levels
## paper button on the job row picks the level (what the pet finds). Upgrades
## buys an extra pet slot once renown opens it, and only shows while a slot
## can be bought. The Pets list sends a pet home or fills an empty slot.
## MiningHub reuses this screen with its own field,
## level list, and ground.

const BG_COLOR := Color(0.47, 0.62, 0.38, 1.0)
const FIELD_MARGIN_TOP := 120.0

var _field: ForagingField
var _level_menu: LevelSelectMenu
var _swap_uid := ""
var _edit_mode := false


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


func _make_level_menu() -> LevelSelectMenu:
	return ForageLevelMenu.new()


func _uses_extra_slots() -> bool:
	return true


func _slots_free() -> int:
	return GameState.forage_slots_free()


func _job_slots_free() -> int:
	return _slots_free()


func _job_slot_count() -> int:
	return GameState.forage_slot_limit()


func _slot_job() -> String:
	return "foraging"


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


func _job_location() -> String:
	return GameState.PET_LOCATION_FORAGING


func _pets_button_left() -> float:
	return 10.0 + 92.0 + JOB_BUTTON_GAP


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
	_field.pet_tapped.connect(on_job_pet_tapped)

	_level_menu = _make_level_menu()
	_level_menu.name = "LevelMenu"
	add_child(_level_menu)
	_level_menu.go_requested.connect(_on_level_go)
	GameState.renown_changed.connect(_on_renown_changed)
	GameState.job_slots_changed.connect(_on_slots_changed)
	if _uses_extra_slots():
		add_upgrades(_make_slot_upgrades())
		_upgrades.upgraded.connect(_on_slots_changed)
		add_edit_mode_button()
		_edit_button.pressed.connect(_on_edit_mode_pressed)
		add_job_pet_controls()
		_refresh_upgrade_button()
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
	_on_slots_changed()


func _on_slots_changed() -> void:
	_refresh_upgrade_button()
	_refresh_job_pets()
	refresh_job_pet_controls()
	_layout_field()


func _refresh_upgrade_button() -> void:
	if _upgrade_button == null:
		return
	var show := GameState.job_has_buyable_slot(_slot_job())
	_upgrade_button.visible = show
	if not show and _upgrades != null and _upgrades.is_open():
		_upgrades.close()
	place_upgrade_button()


func _on_edit_mode_pressed() -> void:
	_set_edit_mode(_edit_button.button_pressed)


func _set_edit_mode(on: bool) -> void:
	_edit_mode = on
	set_edit_mode_button(on)
	set_job_edit_mode(on)
	if _level_menu != null and _level_menu.is_open():
		_level_menu.set_open(false)


func _before_upgrades_open() -> void:
	if _level_menu != null and _level_menu.is_open():
		_level_menu.set_open(false)
	_set_edit_mode(false)


func _refresh_job_pets() -> void:
	if _field == null:
		return
	if _job_active():
		_field.sync_pets(_job_entries())
	elif _field.has_pet():
		_field.sync_pets([])


func _on_job_pet_assigned(_uid: String, _previous_uid: String) -> void:
	_swap_uid = ""
	if not _field.has_pet():
		_field.start(_job_entry(), Vector2.ZERO)
	else:
		_field.sync_pets(_job_entries())
	refresh_job_pet_controls()


func _on_picker_opened() -> void:
	_field.set_paused(true)
	refresh_job_pet_controls()


func _on_picker_closed() -> void:
	_swap_uid = ""
	_field.set_paused(false)
	refresh_job_pet_controls()


func _layout_scene() -> void:
	super._layout_scene()
	_layout_field()
	refresh_job_pet_controls()


func _layout_field() -> void:
	if _field == null:
		return
	place_upgrade_button()
	_field.play_rect = job_play_rect(PLAY_GAP_ABOVE_HOTBAR, FIELD_MARGIN_TOP)
	_place_level_menu()


## Levels sits on the same row as Edit Mode and Upgrades. The open list is a
## centered paper menu, like the workshop ingredient list.
func _place_level_menu() -> void:
	if _level_menu == null or size.x <= 0.0:
		return
	_level_menu.place_on_row(size, job_button_row_y())
	if _level_menu.is_open():
		_level_menu.refresh()


## Go leaves the current finds and walks the pets out, then the next screen
## uses the chosen level.
func _on_level_go(level_id: String) -> void:
	var before := _current_level_id()
	_apply_level(level_id)
	if _current_level_id() == before:
		return
	if _field != null:
		_field.leave_for_new_level()


func _current_level_id() -> String:
	return GameState.forage_level


func _apply_level(level_id: String) -> void:
	GameState.set_forage_level(level_id)
