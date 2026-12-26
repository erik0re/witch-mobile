class_name PetJobHubBase
extends CottagePlayHubBase
## Shared screen for jobs a pet is assigned to (foraging, mining, farm, ranch,
## workshop, shop): the HUD and hotbar and, while no pet has the job, a
## centered "Choose a pet" button that opens the My Pets list. Tapping a
## working pet shows the heart-eyes emote. A Pets button lists one cell per
## unlocked job slot: Send home on a filled cell, and + on an empty cell to
## choose another pet. Edit Mode can still add a pet to a free bought slot.
## Subclasses build the play area and may add an upgrades arrow and drop-up
## lists with the helpers below.

const CHOOSE_BUTTON_SIZE := Vector2(240.0, 64.0)
## The play area (plots, hives, tables) starts below the top bar and stops
## this far above the hotbar, plus the job button row, to leave room for the
## drop-up menus.
const PLAY_MARGIN_TOP := 120.0
const PLAY_GAP_ABOVE_HOTBAR := 54.0
const JOB_BUTTON_H := 32.0
const JOB_BUTTON_GAP := 8.0
const UPGRADE_BUTTON_SIZE := Vector2(96.0, JOB_BUTTON_H)
const EDIT_BUTTON_SIZE := Vector2(92.0, JOB_BUTTON_H)
const EDIT_SELL_BUTTON_SIZE := Vector2(64.0, JOB_BUTTON_H)
const EDIT_REMOVE_BUTTON_SIZE := Vector2(76.0, JOB_BUTTON_H)
const EDIT_SELL_RED := Color(0.78, 0.16, 0.14)
const EDIT_SELL_ORANGE := Color(0.95, 0.52, 0.12)
const UPGRADES_LAYER := 36
## Drop-up menus sit above the play area's chips and squares.
const DROP_UP_Z := 20

var _choose_button: Button
var _picking := false
var _backdrop: ForestBackdrop
var _upgrade_button: Button
var _edit_button: Button
var _edit_sell_button: Button
var _edit_sell_armed := false
var _edit_remove_button: Button
var _add_pet_button: Button
var _job_edit_mode := false
var _edit_pet_uid := ""
var _upgrades: UpgradesPanel
var _pets_button: Button
## True while the pet picker was opened from an empty job slot's +.
var _filling_slot := false
const PETS_BUTTON_SIZE := Vector2(72.0, JOB_BUTTON_H)


## Edit-mode Sell was pressed twice. The hub sells the shaking table or animal.
signal edit_sell_confirmed


## --- Virtual hooks ------------------------------------------------------------


## True when a pet already has this job (the choose button stays hidden).
func _job_active() -> bool:
	return false


## Assign `uid` to the job in GameState. Returns false if it couldn't.
func _assign_job_pet(_uid: String) -> bool:
	return false


## Called after a pet is assigned. `previous_uid` is "" if none had the job.
func _on_job_pet_assigned(_uid: String, _previous_uid: String) -> void:
	pass


func _job_pet_uid() -> String:
	return ""


## The pet node doing the job, or null.
func _job_pet_node() -> CottagePet:
	return null


## Location string for pets working this scene. Empty hides the Pets filter.
func _job_location() -> String:
	return ""


## Unlocked pet positions this scene's Pets list shows. Shop and ranch have one.
func _job_slot_count() -> int:
	return 1


## Build the play area (before the buttons, so they draw on top).
func _build_job_ui() -> void:
	pass


## Home forest tile to show behind the play area, or (-1, -1) for none.
func _backdrop_focus_tile() -> Vector2:
	return Vector2(-1.0, -1.0)


func _on_picker_opened() -> void:
	pass


func _on_picker_closed() -> void:
	pass


## Close drop-ups and chips before the upgrades panel opens.
func _before_upgrades_open() -> void:
	pass


## --- Shared ---------------------------------------------------------------------


func await_initial_load() -> void:
	if _backdrop != null:
		await _backdrop.await_initial_load()


