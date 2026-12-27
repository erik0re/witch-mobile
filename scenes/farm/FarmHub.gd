class_name FarmHub
extends PetJobHubBase
## Farm screen: a screen of the home forest behind FarmField's plot grid.
## Tapping a plot pops a square; tapping that square opens the seed list for
## that plot. Edit Mode, above the hotbar, is where plots trade places.
## Picking a pet makes it a farmer (GameState.start_farming).
## Tapping a farmer shows the heart-eyes emote.
## Upgrades buys extra pet slots after renown 10 and 20 open them.
## The Pets list sends a pet home or fills an empty slot.

var _field: FarmField
var _seed_menu: SeedMenu
var _assign_plot := -1
var _edit_mode := false
var _swap_uid := ""


func _tutorial_place() -> StringName:
	return HomeButtonCatalog.FARM


## Choosing a seed: the first plot, its "+" square, then the seed list's top row.
func _tutorial_targets(step: String) -> Array:
	if step != Tutorial.FARM_PLANT:
		return super(step)
	if _home_menu.is_open():
		return []
	if _seed_menu.is_open():
		var row := _seed_menu.first_item_row()
		return [row] if row != null else []
	var chip := _field.shown_chip()
	return [chip if chip != null else _field.plot_node(0)]


func _tutorial_poll(step: String) -> void:
	if step != Tutorial.FARM_PLANT:
		super(step)
		return
	for i in GameState.get_farm_plot_count():
		if not GameState.get_farm_assignment(i).is_empty():
			Tutorial.finish(step)
			return


func _job_active() -> bool:
	return GameState.is_farm_active()


func _job_slots_free() -> int:
	return GameState.farm_slots_free()


func _job_slot_count() -> int:
	return GameState.farm_slot_limit()


func _job_location() -> String:
	return GameState.PET_LOCATION_FARMING


func _job_pet_uid() -> String:
	return str(GameState.get_farm_pet().get("uid", ""))


func _job_pet_node() -> CottagePet:
	return _field.get_pet() if _field != null else null


func _assign_job_pet(uid: String) -> bool:
	if not _swap_uid.is_empty():
		return GameState.replace_farm_pet(_swap_uid, uid)
	return GameState.start_farming(uid)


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


func _backdrop_focus_tile() -> Vector2:
	return Vector2(31.0, 24.0)


func _build_job_ui() -> void:
	_field = FarmField.new()
	_field.name = "FarmField"
	_field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_field)
	_field.pet_tapped.connect(on_job_pet_tapped)
	_field.move_changed.connect(_on_move_changed)
	_field.assignment_requested.connect(_open_seed_list)
	_field.focus_changed.connect(_on_plot_focus)

	_seed_menu = SeedMenu.new()
	_seed_menu.name = "SeedMenu"
	add_drop_up(_seed_menu, _on_seed_picked, _on_plot_cleared)
	_field.seed_planted.connect(func(_id: String) -> void: _refresh_seed_menu())
	_field.crop_harvested.connect(func(_id: String) -> void: _refresh_seed_menu())

	add_upgrades(FarmUpgradesPanel.new())
	add_edit_mode_button()
	_edit_button.pressed.connect(_on_edit_mode_pressed)
	add_job_pet_controls()
	GameState.renown_changed.connect(_on_renown_changed)
	GameState.job_slots_changed.connect(_on_renown_changed)

	if _job_active():
		_field.sync_pets(GameState.get_farm_pets())
	_layout_job_ui.call_deferred()


func _on_renown_changed() -> void:
	_refresh_job_pets()
	refresh_job_pet_controls()


func _refresh_job_pets() -> void:
	if _field == null:
		return
	_field.sync_pets(GameState.get_farm_pets() if _job_active() else [])


func _cancel_edit_move() -> void:
	if _field != null and _field.is_moving():
		_field.cancel_move()


func _on_move_changed(active: bool) -> void:
	if active:
		clear_edit_pet()


func _on_job_pet_assigned(_uid: String, _previous_uid: String) -> void:
	_swap_uid = ""
	_field.sync_pets(GameState.get_farm_pets())
	refresh_job_pet_controls()


func _on_picker_opened() -> void:
	refresh_job_pet_controls()


func _on_picker_closed() -> void:
	_swap_uid = ""
	refresh_job_pet_controls()


func _on_plot_focus(index: int) -> void:
	if index == _assign_plot:
		return
	_assign_plot = index
	_close_seed_list()


func _open_seed_list(index: int) -> void:
	_assign_plot = index
	_seed_menu.visible = true
	## The list's height comes from where the menu sits. Place it before opening
	## so the first tap isn't clipped to the Clear row.
	_layout_job_ui()
	_seed_menu.set_open(true)


func _on_seed_picked(seed_id: String) -> void:
	if _assign_plot >= 0:
		GameState.set_farm_assignment(_assign_plot, seed_id)
		_field.refresh_assignment_chip()
	_close_seed_list()


func _on_plot_cleared() -> void:
	if _assign_plot >= 0:
		_field.clear_plot(_assign_plot)
	_close_seed_list()


func _before_upgrades_open() -> void:
	_close_scene_overlays()
	_set_edit_mode(false)


func _close_scene_overlays() -> void:
	_close_seed_list()
	if _field != null:
		_field.dismiss_chip()


func _on_edit_mode_pressed() -> void:
	_set_edit_mode(_edit_button.button_pressed)


func _set_edit_mode(on: bool) -> void:
	_edit_mode = on
	set_edit_mode_button(on)
	set_job_edit_mode(on)
	_close_seed_list()
	if _field != null:
		_field.set_edit_mode(on)


func _close_seed_list() -> void:
	if _seed_menu != null and _seed_menu.is_open():
		_seed_menu.set_open(false)


func _refresh_seed_menu() -> void:
	if _seed_menu.is_open():
		_seed_menu.refresh()


func _layout_scene() -> void:
	super._layout_scene()
	_layout_job_ui()


func _layout_job_ui() -> void:
	if _field == null or size.x <= 0.0:
		return
	_field.play_rect = job_play_rect()
	_field.layout_plots()
	place_upgrade_button()
	place_drop_up(_seed_menu)
	refresh_job_pet_controls()
