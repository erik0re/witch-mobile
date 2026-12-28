class_name ItemShopHub
extends PetJobHubBase
## Item shop screen: a wood floorboard floor on the same 6×8 grid as the
## workshop. Empty cells are paths, and the pet stocks a table from any of the
## eight cells around it. Tapping a table opens a menu like the workshop table
## menu, with the item name, sale price, owned quantity, and a picture square.
## Tapping that square opens ShopItemList, styled like the workshop ingredient
## list, with everything this renown can sell, even items the bag doesn't have yet.
## Edit Mode shows Buy a table, which buys a regular Shop Table for 1000 gold.
## Picking a pet makes it the shopkeeper (GameState.start_shop); tapping the
## shopkeeper shows the heart-eyes emote. The Pets list sends that pet home
## or fills the empty slot.

var _floor_art: ShopFloorArt
var _floor: ItemShopFloor
var _item_list: ShopItemList
var _item_dim: ColorRect
var _assign_table := -1
var _edit_mode := false
var _buy_table_button: Button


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
			return [_edit_button] if _edit_button != null and not _home_menu.is_open() else []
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
			if _edit_mode:
				Tutorial.finish(step)
		Tutorial.UPGRADES_VIEW:
			if not _edit_mode:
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

	_item_list = ShopItemList.new()
	_item_list.name = "ShopItemList"
	_item_list.visible = false
	_item_list.pixel_scale = ForestTopHud.HOTBAR_SCALE
	_item_list.show_back_button = true
	_item_list.show_filter = true
	_item_list.back_requested.connect(_close_item_list)
	_item_list.cell_tapped.connect(_on_item_picked)
	add_child(_item_list)
	_item_dim = ColorRect.new()
	_item_dim.name = "ItemListDim"
	_item_dim.color = HomeMenuOverlay.MENU_DIM
	_item_dim.visible = false
	_item_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_item_dim.z_index = 21
	_item_dim.gui_input.connect(_on_item_dim)
	add_child(_item_dim)
	_place_item_list()

	add_edit_mode_button()
	_add_buy_table_button()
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
	## Opening the item list hides the table menu. Keep the table chosen until the list closes.
	if index < 0 and _item_list != null and _item_list.visible:
		return
	if index == _assign_table:
		return
	_assign_table = index
	_close_item_list()


func _before_upgrades_open() -> void:
	_close_scene_overlays()
	_set_edit_mode(false)


func _close_scene_overlays() -> void:
	_close_item_list()
	if _floor != null:
		_floor.dismiss_chip()


func _open_item_list(index: int) -> void:
	if _item_list == null:
		return
	_assign_table = index
	_item_list.show_clear = not GameState.get_shop_assignment(index).is_empty()
	_item_list.table_tier = GameState.get_shop_table_tier(index)
	_item_list.table_index = index
	## Tutorial: the top row is something the player just foraged.
	if Tutorial.is_at(Tutorial.SELL) and _has_sellable_stock():
		_item_list.set_owned_only(true)
	_item_list.visible = true
	_item_list.refresh()
	_place_item_list()
	_floor.dismiss_chip()
	_sync_item_dim()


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
	_sync_item_dim()
	if was_open and _assign_table >= 0 and _floor != null:
		_floor.reopen_focus(_assign_table)


## Outside click closes the item list and the table menu under it.
func _dismiss_item_list_to_scene() -> void:
	if _item_list != null:
		_item_list.visible = false
	_assign_table = -1
	_sync_item_dim()
	if _floor != null:
		_floor.dismiss_chip()


## Same size, shape, and place as the shop table menu.
func _place_item_list() -> void:
	if _item_list == null:
		return
	var target := _overlay_child(_item_list)
	if target == null:
		return
	var area := size
	var width := minf(340.0, area.x - 24.0)
	var height := minf(520.0, area.y - 24.0)
	target.set_anchors_preset(Control.PRESET_TOP_LEFT)
	target.anchor_right = 0.0
	target.anchor_bottom = 0.0
	target.size = Vector2(width, height)
	target.position = ((area - target.size) * 0.5).round()
	target.z_index = 22
	_sync_item_dim()


