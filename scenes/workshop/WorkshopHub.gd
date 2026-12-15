class_name WorkshopHub
extends PetJobHubBase
## Workshop screen. Stations share one grid. Each station starts with one table
## when it unlocks; the up arrow buys more. Tapping a table shows its recipe
## squares, plus Swap and Sell along the bottom.
## Picking a pet makes it the crafter (GameState.start_workshop).

const FLOOR_TEX := preload("res://assets/cottage/pet_shop/floor.png")
const ACTION_BUTTON_H := 52.0
## Taller than the other jobs' gap: Swap and Sell sit above the hotbar.
const FLOOR_GAP_ABOVE_HOTBAR := 70.0
const SELL_RED := Color(0.78, 0.16, 0.14)
const SELL_ORANGE := Color(0.95, 0.52, 0.12)

var _floor_art: TextureRect
var _floor: WorkshopFloor
## One recipe list per station kind ("dry", "tincture", "candle", "jar").
var _menus: Dictionary = {}
var _assign_kind := ""
var _assign_slot := -1
var _swap_button: Button
var _sell_button: Button
var _focus_kind := ""
var _focus_index := -1
var _sell_armed := false


func _background_color() -> Color:
	return ForestTopHud.INTERIOR_BG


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
		"jar": JarMenu.new(),
	}
	for kind in _menus:
		var menu: SeedMenu = _menus[kind]
		menu.name = "%sMenu" % str(kind).capitalize()
		add_drop_up(menu, _on_assignment_picked, _on_assignment_cleared)
	add_upgrades(WorkshopUpgradesPanel.new())
	_upgrades.upgraded.connect(_floor.layout_station)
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
	_swap_button = Button.new()
	_swap_button.name = "SwapButton"
	_swap_button.text = "Swap"
	_swap_button.focus_mode = Control.FOCUS_NONE
	_swap_button.visible = false
	_swap_button.add_theme_font_size_override("font_size", 18)
	MiniGameTheme.style_paper_button(_swap_button, ProfileMenuTheme.palette())
	_swap_button.pressed.connect(_on_swap_pressed)
	add_child(_swap_button)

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
	if _swap_button == null or _sell_button == null:
		return
	var y := size.y - MenuPanelLayout.hotbar_reserve() - ACTION_BUTTON_H - 8.0
	var width := 150.0
	_swap_button.position = Vector2(12.0, y)
	_swap_button.size = Vector2(width, ACTION_BUTTON_H)
	_sell_button.position = Vector2(size.x - width - 12.0, y)
	_sell_button.size = Vector2(width, ACTION_BUTTON_H)


func _before_upgrades_open() -> void:
	_close_menus()
	_floor.dismiss_chip()
	if _floor.is_moving():
		_floor.cancel_move()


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
	var show := not _focus_kind.is_empty() and _floor != null and not _floor.is_moving()
	if _swap_button != null:
		_swap_button.visible = show
	if _sell_button != null:
		_sell_button.visible = show


func _on_swap_pressed() -> void:
	_sell_armed = false
	_style_sell()
	_close_menus()
	_floor.begin_move()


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