## No walkable map here; also keeps the joystick pad from eating taps.
func _is_input_blocked() -> bool:
	return true


func _owned_pet_nodes() -> Array[CottagePet]:
	var out: Array[CottagePet] = []
	var pet := _job_pet_node()
	if _is_owned_pet(pet):
		out.append(pet)
	return out


func _pet_card_allows_swap() -> bool:
	return true


func _on_pet_swap_requested(_pet: CottagePet) -> void:
	_pet_card.close()
	open_pet_picker()


func _hub_ready() -> void:
	var focus := _backdrop_focus_tile()
	if focus.x >= 0.0:
		_backdrop = ForestBackdrop.new()
		_backdrop.name = "ForestBackdrop"
		_backdrop.focus_tile = focus
		add_child(_backdrop)
		move_child(_backdrop, 0)
	_build_job_ui()

	_choose_button = make_wood_button("Choose a pet", 22)
	_choose_button.name = "ChooseButton"
	_choose_button.set_anchors_preset(Control.PRESET_CENTER)
	_choose_button.offset_left = -CHOOSE_BUTTON_SIZE.x * 0.5
	_choose_button.offset_right = CHOOSE_BUTTON_SIZE.x * 0.5
	_choose_button.offset_top = -CHOOSE_BUTTON_SIZE.y * 0.5
	_choose_button.offset_bottom = CHOOSE_BUTTON_SIZE.y * 0.5
	_choose_button.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_choose_button.grow_vertical = Control.GROW_DIRECTION_BOTH
	_choose_button.pressed.connect(open_pet_picker)
	_choose_button.visible = not _job_active()
	add_child(_choose_button)
	_add_pets_button()

	if _home_menu != null:
		_home_menu.list_cell_tapped.connect(_on_list_cell_tapped)
		_home_menu.closed.connect(_on_home_menu_closed)
		_home_menu.returned_to_menu.connect(_on_home_menu_closed)
		var pets := _home_menu.get_list(HomeButtonCatalog.MY_PETS) as PetList
		if pets != null:
			pets.send_home_requested.connect(_on_send_home_pressed)
			pets.empty_slot_requested.connect(_on_empty_slot_pressed)


## Adds the Upgrades button and `panel` on its own layer.
func add_upgrades(panel: UpgradesPanel) -> void:
	_upgrade_button = Button.new()
	_upgrade_button.name = "UpgradesButton"
	_upgrade_button.text = "Upgrades"
	_upgrade_button.focus_mode = Control.FOCUS_NONE
	_upgrade_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MiniGameTheme.style_paper_button(_upgrade_button, ProfileMenuTheme.palette())
	_upgrade_button.custom_minimum_size = UPGRADE_BUTTON_SIZE
	_upgrade_button.size = UPGRADE_BUTTON_SIZE
	_upgrade_button.add_theme_font_size_override("font_size", 14)
	_upgrade_button.pressed.connect(_on_upgrade_pressed)
	add_child(_upgrade_button)

	var layer := CanvasLayer.new()
	layer.name = "UpgradesLayer"
	layer.layer = UPGRADES_LAYER
	add_child(layer)
	_upgrades = panel
	_upgrades.name = "UpgradesPanel"
	layer.add_child(_upgrades)


func _on_upgrade_pressed() -> void:
	if _upgrades.is_open():
		_upgrades.close()
		return
	_before_upgrades_open()
	_upgrades.open()


## Extra space above the hotbar for the Edit Mode and Upgrades rectangles.
func job_button_reserve() -> float:
	var upgrade_on := _upgrade_button != null and _upgrade_button.visible
	if not upgrade_on and _edit_button == null and _pets_button == null:
		return 0.0
	return JOB_BUTTON_H + JOB_BUTTON_GAP


## Top of the small button row that sits just above the hotbar.
func job_button_row_y() -> float:
	return size.y - MenuPanelLayout.hotbar_reserve() - JOB_BUTTON_H - JOB_BUTTON_GAP


