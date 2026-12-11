class_name ItemShopHub
extends PetJobHubBase
## Item shop screen: the pet shop's wood floor + carpet, two columns of tables
## (ItemShopFloor), and the Items drop-up centered just above the hotbar.
## Picking a pet makes it the shopkeeper (GameState.start_shop); tapping the
## shopkeeper reopens the pet list to swap.

const FLOOR_TEX := preload("res://assets/cottage/pet_shop/floor.png")
## Tables are centered between these margins.
const FLOOR_MARGIN_TOP := 120.0
## Room above the hotbar for the drop-up menu.
const FLOOR_GAP_ABOVE_HOTBAR := 54.0
const ITEM_MENU_GAP := 0.0

var _floor_art: TextureRect
var _floor: ItemShopFloor
var _item_menu: ItemShopMenu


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
	_floor.items_changed.connect(_refresh_item_menu)

	_item_menu = ItemShopMenu.new()
	_item_menu.name = "ItemShopMenu"
	add_child(_item_menu)

	GameState.shop_item_sold.connect(_on_item_sold)
	if _job_active():
		_floor.set_pet(GameState.get_shop_pet())
	_layout_job_ui.call_deferred()


func _on_job_pet_assigned(_uid: String, _previous_uid: String) -> void:
	_floor.set_pet(GameState.get_shop_pet())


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
	if _hotbar != null:
		var bar := _hotbar.get_global_rect()
		_item_menu.position = Vector2(
			bar.position.x + (bar.size.x - _item_menu.size.x) * 0.5,
			bar.position.y - _item_menu.size.y - ITEM_MENU_GAP
		)
