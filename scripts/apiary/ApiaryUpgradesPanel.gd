class_name ApiaryUpgradesPanel
extends Control
## Apiary upgrades. The first row buys another hive, up to six. The second
## row buys a flower plot for a hive that doesn't have one yet.

signal upgraded

const DIM_COLOR := Color(0.0, 0.0, 0.0, 0.5)
const CAPTION_FONT_SIZE := 16
const TITLE_FONT_SIZE := 22
const PRESSED_MODULATE := Color(0.72, 0.66, 0.5)

var _panel: PanelContainer
var _hive_count: Label
var _hive_buy: TextureButton
var _hive_caption: Label
var _plot_count: Label
var _plot_buy: TextureButton
var _plot_caption: Label
var _held: TextureButton


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	var dim := ColorRect.new()
	dim.color = DIM_COLOR
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)

	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	MiniGameTheme.apply_menu_frame(_panel, MiniGameTheme.MenuFrameKind.BRANCHES)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.add_child(center)

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 10)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(column)

	var title := Label.new()
	title.text = "Apiary Upgrades"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	title.add_theme_color_override("font_color", ProfileMenuTheme.palette().text)
	column.add_child(title)

	_hive_count = _label()
	column.add_child(_hive_count)
	_hive_buy = Hotbar.make_icon_button(&"buy_hive", preload("res://assets/apiary/honey.png"))
	_hive_buy.button_down.connect(_on_down.bind(_hive_buy))
	_hive_buy.button_up.connect(_on_up)
	_hive_buy.pressed.connect(_on_buy_hive)
	column.add_child(_hive_buy)
	_hive_caption = _label()
	column.add_child(_hive_caption)

	_plot_count = _label()
	column.add_child(_plot_count)
	_plot_buy = Hotbar.make_icon_button(&"buy_apiary_plot", FarmCatalog.DRY_DIRT_TEX)
	_plot_buy.button_down.connect(_on_down.bind(_plot_buy))
	_plot_buy.button_up.connect(_on_up)
	_plot_buy.pressed.connect(_on_buy_plot)
	column.add_child(_plot_buy)
	_plot_caption = _label()
	column.add_child(_plot_caption)

	get_viewport().size_changed.connect(_place)
	GameState.apiary_upgrades_changed.connect(_refresh)
	_place()


func is_open() -> bool:
	return visible


func open() -> void:
	visible = true
	_refresh()
	_place()


func close() -> void:
	visible = false


func _label() -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", CAPTION_FONT_SIZE)
	label.add_theme_color_override("font_color", ProfileMenuTheme.palette().text)
	return label


func _place() -> void:
	if _panel == null:
		return
	MenuPanelLayout.place(_panel, get_viewport().get_visible_rect().size)


func _refresh() -> void:
	var hives := GameState.get_apiary_hive_count()
	var hives_full := hives >= ApiaryCatalog.MAX_HIVES
	_hive_count.text = "Hives %d / %d" % [hives, ApiaryCatalog.MAX_HIVES]
	_hive_caption.text = "Full" if hives_full else "%dg" % ApiaryCatalog.HIVE_PRICE
	var hive_pay := GameState.gold >= GameState.buy_price(ApiaryCatalog.HIVE_PRICE)
	_hive_buy.disabled = hives_full
	_modulate(_hive_buy, hives_full or hive_pay)

	var plots := GameState.get_apiary_plot_count()
	var plots_full := plots >= hives
	_plot_count.text = "Plots %d / %d" % [plots, hives]
	if plots_full and hives_full:
		_plot_caption.text = "Full"
	elif plots_full:
		_plot_caption.text = "One per hive"
	else:
		_plot_caption.text = "%dg" % ApiaryCatalog.PLOT_PRICE
	var plot_pay := GameState.gold >= GameState.buy_price(ApiaryCatalog.PLOT_PRICE)
	_plot_buy.disabled = plots_full
	_modulate(_plot_buy, plots_full or plot_pay)


func _modulate(button: TextureButton, affordable: bool) -> void:
	if _held == button:
		button.self_modulate = PRESSED_MODULATE
		return
	button.self_modulate = Color.WHITE if affordable else Color(0.45, 0.45, 0.45)


func _on_down(button: TextureButton) -> void:
	_held = button
	button.self_modulate = PRESSED_MODULATE


func _on_up() -> void:
	_held = null
	_refresh()


func _on_buy_hive() -> void:
	if GameState.get_apiary_hive_count() >= ApiaryCatalog.MAX_HIVES:
		return
	if not GameState.try_buy_apiary_hive():
		PickupPopup.spawn_text(self, "Not enough gold", size * 0.5)
		_refresh()
		return
	_refresh()
	upgraded.emit()


func _on_buy_plot() -> void:
	if GameState.get_apiary_plot_count() >= GameState.get_apiary_hive_count():
		return
	if not GameState.try_buy_apiary_plot():
		PickupPopup.spawn_text(self, "Not enough gold", size * 0.5)
		_refresh()
		return
	_refresh()
	upgraded.emit()


func _on_dim_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		close()
