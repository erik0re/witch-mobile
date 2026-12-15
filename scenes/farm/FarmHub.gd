class_name FarmHub
extends PetJobHubBase
## Farm screen: a screen of the home forest behind FarmField's plot grid.
## Tapping a plot pops a square; tapping that square opens the seed list for
## that plot. Picking a pet makes it the farmer (GameState.start_farming);
## tapping the farmer reopens the pet list to swap.

## Plot grid sits below the upgrades arrow.
const FIELD_MARGIN_TOP := 188.0
## Room above the hotbar for the drop-up menu.
const FIELD_GAP_ABOVE_HOTBAR := 54.0
const SEED_MENU_GAP := 0.0
const UPGRADE_BUTTON_SIZE := 64.0
const UPGRADE_ARROW_SIZE := 30.0

var _field: FarmField
var _seed_menu: SeedMenu
var _assign_plot := -1
var _upgrade_button: Button
var _upgrades: FarmUpgradesPanel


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
	_field.assignment_requested.connect(_open_seed_list)
	_field.focus_changed.connect(_on_plot_focus)

	_seed_menu = SeedMenu.new()
	_seed_menu.name = "SeedMenu"
	_seed_menu.set_pick_one(true)
	_seed_menu.set_allow_clear(true)
	_seed_menu.visible = false
	add_child(_seed_menu)
	_seed_menu.item_picked.connect(_on_seed_picked)
	_seed_menu.cleared.connect(_on_plot_cleared)
	_seed_menu.closed.connect(_on_seed_menu_closed)
	_field.seed_planted.connect(func(_id: String) -> void: _refresh_seed_menu())
	_field.crop_harvested.connect(func(_id: String) -> void: _refresh_seed_menu())

	_upgrade_button = Button.new()
	_upgrade_button.name = "FarmUpgradesButton"
	_upgrade_button.focus_mode = Control.FOCUS_NONE
	_upgrade_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_upgrade_button.custom_minimum_size = Vector2(UPGRADE_BUTTON_SIZE, UPGRADE_BUTTON_SIZE)
	_upgrade_button.size = _upgrade_button.custom_minimum_size
	MiniGameTheme.style_paper_button(_upgrade_button, ProfileMenuTheme.palette())
	_upgrade_button.custom_minimum_size = Vector2(UPGRADE_BUTTON_SIZE, UPGRADE_BUTTON_SIZE)
	_upgrade_button.size = _upgrade_button.custom_minimum_size
	_upgrade_button.pressed.connect(_on_upgrade_pressed)
	var arrow := TextureRect.new()
	arrow.name = "Arrow"
	arrow.texture = WoodlandUi.arrow_sign_texture()
	arrow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.size = Vector2(UPGRADE_ARROW_SIZE, UPGRADE_ARROW_SIZE)
	arrow.pivot_offset = arrow.size * 0.5
	arrow.rotation = -PI * 0.5
	arrow.position = (_upgrade_button.size - arrow.size) * 0.5
	_upgrade_button.add_child(arrow)
	add_child(_upgrade_button)

	var upgrades_layer := CanvasLayer.new()
	upgrades_layer.name = "FarmUpgradesLayer"
	upgrades_layer.layer = 36
	add_child(upgrades_layer)
	_upgrades = FarmUpgradesPanel.new()
	_upgrades.name = "FarmUpgradesPanel"
	upgrades_layer.add_child(_upgrades)

	if _job_active():
		_field.set_pet(GameState.get_farm_pet())
	_layout_job_ui.call_deferred()


func _on_job_pet_assigned(_uid: String, _previous_uid: String) -> void:
	_field.set_pet(GameState.get_farm_pet())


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


func _on_seed_menu_closed() -> void:
	_seed_menu.visible = false


func _on_upgrade_pressed() -> void:
	if _upgrades.is_open():
		_upgrades.close()
		return
	_close_seed_list()
	_field.dismiss_chip()
	_upgrades.open()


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
	_field.play_rect = Rect2(
		0.0,
		FIELD_MARGIN_TOP,
		size.x,
		maxf(0.0, size.y - FIELD_MARGIN_TOP - MenuPanelLayout.hotbar_reserve() - FIELD_GAP_ABOVE_HOTBAR)
	)
	_field.layout_plots()
	if _upgrade_button != null:
		var btn := _upgrade_button.size
		_upgrade_button.position = Vector2(
			size.x - btn.x - 10.0,
			FIELD_MARGIN_TOP - btn.y - 8.0
		)
	if _hotbar != null and _seed_menu != null and _seed_menu.visible:
		var bar := _hotbar.get_global_rect()
		_seed_menu.position = Vector2(
			bar.position.x + (bar.size.x - _seed_menu.size.x) * 0.5,
			bar.position.y - _seed_menu.size.y - SEED_MENU_GAP
		)
		if _seed_menu.is_open():
			_seed_menu.refresh()
