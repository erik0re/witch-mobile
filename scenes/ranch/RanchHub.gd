class_name RanchHub
extends PetJobHubBase
## Ranch: home-forest grass with the ranch animals on a 5×9 grid.
## Upgrades buys more beehives, chickens, and cows. Edit Mode, above the
## hotbar, is where animals move or sell. Picking a pet makes it the rancher.
## The Pets list sends that pet home or fills the empty slot.

const BG_COLOR := Color(0.47, 0.62, 0.38, 1.0)

var _field: RanchField
var _edit_mode := false


func _background_color() -> Color:
	return BG_COLOR


func _backdrop_focus_tile() -> Vector2:
	return Vector2(44.0, 30.0)


func _tutorial_place() -> StringName:
	return HomeButtonCatalog.APIARY


func _tutorial_targets(step: String) -> Array:
	if step == Tutorial.RANCH_UPGRADES:
		return [_upgrade_button] if not _home_menu.is_open() else []
	return super(step)


func _tutorial_poll(step: String) -> void:
	if step == Tutorial.RANCH_UPGRADES:
		if _upgrades.is_open():
			Tutorial.finish(step)
		return
	super(step)


func _job_active() -> bool:
	return GameState.is_apiary_active()


func _job_location() -> String:
	return GameState.PET_LOCATION_APIARY


func _job_pet_uid() -> String:
	return str(GameState.get_apiary_pet().get("uid", ""))


func _job_pet_node() -> CottagePet:
	return _field.get_pet() if _field != null else null


func _assign_job_pet(uid: String) -> bool:
	return GameState.start_apiary(uid)


func _build_job_ui() -> void:
	_field = RanchField.new()
	_field.name = "RanchField"
	_field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_field)
	_field.pet_tapped.connect(on_job_pet_tapped)
	_field.move_changed.connect(_on_move_changed)

	add_upgrades(RanchUpgradesPanel.new())
	_upgrades.upgraded.connect(_field.layout_pens)
	add_edit_mode_button()
	_edit_button.pressed.connect(_on_edit_mode_pressed)
	add_edit_sell_button()
	edit_sell_confirmed.connect(_on_edit_sell_confirmed)
	add_job_pet_controls()

	if _job_active():
		_field.set_pet(GameState.get_apiary_pet())
	_layout_job_ui.call_deferred()


func _on_job_pet_assigned(_uid: String, _previous_uid: String) -> void:
	_refresh_job_pets()


func _refresh_job_pets() -> void:
	if _field == null:
		return
	_field.set_pet(GameState.get_apiary_pet() if _job_active() else {})


func _cancel_edit_move() -> void:
	if _field != null and _field.is_moving():
		_field.cancel_move()


func _before_upgrades_open() -> void:
	_set_edit_mode(false)


func _on_move_changed(active: bool) -> void:
	if active:
		clear_edit_pet()
	_refresh_actions()


func _refresh_actions() -> void:
	set_edit_sell_visible(_edit_mode and _field != null and _field.is_moving() and _edit_pet_uid.is_empty())


func _on_edit_mode_pressed() -> void:
	_set_edit_mode(_edit_button.button_pressed)


func _set_edit_mode(on: bool) -> void:
	_edit_mode = on
	set_edit_mode_button(on)
	set_job_edit_mode(on)
	if _field != null:
		_field.set_edit_mode(on)
	_refresh_actions()


func _on_edit_sell_confirmed() -> void:
	if _field == null or not _field.is_moving():
		return
	var index := _field.moving_index()
	if GameState.try_sell_ranch_animal(index):
		_field.cancel_move()
		_field.layout_pens()
		_refresh_actions()


func _layout_scene() -> void:
	super._layout_scene()
	_layout_job_ui()


func _layout_job_ui() -> void:
	if _field == null or size.x <= 0.0:
		return
	var rect := job_play_rect()
	## Nine rows are taller than the usual job play area. Use the space down to
	## the edit and upgrade buttons so the last row stays above them.
	var bottom := job_button_row_y() - 4.0
	rect.size.y = maxf(rect.size.y, bottom - rect.position.y)
	_field.play_rect = rect
	_field.layout_pens()
	place_upgrade_button()