## Screen area for the job's field, between the top bar and the job buttons.
func job_play_rect(gap_above_hotbar: float = PLAY_GAP_ABOVE_HOTBAR, top: float = PLAY_MARGIN_TOP) -> Rect2:
	var height := size.y - top - MenuPanelLayout.hotbar_reserve() - gap_above_hotbar - job_button_reserve()
	return Rect2(0.0, top, size.x, maxf(0.0, height))


func place_upgrade_button() -> void:
	if _upgrade_button != null:
		_upgrade_button.size = UPGRADE_BUTTON_SIZE
		_upgrade_button.position = Vector2(size.x - _upgrade_button.size.x - 10.0, job_button_row_y())
	place_edit_mode_button()
	place_pets_button()


## Shop, workshop, farm, and ranch put moving behind this button.
func add_edit_mode_button() -> void:
	_edit_button = Button.new()
	_edit_button.name = "EditModeButton"
	_edit_button.text = "Edit Mode"
	_edit_button.focus_mode = Control.FOCUS_NONE
	_edit_button.toggle_mode = true
	_edit_button.custom_minimum_size = EDIT_BUTTON_SIZE
	_edit_button.size = EDIT_BUTTON_SIZE
	_edit_button.add_theme_font_size_override("font_size", 14)
	MiniGameTheme.style_paper_button(_edit_button, ProfileMenuTheme.palette())
	add_child(_edit_button)
	place_edit_mode_button()


func place_edit_mode_button() -> void:
	if _edit_button == null:
		return
	_edit_button.size = EDIT_BUTTON_SIZE
	var row_y := job_button_row_y()
	if _upgrade_button != null and _upgrade_button.visible:
		var up := _upgrade_button.position
		_edit_button.position = Vector2(
			up.x - _edit_button.size.x - JOB_BUTTON_GAP,
			up.y
		)
	else:
		_edit_button.position = Vector2(size.x - _edit_button.size.x - 10.0, row_y)
	_place_add_pet_button()
	place_edit_sell_button()
	place_edit_remove_button()


## Red Sell button that sits beside Edit Mode while a table or animal is shaking.
func add_edit_sell_button() -> void:
	_edit_sell_button = Button.new()
	_edit_sell_button.name = "EditSellButton"
	_edit_sell_button.text = "Sell"
	_edit_sell_button.focus_mode = Control.FOCUS_NONE
	_edit_sell_button.visible = false
	_edit_sell_button.custom_minimum_size = EDIT_SELL_BUTTON_SIZE
	_edit_sell_button.size = EDIT_SELL_BUTTON_SIZE
	_edit_sell_button.add_theme_font_size_override("font_size", 14)
	_edit_sell_button.pressed.connect(_on_edit_sell_pressed)
	add_child(_edit_sell_button)
	_style_edit_sell()
	place_edit_sell_button()


func place_edit_sell_button() -> void:
	if _edit_sell_button == null or _edit_button == null:
		return
	_edit_sell_button.size = EDIT_SELL_BUTTON_SIZE
	_edit_sell_button.position = Vector2(
		_job_button_left_of_edit() - _edit_sell_button.size.x - JOB_BUTTON_GAP,
		_edit_button.position.y
	)


func set_edit_sell_visible(on: bool) -> void:
	if _edit_sell_button == null:
		return
	if not on:
		_edit_sell_armed = false
		_style_edit_sell()
	_edit_sell_button.visible = on
	if on:
		place_edit_sell_button()
	place_edit_remove_button()


func _on_edit_sell_pressed() -> void:
	if _edit_sell_button == null or not _edit_sell_button.visible:
		return
	if not _edit_sell_armed:
		_edit_sell_armed = true
		_style_edit_sell()
		return
	_edit_sell_armed = false
	_style_edit_sell()
	edit_sell_confirmed.emit()


