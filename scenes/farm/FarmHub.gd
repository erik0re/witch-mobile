class_name FarmHub
extends PetJobHubBase
## Farm screen: a screen of the home forest behind FarmField's plot grid,
## and the Seeds drop-up centered just above the hotbar. Picking a pet makes
## it the farmer (GameState.start_farming); tapping the farmer reopens the pet
## list to swap.

## Plot grid is centered between these margins.
const FIELD_MARGIN_TOP := 120.0
## Room above the hotbar for the drop-up menu.
const FIELD_GAP_ABOVE_HOTBAR := 54.0
const SEED_MENU_GAP := 0.0

var _field: FarmField
var _seed_menu: SeedMenu


func _job_active() -> bool:
	return GameState.is_farm_active()


func _job_pet_uid() -> String:
	return str(GameState.get_farm_pet().get("uid", ""))


func _job_pet_node() -> CottagePet:
	return _field.get_pet() if _field != null else null


func _assign_job_pet(uid: String) -> bool:
	return GameState.start_farming(uid)


func _backdrop_focus_tile() -> Vector2:
	return Vector2(31.0, 24.0)


func _build_job_ui() -> void:
	_field = FarmField.new()
	_field.name = "FarmField"
	_field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_field)
	_field.pet_tapped.connect(show_pet_card)

	_seed_menu = SeedMenu.new()
	_seed_menu.name = "SeedMenu"
	add_child(_seed_menu)
	_field.seed_planted.connect(func(_id: String) -> void: _refresh_seed_menu())
	_field.crop_harvested.connect(func(_id: String) -> void: _refresh_seed_menu())

	if _job_active():
		_field.set_pet(GameState.get_farm_pet())
	_layout_job_ui.call_deferred()


func _on_job_pet_assigned(_uid: String, _previous_uid: String) -> void:
	_field.set_pet(GameState.get_farm_pet())


func _refresh_seed_menu() -> void:
	if _seed_menu.is_open():
		_seed_menu.refresh()


func _layout_scene() -> void:
	super._layout_scene()
	_layout_job_ui()


func _layout_job_ui() -> void:
	if _field == null or size.x <= 0.0:
		return
	_field.play_rect = Rect2(
		0.0,
		FIELD_MARGIN_TOP,
		size.x,
		maxf(0.0, size.y - FIELD_MARGIN_TOP - MenuPanelLayout.hotbar_reserve() - FIELD_GAP_ABOVE_HOTBAR)
	)
	_field.layout_plots()
	if _hotbar != null:
		var bar := _hotbar.get_global_rect()
		_seed_menu.position = Vector2(
			bar.position.x + (bar.size.x - _seed_menu.size.x) * 0.5,
			bar.position.y - _seed_menu.size.y - SEED_MENU_GAP
		)
