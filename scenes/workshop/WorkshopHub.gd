class_name WorkshopHub
extends PetJobHubBase
## Workshop screen. Stations share one grid. Each station starts with one table
## when it unlocks; the up arrow buys more. Tapping a table shows its recipe
## squares and Sell. Edit Mode, beside the up arrow, is where tables are moved.
## Picking a pet makes it the crafter (GameState.start_workshop).

const FLOOR_TEX := preload("res://assets/cottage/pet_shop/floor.png")
const ACTION_BUTTON_H := 52.0
## Taller than the other jobs' gap: Sell sits above the hotbar.
const FLOOR_GAP_ABOVE_HOTBAR := 70.0
const SELL_RED := Color(0.78, 0.16, 0.14)
const SELL_ORANGE := Color(0.95, 0.52, 0.12)

var _floor_art: TextureRect
var _floor: WorkshopFloor
## One recipe list per station kind (WorkshopStations.all_kinds()).
var _menus: Dictionary = {}
var _assign_kind := ""
var _assign_slot := -1
var _sell_button: Button
var _edit_mode := false
var _focus_kind := ""
var _focus_index := -1
var _sell_armed := false


func _background_color() -> Color:
	return ForestTopHud.INTERIOR_BG


func _tutorial_place() -> StringName:
	return HomeButtonCatalog.WORKSHOP


## Setting up a station: its first table, the table's "+" square, then the
## recipe list's top row.
func _tutorial_targets(step: String) -> Array:
	var kind := str(Tutorial.ASSIGN_KINDS.get(step, ""))
	if kind.is_empty():
		return super(step)
	if _home_menu.is_open() or _upgrades.is_open():
		return []
	var menu: SeedMenu = _menus[kind]
	if menu.is_open():
		var row := menu.first_item_row()
		return [row] if row != null else []
	var chip := _floor.shown_chip(kind)
	if chip != null:
		return [chip]
	var tables := _floor.tables_of(kind)
	return [tables[0]] if not tables.is_empty() else []


func _tutorial_poll(step: String) -> void:
	var kind := str(Tutorial.ASSIGN_KINDS.get(step, ""))
	if kind.is_empty():
		super(step)
		return
	var tables := _floor.tables_of(kind)
	## No table of this kind (no room for the free one), or nothing in its list
	## to choose yet (jars need ingredients from later unlocks): seeing it is enough.
	var menu: SeedMenu = _menus[kind]
	if tables.is_empty() or (menu.is_open() and menu.first_item_row() == null):
		Tutorial.finish(step)
		return
	var slots := tables.size() * (2 if kind == "dry" else 1)
	for slot in slots:
		if not GameState.get_craft_assignment(kind, slot).is_empty():
			Tutorial.finish(step)
			return


func _job_active() -> bool:
	return GameState.is_workshop_active()


func _job_pet_uid() -> String:
	return str(GameState.get_workshop_pet().get("uid", ""))


func _job_pet_node() -> CottagePet:
	return _floor.get_pet() if _floor != null else null


func _assign_job_pet(uid: String) -> bool:
	return GameState.start_workshop(uid)


func _build_job_ui() -> void:
	_floor_art = make_floor_art(FLOOR_TEX)
	add_child(_floor_art)

	_floor = WorkshopFloor.new()
	_floor.name = "WorkshopFloor"
	_floor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_floor)
	_floor.pet_tapped.connect(show_pet_card)
	_floor.assignment_requested.connect(_open_assignment)
	_floor.focus_changed.connect(_on_table_focus)
	_floor.move_changed.connect(_on_move_changed)
	_floor.items_changed.connect(_refresh_menu)

	_menus = {
		"dry": DryingMenu.new(),
		"tincture": TinctureMenu.new(),
		"candle": CandleMenu.new(),
	}
	for station in WorkshopStations.recipe_stations():
		_menus[station.kind] = RecipeMenu.new(station)
	for kind in _menus:
		var menu: SeedMenu = _menus[kind]
		menu.name = "%sMenu" % str(kind).capitalize()
		add_drop_up(menu, _on_assignment_picked, _on_assignment_cleared)
	add_upgrades(WorkshopUpgradesPanel.new())
	_upgrades.upgraded.connect(_floor.layout_station)
	add_edit_mode_button()
	_edit_button.pressed.connect(_on_edit_mode_pressed)
	add_edit_sell_button()
	edit_sell_confirmed.connect(_on_edit_sell_confirmed)
	_build_action_buttons()

	if _job_active():
		_floor.set_pet(GameState.get_workshop_pet())
	_layout_job_ui.call_deferred()


func _on_job_pet_assigned(_uid: String, _previous_uid: String) -> void:
	_floor.set_pet(GameState.get_workshop_pet())