func _style_edit_sell() -> void:
	if _edit_sell_button == null:
		return
	var box := StyleBoxFlat.new()
	box.bg_color = EDIT_SELL_ORANGE if _edit_sell_armed else EDIT_SELL_RED
	box.set_corner_radius_all(8)
	box.content_margin_left = 8
	box.content_margin_right = 8
	_edit_sell_button.add_theme_stylebox_override("normal", box)
	_edit_sell_button.add_theme_stylebox_override("hover", box)
	_edit_sell_button.add_theme_stylebox_override("pressed", box)
	_edit_sell_button.add_theme_stylebox_override("focus", box)
	_edit_sell_button.add_theme_color_override("font_color", Color(1, 0.97, 0.92))
	_edit_sell_button.add_theme_color_override("font_hover_color", Color(1, 0.97, 0.92))
	_edit_sell_button.add_theme_color_override("font_pressed_color", Color(1, 0.97, 0.92))


func set_edit_mode_button(active: bool) -> void:
	if _edit_button != null:
		_edit_button.set_pressed_no_signal(active)


## Add a pet and Remove, used while Edit Mode is on.
func add_job_pet_controls() -> void:
	_add_pet_button = Button.new()
	_add_pet_button.name = "AddPetButton"
	_add_pet_button.text = "Add a pet"
	_add_pet_button.focus_mode = Control.FOCUS_NONE
	_add_pet_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_add_pet_button.custom_minimum_size = EDIT_BUTTON_SIZE
	_add_pet_button.size = EDIT_BUTTON_SIZE
	_add_pet_button.clip_text = true
	_add_pet_button.add_theme_font_size_override("font_size", 14)
	MiniGameTheme.style_paper_button(_add_pet_button, ProfileMenuTheme.palette())
	_add_pet_button.pressed.connect(_on_add_pet_pressed)
	_add_pet_button.visible = false
	add_child(_add_pet_button)

	_edit_remove_button = Button.new()
	_edit_remove_button.name = "EditRemoveButton"
	_edit_remove_button.text = "Remove"
	_edit_remove_button.focus_mode = Control.FOCUS_NONE
	_edit_remove_button.visible = false
	_edit_remove_button.custom_minimum_size = EDIT_REMOVE_BUTTON_SIZE
	_edit_remove_button.size = EDIT_REMOVE_BUTTON_SIZE
	_edit_remove_button.add_theme_font_size_override("font_size", 14)
	_edit_remove_button.pressed.connect(_on_edit_remove_pressed)
	add_child(_edit_remove_button)
	_style_edit_remove()


func set_job_edit_mode(on: bool) -> void:
	_job_edit_mode = on
	if not on:
		_edit_pet_uid = ""
	refresh_job_pet_controls()


## Tapping a pet shows the heart-eyes emote. Edit Mode does not select a pet to remove.
func on_job_pet_tapped(pet: CottagePet) -> void:
	if pet == null:
		return
	pet.show_emote(EmoteCatalog.EMOTE_HEART)


func clear_edit_pet() -> void:
	if _edit_pet_uid.is_empty():
		return
	_edit_pet_uid = ""
	refresh_job_pet_controls()


func refresh_job_pet_controls() -> void:
	if _choose_button != null:
		_choose_button.visible = not _job_active() and not _picking
	if _add_pet_button != null:
		_add_pet_button.visible = (
			_job_edit_mode
			and _job_active()
			and _job_slots_free() > 0
			and not _picking
		)
		_place_add_pet_button()
		place_edit_sell_button()
	if _edit_remove_button != null:
		_edit_remove_button.visible = _job_edit_mode and not _edit_pet_uid.is_empty()
		if _edit_remove_button.visible:
			place_edit_remove_button()


## Free bought slots on this job. Jobs with one pet return 0.
func _job_slots_free() -> int:
	return 0


## Pets currently working this job, so the play area can drop one sent home.
func _refresh_job_pets() -> void:
	pass


## Stop a shaking table, plot, or animal when a pet is selected instead.
func _cancel_edit_move() -> void:
	pass


