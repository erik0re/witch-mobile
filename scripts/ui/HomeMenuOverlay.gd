class_name HomeMenuOverlay
extends Control
## Dims the screen and shows the centered HomeMenu panel. Tapping the dim
## background closes it. The world keeps running underneath.
##
## Lives on the hotbar's CanvasLayer, before the Hotbar, so the hotbar draws on
## top. While open it raises that layer above the top bar so the dim covers it.
##
## Edit Hotbar resets `hotbar` to default and starts choosing: choosable buttons
## pulse, and tapping one adds it to the hotbar until the hotbar is full.

signal opened
signal closed
## Normal (non-choosing) press of a menu button other than Edit Hotbar.
signal button_pressed(id: StringName)
## A cell was tapped on the list page opened by menu button `list_id`.
signal list_cell_tapped(list_id: StringName, key: String)

const MENU_TEX := preload("res://assets/ui/home_menu.png")
const DIM_COLOR := Color(0.0, 0.0, 0.0, 0.5)
const OPEN_LAYER := 35
const GRID_COLUMNS := 3
## In menu art pixels: 1px frame, then 9px spacing around and between the 9px
## icons, which fills the 63px interior evenly across 3 columns.
const FRAME_ART_PX := 1
const GRID_SPACING_ART_PX := 9
## Pulse: modulate up to this brightness and back, each half taking PULSE_HALF_SEC.
const PULSE_BRIGHT := Color(1.8, 1.8, 1.8, 1.0)
const PULSE_HALF_SEC := 0.7
const CAPTION_FONT_SIZE := 16
## Cell lists sit between the top bar and the hotbar.
const LIST_MARGIN_TOP := 112.0
const LIST_MARGIN_BOTTOM := 92.0

var pixel_scale := 1
var hotbar: Hotbar

var _menu: TextureRect
## Menu button id -> the CellList page it opens in place of the menu.
var _lists: Dictionary = {}
var _closed_layer := 0
var _choosing := false
var _buttons: Dictionary = {}
var _pulses: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	var dim := ColorRect.new()
	dim.name = "Dimmer"
	dim.color = DIM_COLOR
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_gui_input)
	add_child(dim)

	var menu := TextureRect.new()
	menu.name = "HomeMenu"
	menu.texture = MENU_TEX
	menu.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	menu.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	menu.stretch_mode = TextureRect.STRETCH_SCALE
	## Taps on the panel itself must not reach the dimmer.
	menu.mouse_filter = Control.MOUSE_FILTER_STOP
	var menu_size := MENU_TEX.get_size() * pixel_scale
	menu.set_anchors_preset(Control.PRESET_CENTER)
	menu.offset_left = -menu_size.x * 0.5
	menu.offset_right = menu_size.x * 0.5
	menu.offset_top = -menu_size.y * 0.5
	menu.offset_bottom = menu_size.y * 0.5
	menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(menu)

	var grid := GridContainer.new()
	grid.name = "ButtonGrid"
	grid.columns = GRID_COLUMNS
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var spacing := GRID_SPACING_ART_PX * pixel_scale
	grid.add_theme_constant_override("h_separation", spacing)
	grid.add_theme_constant_override("v_separation", spacing)
	var inset := (FRAME_ART_PX + GRID_SPACING_ART_PX) * pixel_scale
	grid.position = Vector2(inset, inset)
	menu.add_child(grid)
	for entry in HomeButtonCatalog.BUTTONS:
		var id: StringName = entry["id"]
		var button := Hotbar.make_pixel_button(id, entry["tex"], pixel_scale)
		button.self_modulate = HomeButtonCatalog.tint_for(id)
		button.pressed.connect(_on_menu_button_pressed.bind(id))
		grid.add_child(button)
		_add_caption(button, HomeButtonCatalog.label_for(id))
		_buttons[id] = button
	_menu = menu

	_add_list(HomeButtonCatalog.INVENTORY, InventoryList.new(), "InventoryList")
	_add_list(HomeButtonCatalog.MY_PETS, PetList.new(), "PetList")


