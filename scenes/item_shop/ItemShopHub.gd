class_name ItemShopHub
extends PetJobHubBase
## Item shop screen: a wood floorboard floor on the same 6×8 grid as the
## workshop. Empty cells are paths, and the pet stocks a table from any of the
## eight cells around it. Tapping a table opens a menu like the workshop table
## menu, with the item name, sale price, owned quantity, and a picture square.
## Tapping that square opens ShopItemList, styled like the workshop ingredient
## list, with everything this renown can sell, even items the bag doesn't have yet.
## Upgrades, above the hotbar, opens Shop Upgrades.
## Picking a pet makes it the shopkeeper (GameState.start_shop); tapping the
## shopkeeper shows the heart-eyes emote. The Pets list sends that pet home
## or fills the empty slot.

const ACTION_BUTTON_H := 52.0
## Taller than the other jobs' gap: Sell sits above the job buttons.
const FLOOR_GAP_ABOVE_HOTBAR := 70.0
const SELL_RED := Color(0.78, 0.16, 0.14)
const SELL_ORANGE := Color(0.95, 0.52, 0.12)

var _floor_art: ShopFloorArt
var _floor: ItemShopFloor
var _item_list: ShopItemList
var _assign_table := -1
var _sell_button: Button
var _edit_mode := false
var _focus_table := -1
var _sell_armed := false


func _tutorial_place() -> StringName:
	return HomeButtonCatalog.SHOP


## Selling: first table, its "+" square, then the top row of the item list.
func _tutorial_targets(step: String) -> Array:
	match step:
		Tutorial.SELL:
			if _item_list != null and _item_list.visible:
				var cell := _item_list.first_cell()
				return [cell] if cell != null else []
			if _home_menu != null and _home_menu.is_open():
				return []
			var chip := _floor.shown_chip()
			return [chip if chip != null else _floor.table_node(0)]
		Tutorial.SHOP_UPGRADES:
			return [_upgrade_button] if not _home_menu.is_open() else []
	return super(step)


func _tutorial_poll(step: String) -> void:
	match step:
		Tutorial.SELL:
			for i in GameState.get_shop_table_count():
				if not GameState.get_shop_assignment(i).is_empty():
					_item_list.set_owned_only(false)
					Tutorial.finish(step)
					return
		Tutorial.SHOP_UPGRADES:
			if _upgrades.is_open():
				Tutorial.finish(step)
		Tutorial.UPGRADES_VIEW:
			if not _upgrades.is_open():
				Tutorial.finish(step)
		_:
			super(step)


func _background_color() -> Color:
	return ForestTopHud.INTERIOR_BG


func _job_active() -> bool:
	return GameState.is_shop_active()


func _job_location() -> String:
	return GameState.PET_LOCATION_SHOP


func _job_pet_uid() -> String:
	return str(GameState.get_shop_pet().get("uid", ""))


func _job_pet_node() -> CottagePet:
	return _floor.get_pet() if _floor != null else null


func _assign_job_pet(uid: String) -> bool:
	return GameState.start_shop(uid)


func _build_job_ui() -> void:
	_floor_art = ShopFloorArt.new()
	add_child(_floor_art)

	_floor = ItemShopFloor.new()
	_floor.name = "ItemShopFloor"
	_floor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_floor)
	_floor.pet_tapped.connect(on_job_pet_tapped)
	_floor.assignment_requested.connect(_open_item_list)
	_floor.focus_changed.connect(_on_table_focus)
	_floor.move_changed.connect(_on_move_changed)
	_build_action_buttons()

	_item_list = ShopItemList.new()
	_item_list.name = "ShopItemList"
	_item_list.visible = false
	_item_list.pixel_scale = ForestTopHud.HOTBAR_SCALE
	_item_list.show_back_button = true
	_item_list.show_filter = true
	_item_list.back_requested.connect(_close_item_list)
	_item_list.cell_tapped.connect(_on_item_picked)
	add_child(_item_list)
	_place_item_list()

	add_upgrades(ShopUpgradesPanel.new())
	_upgrades.upgraded.connect(_floor.layout_tables)
	add_edit_mode_button()
	_edit_button.pressed.connect(_on_edit_mode_pressed)
	add_edit_sell_button()
	edit_sell_confirmed.connect(_on_edit_sell_confirmed)
	add_job_pet_controls()

	GameState.shop_item_sold.connect(_on_item_sold)
	if _job_active():
		_floor.set_pet(GameState.get_shop_pet())
	_layout_job_ui.call_deferred()


func _on_job_pet_assigned(_uid: String, _previous_uid: String) -> void:
	_refresh_job_pets()


func _refresh_job_pets() -> void:
	if _floor == null:
		return
	_floor.set_pet(GameState.get_shop_pet() if _job_active() else {})


func _cancel_edit_move() -> void:
	if _floor != null and _floor.is_moving():
		_floor.cancel_move()


func _on_table_focus(index: int) -> void:
	if index != _focus_table:
		_sell_armed = false
		_style_sell()
	_focus_table = index
	_refresh_actions()
	## Opening the item list hides the table menu. Keep the table chosen until the list closes.
	if index < 0 and _item_list != null and _item_list.visible:
		return
	if index == _assign_table:
		return
	_assign_table = index
	_close_item_list()


