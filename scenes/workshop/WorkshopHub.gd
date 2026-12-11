class_name WorkshopHub
extends PetJobHubBase
## Workshop screen: the pet shop's wood floor, the drying station along the top,
## a row of tincture tables under it, and a row of candle tables under those.
## Tapping a station opens its drop-up. Picking a pet makes it the crafter
## (GameState.start_workshop).

const FLOOR_TEX := preload("res://assets/cottage/pet_shop/floor.png")
const FLOOR_MARGIN_TOP := 120.0
const FLOOR_GAP_ABOVE_HOTBAR := 118.0
const MENU_GAP := 0.0

var _floor_art: TextureRect
var _floor: WorkshopFloor
var _menu: DryingMenu
var _tinctures: TinctureMenu
var _candles: CandleMenu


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
	_floor.station_pressed.connect(_open_drying_menu)
	_floor.tincture_pressed.connect(_open_tincture_menu)
	_floor.candle_pressed.connect(_open_candle_menu)
	_floor.items_changed.connect(_refresh_menu)

	_menu = DryingMenu.new()
	_menu.name = "DryingMenu"
	add_child(_menu)
	_tinctures = TinctureMenu.new()
	_tinctures.name = "TinctureMenu"
	add_child(_tinctures)
	_candles = CandleMenu.new()
	_candles.name = "CandleMenu"
	add_child(_candles)

	if _job_active():
		_floor.set_pet(GameState.get_workshop_pet())
	_layout_job_ui.call_deferred()


func _on_job_pet_assigned(_uid: String, _previous_uid: String) -> void:
	_floor.set_pet(GameState.get_workshop_pet())


func _open_drying_menu() -> void:
	_tinctures.set_open(false)
	_candles.set_open(false)
	_menu.set_open(true)


func _open_tincture_menu() -> void:
	_menu.set_open(false)
	_candles.set_open(false)
	_tinctures.set_open(true)


func _open_candle_menu() -> void:
	_menu.set_open(false)
	_tinctures.set_open(false)
	_candles.set_open(true)


func _refresh_menu() -> void:
	if _menu.is_open():
		_menu.refresh()
	if _tinctures.is_open():
		_tinctures.refresh()
	if _candles.is_open():
		_candles.refresh()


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
	if _hotbar != null:
		var bar := _hotbar.get_global_rect()
		_menu.position = Vector2(
			bar.position.x + (bar.size.x - _menu.size.x) * 0.5,
			bar.position.y - _menu.size.y - MENU_GAP
		)
		_tinctures.position = Vector2(
			bar.position.x + (bar.size.x - _tinctures.size.x) * 0.5,
			_menu.position.y - _tinctures.size.y
		)
		_candles.position = Vector2(
			bar.position.x + (bar.size.x - _candles.size.x) * 0.5,
			_tinctures.position.y - _candles.size.y
		)
