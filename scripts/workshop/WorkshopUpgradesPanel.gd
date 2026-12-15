class_name WorkshopUpgradesPanel
extends Control
## Workshop upgrades. Each unlocked station has a button that buys one more
## table of that kind for TABLE_PRICE, until the shared grid has no open cells.

signal table_bought

const DIM_COLOR := Color(0.0, 0.0, 0.0, 0.5)
const CAPTION_FONT_SIZE := 16
const TITLE_FONT_SIZE := 22
const PRESSED_MODULATE := Color(0.72, 0.66, 0.5)
const KINDS: Array[String] = ["dry", "tincture", "candle", "jar"]
const NAMES: Array[String] = ["Drying", "Tinctures", "Candles", "Jars"]

var _panel: PanelContainer
var _spots: Label
var _rows: Array[Control] = []
var _counts: Array[Label] = []
var _buys: Array[TextureButton] = []
var _captions: Array[Label] = []
var _held := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	var dim := ColorRect.new()
	dim.name = "Dimmer"
	dim.color = DIM_COLOR
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)

	_panel = PanelContainer.new()
	_panel.name = "WorkshopUpgrades"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	MiniGameTheme.apply_menu_frame(_panel, MiniGameTheme.MenuFrameKind.BRANCHES)

	var center := CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.add_child(center)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 12)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(column)

	var title := Label.new()
	title.text = "Workshop Upgrades"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	title.add_theme_color_override("font_color", ProfileMenuTheme.palette().text)
	column.add_child(title)

	_spots = Label.new()
	_spots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spots.add_theme_font_size_override("font_size", CAPTION_FONT_SIZE)
	_spots.add_theme_color_override("font_color", ProfileMenuTheme.palette().text)
	column.add_child(_spots)

	var table_tex := preload("res://assets/cottage/pet_shop/table.png")
	for i in KINDS.size():
		var row := VBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 4)
		column.add_child(row)
		_rows.append(row)
		var count := Label.new()
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count.add_theme_font_size_override("font_size", CAPTION_FONT_SIZE)
		count.add_theme_color_override("font_color", ProfileMenuTheme.palette().text)
		row.add_child(count)
		_counts.append(count)
		var buy := Hotbar.make_icon_button(StringName("buy_%s" % KINDS[i]), table_tex)
		buy.button_down.connect(_on_buy_down.bind(i))
		buy.button_up.connect(_on_buy_up)
		buy.pressed.connect(_on_buy_pressed.bind(KINDS[i]))
		row.add_child(buy)
		_buys.append(buy)
		var caption := Label.new()
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.add_theme_font_size_override("font_size", CAPTION_FONT_SIZE)
		caption.add_theme_color_override("font_color", ProfileMenuTheme.palette().text)
		row.add_child(caption)
		_captions.append(caption)

	get_viewport().size_changed.connect(_place)
	GameState.workshop_tables_changed.connect(_refresh)
	GameState.renown_changed.connect(_refresh)
	_place()


func is_open() -> bool:
	return visible


func open() -> void:
	visible = true
	_refresh()
	_place()


func close() -> void:
	visible = false


func _place() -> void:
	if _panel == null:
		return
	MenuPanelLayout.place(_panel, get_viewport().get_visible_rect().size)


func _refresh() -> void:
	if _spots == null:
		return
	var open_cells := GameState.workshop_open_cells()
	_spots.text = "Open spots %d / %d" % [open_cells, WorkshopCatalog.GRID_COUNT]
	var full := open_cells <= 0
	for i in KINDS.size():
		var unlocked := GameState.workshop_station_unlocked(KINDS[i])
		_rows[i].visible = unlocked
		if not unlocked:
			continue
		var owned := GameState.get_workshop_table_count(KINDS[i])
		_counts[i].text = "%s %d" % [NAMES[i], owned]
		_captions[i].text = "Full" if full else "%dg" % WorkshopCatalog.TABLE_PRICE
		var can_pay := GameState.gold >= GameState.buy_price(WorkshopCatalog.TABLE_PRICE)
		_buys[i].disabled = full
		_apply_modulate(i, full or can_pay)


func _apply_modulate(index: int, affordable: bool) -> void:
	if _held == index:
		_buys[index].self_modulate = PRESSED_MODULATE
		return
	_buys[index].self_modulate = Color.WHITE if affordable else Color(0.45, 0.45, 0.45)


func _on_buy_down(index: int) -> void:
	_held = index
	_buys[index].self_modulate = PRESSED_MODULATE


func _on_buy_up() -> void:
	_held = -1
	_refresh()


func _on_buy_pressed(kind: String) -> void:
	if GameState.workshop_open_cells() <= 0:
		return
	if not GameState.try_buy_workshop_table(kind):
		PickupPopup.spawn_text(self, "Not enough gold", size * 0.5)
		_refresh()
		return
	_refresh()
	table_bought.emit()


func _on_dim_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		close()