func _on_add_pet_pressed() -> void:
	open_pet_picker()


func _add_pets_button() -> void:
	_pets_button = Button.new()
	_pets_button.name = "PetsButton"
	_pets_button.text = "Pets"
	_pets_button.focus_mode = Control.FOCUS_NONE
	_pets_button.custom_minimum_size = PETS_BUTTON_SIZE
	_pets_button.size = PETS_BUTTON_SIZE
	_pets_button.add_theme_font_size_override("font_size", 14)
	MiniGameTheme.style_paper_button(_pets_button, ProfileMenuTheme.palette())
	_pets_button.pressed.connect(_on_pets_pressed)
	add_child(_pets_button)
	place_pets_button()


## Left edge of the Pets button. Foraging and mining leave room for Levels.
func _pets_button_left() -> float:
	return 10.0


func place_pets_button() -> void:
	if _pets_button == null:
		return
	_pets_button.size = PETS_BUTTON_SIZE
	_pets_button.position = Vector2(_pets_button_left(), job_button_row_y())


func _on_pets_pressed() -> void:
	if _home_menu == null:
		return
	if _home_menu.is_showing_list(HomeButtonCatalog.MY_PETS) and not _picking:
		_home_menu.close()
		return
	_picking = false
	_filling_slot = false
	_open_scene_pets()


func _open_scene_pets() -> void:
	if _home_menu == null:
		return
	_home_menu.set_pet_location_filter(_job_location())
	_home_menu.set_pet_job_slots(_job_slot_count())
	_home_menu.open_list(HomeButtonCatalog.MY_PETS, true)


func _on_send_home_pressed(uid: String) -> void:
	if uid.is_empty():
		return
	if GameState.send_job_pet_home(uid):
		_refresh_job_pets()
	if _home_menu != null:
		var pets := _home_menu.get_list(HomeButtonCatalog.MY_PETS) as PetList
		if pets != null and pets.is_visible_in_tree():
			pets.refresh()
	refresh_job_pet_controls()


func _on_empty_slot_pressed() -> void:
	_filling_slot = true
	open_pet_picker()


func _on_edit_remove_pressed() -> void:
	if _edit_pet_uid.is_empty():
		return
	var uid := _edit_pet_uid
	_edit_pet_uid = ""
	if GameState.send_job_pet_home(uid):
		_refresh_job_pets()
	refresh_job_pet_controls()


func place_edit_remove_button() -> void:
	if _edit_remove_button == null or _edit_button == null:
		return
	_edit_remove_button.size = EDIT_REMOVE_BUTTON_SIZE
	var anchor := _job_button_left_of_edit()
	if _edit_sell_button != null and _edit_sell_button.visible:
		anchor = _edit_sell_button.position.x
	_edit_remove_button.position = Vector2(
		anchor - _edit_remove_button.size.x - JOB_BUTTON_GAP,
		_edit_button.position.y
	)


## Left edge of the control immediately left of Edit Mode: Add a pet, when shown.
func _job_button_left_of_edit() -> float:
	if _add_pet_button != null and _add_pet_button.visible:
		return _add_pet_button.position.x
	return _edit_button.position.x


## Same paper rectangle as Edit Mode, sitting just left of it.
func _place_add_pet_button() -> void:
	if _add_pet_button == null or _edit_button == null or not _add_pet_button.visible:
		return
	_add_pet_button.size = EDIT_BUTTON_SIZE
	_add_pet_button.position = Vector2(
		_edit_button.position.x - _add_pet_button.size.x - JOB_BUTTON_GAP,
		_edit_button.position.y
	)


