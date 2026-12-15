class_name ItemShopHub
extends PetJobHubBase
## Item shop screen: the pet shop's wood floor + carpet and a grid of tables.
## Tapping a table pops a square; tapping that square opens the list of
## everything this renown can sell, even items the bag doesn't have yet.
## The up arrow at the top right opens Shop Upgrades.
## Picking a pet makes it the shopkeeper (GameState.start_shop); tapping the
## shopkeeper reopens the pet list to swap.

const FLOOR_TEX := preload("res://assets/cottage/pet_shop/floor.png")

var _floor_art: TextureRect
var _floor: ItemShopFloor
var _item_menu: ItemShopMenu
var _assign_table := -1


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
	_floor.items_changed.connect(_refresh_item_menu)

	_item_menu = ItemShopMenu.new()
	_item_menu.name = "ItemShopMenu"
	add_drop_up(_item_menu, _on_item_picked, _on_table_cleared)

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
	_assign_table = index
	_item_menu.visible = true
	## The list's height comes from where the menu sits. It starts at the top of
	## the screen, which only leaves room for Clear, so place it before opening.
	_layout_job_ui()
	_item_menu.set_open(true)


func _on_item_picked(item_id: String) -> void:
	if _assign_table >= 0:
		_floor.assign_table(_assign_table, item_id)
	_close_item_list()


func _on_table_cleared() -> void:
	if _assign_table >= 0:
		_floor.clear_table(_assign_table)
	_close_item_list()


func _close_item_list() -> void:
	if _item_menu != null and _item_menu.is_open():
		_item_menu.set_open(false)


func _on_item_sold(_table_index: int, _item_id: String, _price: int) -> void:
	_refresh_player_labels()


func _refresh_item_menu() -> void:
	if _item_menu.is_open():
		_item_menu.refresh()


func _layout_scene() -> void:
	super._layout_scene()
	_layout_job_ui()


func _layout_job_ui() -> void:
	if _floor == null or size.x <= 0.0:
		return
	_floor.play_rect = job_play_rect()
	_floor.layout_tables()
	place_upgrade_button()
	place_drop_up(_item_menu)