func _add_list(id: StringName, list: CellList, list_name: String) -> void:
	list.name = list_name
	list.pixel_scale = pixel_scale
	var list_half_w := list.cell_size().x * 0.5
	list.anchor_left = 0.5
	list.anchor_right = 0.5
	list.anchor_top = 0.0
	list.anchor_bottom = 1.0
	list.offset_left = -list_half_w
	list.offset_right = list_half_w
	list.offset_top = LIST_MARGIN_TOP
	list.offset_bottom = -LIST_MARGIN_BOTTOM
	list.visible = false
	list.cell_tapped.connect(func(key: String) -> void: list_cell_tapped.emit(id, key))
	add_child(list)
	_lists[id] = list


## Caption under a menu icon; overflows into the grid gap without affecting layout.
func _add_caption(button: TextureButton, text: String) -> void:
	if text.is_empty():
		return
	var caption := Label.new()
	caption.name = "Caption"
	caption.text = text
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ForestTopHud.style_cream_label(caption)
	caption.add_theme_font_size_override("font_size", CAPTION_FONT_SIZE)
	## The default 2px outline swallows the cream fill at this size.
	caption.add_theme_constant_override("outline_size", 1)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var gap := GRID_SPACING_ART_PX * pixel_scale
	var width := button.custom_minimum_size.x + gap
	caption.position = Vector2(-gap * 0.5, button.custom_minimum_size.y)
	caption.size = Vector2(width, gap)
	button.add_child(caption)


func is_open() -> bool:
	return visible


func has_list(id: StringName) -> bool:
	return _lists.has(id)


func is_showing_list(id: StringName) -> bool:
	var list := _lists.get(id) as CellList
	return is_open() and list != null and list.visible


## Swaps the menu panel for the list page `id` opens; the dim stays.
func open_list(id: StringName) -> void:
	var list := _lists.get(id) as CellList
	if list == null:
		return
	_hide_pages()
	list.refresh()
	list.visible = true
	_show()


func _hide_pages() -> void:
	_menu.visible = false
	for other in _lists.values():
		(other as CellList).visible = false


func is_choosing() -> bool:
	return _choosing


func start_choosing() -> void:
	if hotbar == null:
		return
	hotbar.reset_to_default()
	_choosing = true
	for id in _buttons:
		if HomeButtonCatalog.is_hotbar_choosable(id):
			_start_pulse(id)


func stop_choosing() -> void:
	_choosing = false
	for id in _pulses.keys():
		_stop_pulse(id)


func _on_menu_button_pressed(id: StringName) -> void:
	if id == HomeButtonCatalog.EDIT_HOTBAR:
		start_choosing()
		return
	if not _choosing:
		if has_list(id):
			open_list(id)
		else:
			button_pressed.emit(id)
		return
	if not _pulses.has(id):
		return
	if hotbar.add_button(id, HomeButtonCatalog.texture_for(id)) == null:
		return
	_stop_pulse(id)
	if hotbar.is_full():
		stop_choosing()


func _start_pulse(id: StringName) -> void:
	_stop_pulse(id)
	var button := _buttons[id] as TextureButton
	var tween := button.create_tween().set_loops()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(button, "modulate", PULSE_BRIGHT, PULSE_HALF_SEC)
	tween.tween_property(button, "modulate", Color.WHITE, PULSE_HALF_SEC)
	_pulses[id] = tween


func _stop_pulse(id: StringName) -> void:
	var tween := _pulses.get(id) as Tween
	if tween != null:
		tween.kill()
	_pulses.erase(id)
	var button := _buttons.get(id) as TextureButton
	if button != null:
		button.modulate = Color.WHITE


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func open() -> void:
	_hide_pages()
	_menu.visible = true
	_show()


func _show() -> void:
	if is_open():
		return
	var canvas := get_parent() as CanvasLayer
	if canvas != null:
		_closed_layer = canvas.layer
		canvas.layer = OPEN_LAYER
	visible = true
	opened.emit()


func close() -> void:
	if not is_open():
		return
	visible = false
	var canvas := get_parent() as CanvasLayer
	if canvas != null:
		canvas.layer = _closed_layer
	closed.emit()


func _on_dim_gui_input(event: InputEvent) -> void:
	var tapped := (
		(event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
		or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed)
	)
	if tapped:
		accept_event()
		close()
