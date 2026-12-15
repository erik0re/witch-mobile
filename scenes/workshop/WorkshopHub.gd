class_name WorkshopHub
extends PetJobHubBase
## Workshop screen. Stations share one grid. Each station starts with one table
## when it unlocks; the up arrow buys more. Tapping a table shows its recipe
## squares, plus Swap and Sell along the bottom.
## Picking a pet makes it the crafter (GameState.start_workshop).

const FLOOR_TEX := preload("res://assets/cottage/pet_shop/floor.png")
const FLOOR_MARGIN_TOP := 188.0
const UPGRADE_BUTTON_SIZE := 64.0
const UPGRADE_ARROW_SIZE := 30.0
const ACTION_BUTTON_H := 52.0
const FLOOR_GAP_ABOVE_HOTBAR := 70.0
const MENU_GAP := 0.0
const SELL_RED := Color(0.78, 0.16, 0.14)
const SELL_ORANGE := Color(0.95, 0.52, 0.12)

var _floor_art: TextureRect
var _floor: WorkshopFloor
var _menu: DryingMenu
var _tinctures: TinctureMenu
var _candles: CandleMenu
var _jars: JarMenu
var _assign_kind := ""
var _assign_slot := -1
var _upgrade_button: Button
var _upgrades: WorkshopUpgradesPanel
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
	_floor_art = TextureRect.new()
	_floor_art.name = "FloorArt"
	_floor_art.texture = FLOOR_TEX
	_floor_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_floor_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_floor_art.stretch_mode = TextureRect.STRETCH_SCALE
	_floor_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floor_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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

	_menu = DryingMenu.new()
	_menu.name = "DryingMenu"
	_prepare_menu(_menu)
	add_child(_menu)
	_tinctures = TinctureMenu.new()
	_tinctures.name = "TinctureMenu"
	_prepare_menu(_tinctures)
	add_child(_tinctures)
	_candles = CandleMenu.new()
	_candles.name = "CandleMenu"
	_prepare_menu(_candles)
	add_child(_candles)
	_jars = JarMenu.new()
	_jars.name = "JarMenu"
	_prepare_menu(_jars)
	add_child(_jars)
	_build_upgrade_button()
	_build_action_buttons()

	if _job_active():
		_floor.set_pet(GameState.get_workshop_pet())
	_layout_job_ui.call_deferred()


func _on_job_pet_assigned(_uid: String, _previous_uid: String) -> void:
	_floor.set_pet(GameState.get_workshop_pet())


func _prepare_menu(menu: SeedMenu) -> void:
	menu.visible = false
	menu.set_pick_one(true)
	menu.set_allow_clear(true)
	menu.item_picked.connect(_on_assignment_picked)
	menu.cleared.connect(_on_assignment_cleared)
	menu.closed.connect(_on_menu_closed)


func _open_assignment(kind: String, slot: int) -> void:
	_assign_kind = kind
	_assign_slot = slot
	_close_menus()
	var menu := _menu_for(kind)
	menu.visible = true
	## Height is measured from where the menu sits, so place it before opening.
	_layout_job_ui()
	menu.set_open(true)
	_layout_job_ui()


func _menu_for(kind: String) -> SeedMenu:
	match kind:
		"tincture":
			return _tinctures
		"candle":
			return _candles
		"jar":
			return _jars
		_:
			return _menu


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


func _on_menu_closed() -> void:
	for menu in [_menu, _tinctures, _candles, _jars]:
		if menu != null and not menu.is_open():
			menu.visible = false


func _close_menus() -> void:
	for menu in [_menu, _tinctures, _candles, _jars]:
		if menu != null and menu.is_open():
			menu.set_open(false)


func _refresh_menu() -> void:
	if _menu.is_open():
		_menu.refresh()
	if _tinctures.is_open():
		_tinctures.refresh()
	if _candles.is_open():
		_candles.refresh()
	if _jars.is_open():
		_jars.refresh()


func _layout_scene() -> void:
	super._layout_scene()
	_layout_job_ui()


func _layout_job_ui() -> void:
	if _floor == null or size.x <= 0.0:
		return
	_floor.play_rect = Rect2(
		0.0,
		FLOOR_MARGIN_TOP,
		size.x,
		maxf(0.0, size.y - FLOOR_MARGIN_TOP - MenuPanelLayout.hotbar_reserve() - FLOOR_GAP_ABOVE_HOTBAR)
	)
	_floor.layout_station()
	_place_upgrade_button()
	_place_action_buttons()
	if _hotbar == null:
		return
	var bar := _hotbar.get_global_rect()
	for menu in [_menu, _tinctures, _candles, _jars]:
		if menu == null or not menu.visible:
			continue
		menu.position = Vector2(
			bar.position.x + (bar.size.x - menu.size.x) * 0.5,
			bar.position.y - menu.size.y - MENU_GAP
		)
		if menu.is_open():
			menu.refresh()


func _build_upgrade_button() -> void:
	_upgrade_button = Button.new()
	_upgrade_button.name = "WorkshopUpgradesButton"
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

	var layer := CanvasLayer.new()
	layer.name = "WorkshopUpgradesLayer"
	layer.layer = 36
	add_child(layer)
	_upgrades = WorkshopUpgradesPanel.new()
	_upgrades.name = "WorkshopUpgradesPanel"
	layer.add_child(_upgrades)
	_upgrades.table_bought.connect(func() -> void: _floor.layout_station())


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


func _place_upgrade_button() -> void:
	if _upgrade_button == null:
		return
	var btn := _upgrade_button.size
	_upgrade_button.position = Vector2(
		size.x - btn.x - 10.0,
		FLOOR_MARGIN_TOP - btn.y - 8.0
	)


func _place_action_buttons() -> void:
	if _swap_button == null or _sell_button == null:
		return
	var y := size.y - MenuPanelLayout.hotbar_reserve() - ACTION_BUTTON_H - 8.0
	var width := 150.0
	_swap_button.position = Vector2(12.0, y)
	_swap_button.size = Vector2(width, ACTION_BUTTON_H)
	_sell_button.position = Vector2(size.x - width - 12.0, y)
	_sell_button.size = Vector2(width, ACTION_BUTTON_H)


func _on_upgrade_pressed() -> void:
	if _upgrades.is_open():
		_upgrades.close()
		return
	_close_menus()
	_floor.dismiss_chip()
	if _floor.is_moving():
		_floor.cancel_move()
	_upgrades.open()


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
	if not GameState.try_sell_workshop_table(kind, index):
		PickupPopup.spawn_text(self, "Bag is full", size * 0.5)
		return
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