func _before_upgrades_open() -> void:
	_close_item_list()
	_floor.dismiss_chip()
	_set_edit_mode(false)


func _open_item_list(index: int) -> void:
	if _item_list == null:
		return
	_assign_table = index
	_item_list.show_clear = not GameState.get_shop_assignment(index).is_empty()
	## Tutorial: the top row is something the player just foraged.
	if Tutorial.is_at(Tutorial.SELL) and _has_sellable_stock():
		_item_list.set_owned_only(true)
	_item_list.visible = true
	_item_list.refresh()
	_place_item_list()
	_floor.dismiss_chip()


func _has_sellable_stock() -> bool:
	for item_id in ItemShopCatalog.sellable_ids(GameState.get_renown_level()):
		if GameState.count_item(item_id) > 0:
			return true
	return false


func _on_item_picked(key: String) -> void:
	if _assign_table < 0:
		return
	if key == ShopItemList.CLEAR_KEY:
		_floor.clear_table(_assign_table)
	else:
		_floor.assign_table(_assign_table, key)
	_close_item_list()


func _close_item_list() -> void:
	var was_open := _item_list != null and _item_list.visible
	if _item_list != null:
		_item_list.visible = false
	if was_open and _assign_table >= 0 and _floor != null:
		_floor.reopen_focus(_assign_table)


## Same size, shape, and place as the shop table menu.
func _place_item_list() -> void:
	if _item_list == null:
		return
	var host := _item_list.get_parent() as Control
	var target := host if host != null and host != self else _item_list
	if target.get_parent() != null and target.get_parent().name == "ShopItemMenu":
		target = target.get_parent() as Control
	var area := size
	var width := minf(340.0, area.x - 24.0)
	var height := minf(520.0, area.y - 24.0)
	target.set_anchors_preset(Control.PRESET_TOP_LEFT)
	target.anchor_right = 0.0
	target.anchor_bottom = 0.0
	target.size = Vector2(width, height)
	target.position = ((area - target.size) * 0.5).round()
	target.z_index = 22


func _on_item_sold(_table_index: int, _item_id: String, _price: int) -> void:
	_refresh_player_labels()


func _layout_scene() -> void:
	super._layout_scene()
	_layout_job_ui()


func _layout_job_ui() -> void:
	if _floor == null or size.x <= 0.0:
		return
	_floor.play_rect = job_play_rect(FLOOR_GAP_ABOVE_HOTBAR)
	_floor_art.set_wall_bottom(_floor.play_rect.position.y)
	_floor.layout_tables()
	place_upgrade_button()
	_place_action_buttons()
	if _item_list != null and _item_list.visible:
		_place_item_list()


func _build_action_buttons() -> void:
	_sell_button = Button.new()
	_sell_button.name = "SellButton"
	_sell_button.text = "Sell for %d" % ItemShopCatalog.TABLE_SELL_PRICE
	_sell_button.focus_mode = Control.FOCUS_NONE
	_sell_button.visible = false
	## The table menu draws above the floor, so Sell stays above that menu.
	_sell_button.z_index = 30
	_sell_button.add_theme_font_size_override("font_size", 18)
	_sell_button.pressed.connect(_on_sell_pressed)
	add_child(_sell_button)
	_style_sell()


func _place_action_buttons() -> void:
	if _sell_button == null:
		return
	var y := job_button_row_y() - ACTION_BUTTON_H - 8.0
	var width := 150.0
	_sell_button.position = Vector2(size.x - width - 12.0, y)
	_sell_button.size = Vector2(width, ACTION_BUTTON_H)


func _on_move_changed(active: bool) -> void:
	if active:
		_sell_armed = false
		_style_sell()
		_close_item_list()
		clear_edit_pet()
	_refresh_actions()


func _refresh_actions() -> void:
	var show := not _edit_mode and _focus_table >= 0 and _floor != null and not _floor.is_moving()
	if _sell_button != null:
		_sell_button.visible = show
	set_edit_sell_visible(_edit_mode and _floor != null and _floor.is_moving() and _edit_pet_uid.is_empty())


func _on_edit_mode_pressed() -> void:
	_set_edit_mode(_edit_button.button_pressed)


func _set_edit_mode(on: bool) -> void:
	_edit_mode = on
	set_edit_mode_button(on)
	set_job_edit_mode(on)
	_sell_armed = false
	_style_sell()
	_close_item_list()
	if _floor != null:
		_floor.set_edit_mode(on)
	_refresh_actions()


func _on_edit_sell_confirmed() -> void:
	if _floor == null or not _floor.is_moving():
		return
	var index := _floor.moving_index()
	if GameState.try_sell_shop_table(index):
		_floor.cancel_move()
		_refresh_actions()


func _on_sell_pressed() -> void:
	if _focus_table < 0:
		return
	if not _sell_armed:
		_sell_armed = true
		_style_sell()
		return
	_sell_armed = false
	_style_sell()
	var index := _focus_table
	if GameState.try_sell_shop_table(index):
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
