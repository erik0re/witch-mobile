class_name UpgradesPanel
extends Control
## Shared shell for the hub upgrade menus opened from the up arrow: a dimmer
## that closes on tap, the home-menu branch frame, a title, and buy rows.
## Each row is a count line, an icon button, and a price caption. Subclasses
## add rows in _build_rows() and fill them in _refresh().

signal upgraded

const DIM_COLOR := Color(0.0, 0.0, 0.0, 0.5)
const CAPTION_FONT_SIZE := 16
const TITLE_FONT_SIZE := 22
const PRESSED_MODULATE := Color(0.72, 0.66, 0.5)
const UNAFFORDABLE_MODULATE := Color(0.45, 0.45, 0.45)


## One buy row. `affordable` is kept so the press tint can be restored.
class BuyRow:
	var box: VBoxContainer
	var count: Label
	var button: TextureButton
	var caption: Label
	var affordable := true


var _panel: PanelContainer
var _column: VBoxContainer
var _held: BuyRow


func _title() -> String:
	return "Upgrades"


func _build_rows() -> void:
	pass


func _refresh() -> void:
	pass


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
	_panel.name = "Frame"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	MiniGameTheme.apply_menu_frame(_panel, MiniGameTheme.MenuFrameKind.BRANCHES)

	var center := CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.add_child(center)

	_column = VBoxContainer.new()
	_column.name = "Column"
	_column.alignment = BoxContainer.ALIGNMENT_CENTER
	_column.add_theme_constant_override("separation", 12)
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_column)

	var title := make_label(TITLE_FONT_SIZE)
	title.name = "Title"
	title.text = _title()
	_column.add_child(title)

	_build_rows()
	get_viewport().size_changed.connect(_place)
	_place()


func is_open() -> bool:
	return visible


func open() -> void:
	visible = true
	_refresh()
	_place()


func close() -> void:
	visible = false


func make_label(font_size: int = CAPTION_FONT_SIZE) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ProfileMenuTheme.palette().text)
	return label


## Adds a row to the column. `buy` runs on press and returns false when the
## player can't pay.
func add_buy_row(id: StringName, icon: Texture2D, buy: Callable) -> BuyRow:
	var row := BuyRow.new()
	row.box = VBoxContainer.new()
	row.box.alignment = BoxContainer.ALIGNMENT_CENTER
	row.box.add_theme_constant_override("separation", 4)
	_column.add_child(row.box)
	row.count = make_label()
	row.box.add_child(row.count)
	row.button = Hotbar.make_icon_button(id, icon)
	row.button.button_down.connect(_on_row_down.bind(row))
	row.button.button_up.connect(_on_row_up)
	row.button.pressed.connect(_on_row_pressed.bind(buy))
	row.box.add_child(row.button)
	row.caption = make_label()
	row.box.add_child(row.caption)
	return row


## Shows `count_text`, and either "Full"/`blocked_text` or the price. A full
## row can't be pressed; an unaffordable one is greyed out.
func set_row(row: BuyRow, count_text: String, price: int, full: bool, blocked_text: String = "Full") -> void:
	row.count.text = count_text
	row.caption.text = blocked_text if full else "%dg" % price
	row.button.disabled = full
	row.affordable = full or GameState.gold >= GameState.buy_price(price)
	_tint(row)


func _tint(row: BuyRow) -> void:
	if _held == row:
		row.button.self_modulate = PRESSED_MODULATE
	else:
		row.button.self_modulate = Color.WHITE if row.affordable else UNAFFORDABLE_MODULATE


func _place() -> void:
	if _panel != null:
		MenuPanelLayout.place(_panel, get_viewport().get_visible_rect().size)


func _on_row_down(row: BuyRow) -> void:
	_held = row
	_tint(row)


func _on_row_up() -> void:
	_held = null
	_refresh()


func _on_row_pressed(buy: Callable) -> void:
	if not bool(buy.call()):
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
