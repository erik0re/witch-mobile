class_name ItemShopHub
extends PetJobHubBase
## Item shop screen: the pet shop's wood floor + carpet and a grid of tables.
## Tapping a table pops a square; tapping that square opens the list of
## everything this renown can sell, even items the bag doesn't have yet.
## The up arrow at the top right opens Shop Upgrades.
## Picking a pet makes it the shopkeeper (GameState.start_shop); tapping the
## shopkeeper reopens the pet list to swap.

const FLOOR_TEX := preload("res://assets/cottage/pet_shop/floor.png")
## Below the top bar and the upgrades arrow.
const FLOOR_MARGIN_TOP := 188.0
const UPGRADE_BUTTON_SIZE := 64.0
const UPGRADE_ARROW_SIZE := 30.0
## Room above the hotbar for the drop-up menu.
const FLOOR_GAP_ABOVE_HOTBAR := 54.0
const ITEM_MENU_GAP := 0.0

var _floor_art: TextureRect
var _floor: ItemShopFloor
var _item_menu: ItemShopMenu
var _upgrade_button: Button
var _upgrades: ShopUpgradesPanel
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
	_floor_art = TextureRect.new()
	_floor_art.name = "FloorArt"
	_floor_art.texture = FLOOR_TEX
	_floor_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_floor_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_floor_art.stretch_mode = TextureRect.STRETCH_SCALE
	_floor_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floor_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	_item_menu.set_pick_one(true)
	_item_menu.set_allow_clear(true)
	_item_menu.visible = false
	## The table square uses a higher z index than the floor, so the list has
	## to sit above that or the square covers the rows.
	_item_menu.z_index = 20
	add_child(_item_menu)
	_item_menu.item_picked.connect(_on_item_picked)
	_item_menu.cleared.connect(_on_table_cleared)
	_item_menu.closed.connect(_on_item_menu_closed)

	_upgrade_button = Button.new()
	_upgrade_button.name = "ShopUpgradesButton"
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
	upgrades_layer.name = "ShopUpgradesLayer"
	upgrades_layer.layer = 36
	add_child(upgrades_layer)
	_upgrades = ShopUpgradesPanel.new()
	_upgrades.name = "ShopUpgradesPanel"
	upgrades_layer.add_child(_upgrades)
	_upgrades.table_bought.connect(_on_table_bought)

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


func _on_upgrade_pressed() -> void:
	if _upgrades.is_open():
		_upgrades.close()
		return
	_close_item_list()
	_floor.dismiss_chip()
	_upgrades.open()


func _on_table_bought() -> void:
	_floor.layout_tables()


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


func _on_item_menu_closed() -> void:
	_item_menu.visible = false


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
	_floor.play_rect = Rect2(
		0.0,
		FLOOR_MARGIN_TOP,
		size.x,
		maxf(0.0, size.y - FLOOR_MARGIN_TOP - MenuPanelLayout.hotbar_reserve() - FLOOR_GAP_ABOVE_HOTBAR)
	)
	_floor.layout_tables()
	if _upgrade_button != null:
		var btn := _upgrade_button.size
		_upgrade_button.position = Vector2(
			size.x - btn.x - 10.0,
			FLOOR_MARGIN_TOP - btn.y - 8.0
		)
	if _hotbar != null and _item_menu != null and _item_menu.visible:
		var bar := _hotbar.get_global_rect()
		_item_menu.position = Vector2(
			bar.position.x + (bar.size.x - _item_menu.size.x) * 0.5,
			bar.position.y - _item_menu.size.y - ITEM_MENU_GAP
		)
		if _item_menu.is_open():
			_item_menu.refresh()