func _open_assignment(kind: String, slot: int) -> void:
	_assign_kind = kind
	_assign_slot = slot
	_close_menus()
	var menu: SeedMenu = _menus.get(kind, _menus["dry"])
	menu.visible = true
	## Height is measured from where the menu sits, so place it before opening.
	_layout_job_ui()
	menu.set_open(true)
	_layout_job_ui()


func _on_assignment_picked(item_id: String) -> void:
	if _assign_slot >= 0:
		GameState.set_craft_assignment(_assign_kind, _assign_slot, item_id)
		_floor.refresh_assignment_chips()
	_close_menus()


func _on_assignment_cleared() -> void:
	if _assign_slot >= 0:
		GameState.set_craft_assignment(_assign_kind, _assign_slot, "")
		_floor.refresh_assignment_chips()
	_close_menus()


func _close_menus() -> void:
	for menu: SeedMenu in _menus.values():
		if menu.is_open():
			menu.set_open(false)


func _refresh_menu() -> void:
	for menu: SeedMenu in _menus.values():
		if menu.is_open():
			menu.refresh()


func _layout_scene() -> void:
	super._layout_scene()
	_layout_job_ui()


func _layout_job_ui() -> void:
	if _floor == null or size.x <= 0.0:
		return
	_floor.play_rect = job_play_rect(FLOOR_GAP_ABOVE_HOTBAR)
	_floor.layout_station()
	place_upgrade_button()
	_place_action_buttons()
	for menu: SeedMenu in _menus.values():
		place_drop_up(menu)


func _build_action_buttons() -> void:
	_sell_button = Button.new()
	_sell_button.name = "SellButton"
	_sell_button.text = "Sell for %d" % WorkshopCatalog.TABLE_SELL_PRICE
	_sell_button.focus_mode = Control.FOCUS_NONE
	_sell_button.visible = false
	_sell_button.add_theme_font_size_override("font_size", 18)
	_sell_button.pressed.connect(_on_sell_pressed)
	add_child(_sell_button)
	_style_sell()


func _place_action_buttons() -> void:
	if _sell_button == null:
		return
	var y := size.y - MenuPanelLayout.hotbar_reserve() - ACTION_BUTTON_H - 8.0
	var width := 150.0
	_sell_button.position = Vector2(size.x - width - 12.0, y)
	_sell_button.size = Vector2(width, ACTION_BUTTON_H)


func _before_upgrades_open() -> void:
	_close_menus()
	_floor.dismiss_chip()
	_set_edit_mode(false)


func _on_table_focus(kind: String, index: int) -> void:
	if kind != _focus_kind or index != _focus_index:
		_sell_armed = false
		_style_sell()
	_focus_kind = kind
	_focus_index = index
	_refresh_actions()


func _on_move_changed(active: bool) -> void:
	if active:
		_sell_armed = false
		_style_sell()
		_close_menus()
	_refresh_actions()


func _refresh_actions() -> void:
	var show := not _edit_mode and not _focus_kind.is_empty() and _floor != null and not _floor.is_moving()
	if _sell_button != null:
		_sell_button.visible = show
	set_edit_sell_visible(_edit_mode and _floor != null and _floor.is_moving())


func _on_edit_mode_pressed() -> void:
	_set_edit_mode(_edit_button.button_pressed)


func _set_edit_mode(on: bool) -> void:
	_edit_mode = on
	set_edit_mode_button(on)
	_sell_armed = false
	_style_sell()
	_close_menus()
	if _floor != null:
		_floor.set_edit_mode(on)
	_refresh_actions()


func _on_edit_sell_confirmed() -> void:
	if _floor == null or not _floor.is_moving():
		return
	var kind := _floor.moving_kind()
	var index := _floor.moving_index()
	if GameState.try_sell_workshop_table(kind, index):
		_floor.cancel_move()
		_refresh_actions()


func _on_sell_pressed() -> void:
	if _focus_kind.is_empty() or _focus_index < 0:
		return
	if not _sell_armed:
		_sell_armed = true
		_style_sell()
		return
	_sell_armed = false
	_style_sell()
	var kind := _focus_kind
	var index := _focus_index
	if GameState.try_sell_workshop_table(kind, index):
		_floor.dismiss_chip()


func _style_sell() -> void:
	if _sell_button == null:
		return
	var box := StyleBoxFlat.new()
	box.bg_color = SELL_ORANGE if _sell_armed else SELL_RED
	box.set_corner_radius_all(8)
	box.content_margin_left = 8
	box.content_margin_right = 8
	_sell_button.add_theme_stylebox_override("normal", box)
	_sell_button.add_theme_stylebox_override("hover", box)
	_sell_button.add_theme_stylebox_override("pressed", box)
	_sell_button.add_theme_stylebox_override("focus", box)
	_sell_button.add_theme_color_override("font_color", Color(1, 0.97, 0.92))
	_sell_button.add_theme_color_override("font_hover_color", Color(1, 0.97, 0.92))
	_sell_button.add_theme_color_override("font_pressed_color", Color(1, 0.97, 0.92))