func _sync_item_dim() -> void:
	if _item_dim == null:
		return
	_item_dim.position = Vector2.ZERO
	_item_dim.size = size
	_item_dim.visible = _item_list != null and _item_list.visible
	if _item_dim.visible:
		move_child(_item_dim, get_child_count() - 1)
		var menu := _overlay_child(_item_list)
		if menu != null:
			move_child(menu, get_child_count() - 1)


## The item list is wrapped in ShopItemMenu, so raise that paper panel.
func _overlay_child(node: Node) -> Control:
	var walk := node
	while walk != null and walk.get_parent() != self:
		walk = walk.get_parent()
	return walk as Control


func _on_item_dim(event: InputEvent) -> void:
	var tap := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap = true
	elif event is InputEventScreenTouch and event.pressed:
		tap = true
	if not tap:
		return
	_dismiss_item_list_to_scene()
	_item_dim.accept_event()


func _on_item_sold(_table_index: int, _item_id: String, _price: int) -> void:
	_refresh_player_labels()


func _layout_scene() -> void:
	super._layout_scene()
	_layout_job_ui()


func _layout_job_ui() -> void:
	if _floor == null or size.x <= 0.0:
		return
	_floor.play_rect = job_play_rect()
	_floor_art.set_wall_bottom(_floor.play_rect.position.y)
	_floor.layout_tables()
	place_upgrade_button()
	_place_buy_table_button()
	if _item_list != null and _item_list.visible:
		_place_item_list()


func _on_move_changed(active: bool) -> void:
	if active:
		_close_item_list()
		clear_edit_pet()
	_refresh_actions()


func _refresh_actions() -> void:
	set_edit_sell_visible(_edit_mode and _floor != null and _floor.is_moving() and _edit_pet_uid.is_empty())


func _on_edit_mode_pressed() -> void:
	_set_edit_mode(_edit_button.button_pressed)


func _set_edit_mode(on: bool) -> void:
	_edit_mode = on
	set_edit_mode_button(on)
	set_job_edit_mode(on)
	_close_item_list()
	if _floor != null:
		_floor.set_edit_mode(on)
	_refresh_actions()
	_refresh_buy_table_button()


func _add_buy_table_button() -> void:
	_buy_table_button = Button.new()
	_buy_table_button.name = "BuyTableButton"
	_buy_table_button.text = _buy_table_label()
	_buy_table_button.focus_mode = Control.FOCUS_NONE
	_buy_table_button.visible = false
	_buy_table_button.custom_minimum_size = Vector2(148.0, PetJobHubBase.JOB_BUTTON_H)
	_buy_table_button.size = _buy_table_button.custom_minimum_size
	_buy_table_button.add_theme_font_size_override("font_size", 13)
	MiniGameTheme.style_paper_button(_buy_table_button, ProfileMenuTheme.palette())
	_buy_table_button.pressed.connect(_on_buy_table_pressed)
	add_child(_buy_table_button)
	GameState.shop_tables_changed.connect(_refresh_buy_table_button)
	_place_buy_table_button()


func _place_buy_table_button() -> void:
	if _buy_table_button == null or _edit_button == null:
		return
	_buy_table_button.size = Vector2(148.0, PetJobHubBase.JOB_BUTTON_H)
	_buy_table_button.position = Vector2(
		_edit_button.position.x - _buy_table_button.size.x - PetJobHubBase.JOB_BUTTON_GAP,
		_edit_button.position.y
	)


func _refresh_buy_table_button() -> void:
	if _buy_table_button == null:
		return
	var shaking := _floor != null and _floor.is_moving()
	_buy_table_button.visible = _edit_mode and not shaking
	_buy_table_button.text = _buy_table_label()
	var full := GameState.get_shop_table_count() >= ItemShopCatalog.TABLE_COUNT
	_buy_table_button.disabled = full or GameState.gold < GameState.buy_price(ItemShopCatalog.TABLE_PRICE)
	_place_buy_table_button()


func _buy_table_label() -> String:
	return "Buy a table %dg" % ItemShopCatalog.TABLE_PRICE


func _on_buy_table_pressed() -> void:
	if GameState.try_buy_shop_table(0):
		_floor.layout_tables()
		_refresh_player_labels()
	_refresh_buy_table_button()


func _on_edit_sell_confirmed() -> void:
	if _floor == null or not _floor.is_moving():
		return
	var index := _floor.moving_index()
	if GameState.try_sell_shop_table(index):
		_floor.cancel_move()
		_refresh_actions()
		_refresh_buy_table_button()
