class_name ItemShopHub
extends PetJobHubBase
## Item shop screen: the pet shop's wood floor + carpet and a grid of tables.
## Tapping a table pops a square; tapping that square opens ShopItemList (a
## home-menu page laid out like Inventory) with everything this renown can
## sell, even items the bag doesn't have yet.
## The up arrow at the top right opens Shop Upgrades.
## Picking a pet makes it the shopkeeper (GameState.start_shop); tapping the
## shopkeeper reopens the pet list to swap.

const FLOOR_TEX := preload("res://assets/cottage/pet_shop/floor.png")

var _floor_art: TextureRect
var _floor: ItemShopFloor
var _item_list: ShopItemList
var _assign_table := -1


func _tutorial_place() -> StringName:
	return HomeButtonCatalog.SHOP


## Selling: first table, its "+" square, then the top row of the item list.
func _tutorial_targets(step: String) -> Array:
	match step:
		Tutorial.SELL:
			if _home_menu.is_showing_list(ShopItemList.LIST_ID):
				var cell := _item_list.first_cell()
				return [cell] if cell != null else []
			if _home_menu.is_open():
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


func _job_pet_uid() -> String:
	return str(GameState.get_shop_pet().get("uid", ""))


func _job_pet_node() -> CottagePet:
	return _floor.get_pet() if _floor != null else null


func _assign_job_pet(uid: String) -> bool:
	return GameState.start_shop(uid)


func _build_job_ui() -> void:
	_floor_art = make_floor_art(FLOOR_TEX)
	add_child(_floor_art)

	_floor = ItemShopFloor.new()
	_floor.name = "ItemShopFloor"
	_floor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_floor)
	_floor.pet_tapped.connect(show_pet_card)
	_floor.assignment_requested.connect(_open_item_list)
	_floor.focus_changed.connect(_on_table_focus)

	if _home_menu != null:
		_item_list = ShopItemList.new()
		_home_menu.add_page_list(ShopItemList.LIST_ID, _item_list, "ShopItemList")
		_home_menu.list_cell_tapped.connect(_on_item_list_tapped)

	add_upgrades(ShopUpgradesPanel.new())
	_upgrades.upgraded.connect(_floor.layout_tables)

	GameState.shop_item_sold.connect(_on_item_sold)
	if _job_active():
		_floor.set_pet(GameState.get_shop_pet())
	_layout_job_ui.call_deferred()


func _on_job_pet_assigned(_uid: String, _previous_uid: String) -> void:
	_floor.set_pet(GameState.get_shop_pet())


func _on_table_focus(index: int) -> void:
	if index == _assign_table:
		return
	_assign_table = index
	_close_item_list()


func _before_upgrades_open() -> void:
	_close_item_list()
	_floor.dismiss_chip()


func _open_item_list(index: int) -> void:
	if _item_list == null:
		return
	_assign_table = index
	_item_list.show_clear = not GameState.get_shop_assignment(index).is_empty()
	## Tutorial: the top row is something the player just foraged.
	if Tutorial.is_at(Tutorial.SELL) and _has_sellable_stock():
		_item_list.set_owned_only(true)
	_home_menu.open_list(ShopItemList.LIST_ID, true)


func _has_sellable_stock() -> bool:
	for item_id in ItemShopCatalog.sellable_ids(GameState.get_renown_level()):
		if GameState.count_item(item_id) > 0:
			return true
	return false


func _on_item_list_tapped(list_id: StringName, key: String) -> void:
	if list_id != ShopItemList.LIST_ID or _assign_table < 0:
		return
	if key == ShopItemList.CLEAR_KEY:
		_floor.clear_table(_assign_table)
	else:
		_floor.assign_table(_assign_table, key)
	_close_item_list()


func _close_item_list() -> void:
	if _home_menu != null and _home_menu.is_showing_list(ShopItemList.LIST_ID):
		_home_menu.close()


func _on_item_sold(_table_index: int, _item_id: String, _price: int) -> void:
	_refresh_player_labels()


func _layout_scene() -> void:
	super._layout_scene()
	_layout_job_ui()


func _layout_job_ui() -> void:
	if _floor == null or size.x <= 0.0:
		return
	_floor.play_rect = job_play_rect()
	_floor.layout_tables()
	place_upgrade_button()