func _style_edit_remove() -> void:
	if _edit_remove_button == null:
		return
	var box := StyleBoxFlat.new()
	box.bg_color = EDIT_SELL_RED
	box.set_corner_radius_all(8)
	box.content_margin_left = 8
	box.content_margin_right = 8
	_edit_remove_button.add_theme_stylebox_override("normal", box)
	_edit_remove_button.add_theme_stylebox_override("hover", box)
	_edit_remove_button.add_theme_stylebox_override("pressed", box)
	_edit_remove_button.add_theme_stylebox_override("focus", box)
	_edit_remove_button.add_theme_color_override("font_color", Color(1, 0.97, 0.92))
	_edit_remove_button.add_theme_color_override("font_hover_color", Color(1, 0.97, 0.92))
	_edit_remove_button.add_theme_color_override("font_pressed_color", Color(1, 0.97, 0.92))


## Sets up a pick-one drop-up list (seeds, shop items, recipes) that hides
## itself when it closes.
func add_drop_up(menu: SeedMenu, picked: Callable, cleared: Callable) -> void:
	menu.set_pick_one(true)
	menu.set_allow_clear(true)
	menu.visible = false
	menu.z_index = DROP_UP_Z
	add_child(menu)
	menu.item_picked.connect(picked)
	menu.cleared.connect(cleared)
	menu.closed.connect(func() -> void: menu.visible = false)


## Centers a visible drop-up over the hotbar. An open list is refreshed, since
## its height depends on where it sits.
func place_drop_up(menu: SeedMenu, refresh_open: bool = true) -> void:
	if _hotbar == null or menu == null or not menu.visible:
		return
	var bar := _hotbar.get_global_rect()
	var lift := job_button_reserve()
	menu.position = Vector2(
		bar.position.x + (bar.size.x - menu.size.x) * 0.5,
		bar.position.y - menu.size.y - lift
	)
	if refresh_open and menu.is_open():
		menu.refresh()


## Full-screen tiled floor art for the indoor jobs (shop, workshop).
static func make_floor_art(tex: Texture2D) -> TextureRect:
	var art := TextureRect.new()
	art.name = "FloorArt"
	art.texture = tex
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return art


static func make_wood_button(text: String, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	MiniGameTheme.style_wood_button(button, ProfileMenuTheme.palette())
	button.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
	button.add_theme_font_size_override("font_size", font_size)
	return button


func _tutorial_targets(step: String) -> Array:
	if Tutorial.PET_STEPS.has(step):
		return _choose_pet_targets()
	return []


func _tutorial_poll(step: String) -> void:
	if Tutorial.PET_STEPS.has(step) and _job_active():
		Tutorial.finish(step)


## Tutorial: "Choose a pet", then the first pet in the list it opens.
func _choose_pet_targets() -> Array:
	if _picking and _home_menu.is_showing_list(HomeButtonCatalog.MY_PETS):
		var cell := (_home_menu.get_list(HomeButtonCatalog.MY_PETS) as CellList).first_cell()
		return [cell] if cell != null else []
	if _choose_button.is_visible_in_tree() and not _home_menu.is_open():
		return [_choose_button]
	return []


func open_pet_picker() -> void:
	if _home_menu == null:
		return
	_picking = true
	_home_menu.set_pet_location_filter("")
	_on_picker_opened()
	_home_menu.open_list(HomeButtonCatalog.MY_PETS, _filling_slot)


func _on_list_cell_tapped(list_id: StringName, uid: String) -> void:
	if not _picking or list_id != HomeButtonCatalog.MY_PETS:
		return
	var previous := _job_pet_uid()
	if not _assign_job_pet(uid):
		return
	_choose_button.visible = false
	_on_job_pet_assigned(uid, previous)
	refresh_job_pet_controls()
	if _filling_slot:
		_filling_slot = false
		_picking = false
		_on_picker_closed()
		_open_scene_pets()
		return
	_home_menu.close()


func _on_home_menu_closed() -> void:
	var refill := _filling_slot
	_filling_slot = false
	if _home_menu != null:
		_home_menu.set_pet_location_filter("")
	if _picking:
		_picking = false
		_on_picker_closed()
		refresh_job_pet_controls()
	if refill:
		_open_scene_pets()
