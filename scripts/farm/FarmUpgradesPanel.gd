class_name FarmUpgradesPanel
extends Control
## Farm upgrades, opened from the up arrow. Same dim and branch frame as the
## home menu. The one button buys the next plot.

signal plot_bought

const DIM_COLOR := Color(0.0, 0.0, 0.0, 0.5)
const CAPTION_FONT_SIZE := 16
const TITLE_FONT_SIZE := 22
const PRESSED_MODULATE := Color(0.72, 0.66, 0.5)

var _panel: PanelContainer
var _count_label: Label
var _buy: TextureButton
var _caption: Label
var _buy_held := false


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
	_panel.name = "FarmUpgrades"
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
	column.add_theme_constant_override("separation", 16)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(column)

	var title := Label.new()
	title.text = "Farm Upgrades"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	title.add_theme_color_override("font_color", ProfileMenuTheme.palette().text)
	column.add_child(title)

	_count_label = Label.new()
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.add_theme_font_size_override("font_size", CAPTION_FONT_SIZE)
	_count_label.add_theme_color_override("font_color", ProfileMenuTheme.palette().text)
	column.add_child(_count_label)

	_buy = Hotbar.make_icon_button(&"buy_plot", FarmCatalog.DRY_DIRT_TEX)
	_buy.button_down.connect(_on_buy_down)
	_buy.button_up.connect(_on_buy_up)
	_buy.pressed.connect(_on_buy_pressed)
	column.add_child(_buy)
	_caption = Label.new()
	_caption.name = "Caption"
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", CAPTION_FONT_SIZE)
	_caption.add_theme_color_override("font_color", ProfileMenuTheme.palette().text)
	column.add_child(_caption)

	get_viewport().size_changed.connect(_place)
	GameState.farm_plots_changed.connect(_refresh)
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
	var owned := GameState.get_farm_plot_count()
	var full := owned >= FarmCatalog.PLOT_COUNT
	_count_label.text = "Plots %d / %d" % [owned, FarmCatalog.PLOT_COUNT]
	_caption.text = "Full" if full else "%dg" % FarmCatalog.PLOT_PRICE
	var can_pay := GameState.gold >= GameState.buy_price(FarmCatalog.PLOT_PRICE)
	_buy.disabled = full
	_apply_buy_modulate(full or can_pay)


func _apply_buy_modulate(affordable: bool) -> void:
	if _buy_held:
		_buy.self_modulate = PRESSED_MODULATE
		return
	_buy.self_modulate = Color.WHITE if affordable else Color(0.45, 0.45, 0.45)


func _on_buy_down() -> void:
	_buy_held = true
	_buy.self_modulate = PRESSED_MODULATE


func _on_buy_up() -> void:
	_buy_held = false
	_refresh()


func _on_buy_pressed() -> void:
	if GameState.get_farm_plot_count() >= FarmCatalog.PLOT_COUNT:
		return
	if not GameState.try_buy_farm_plot():
		PickupPopup.spawn_text(self, "Not enough gold", size * 0.5)
		_refresh()
		return
	_refresh()
	plot_bought.emit()


func _on_dim_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		close()
