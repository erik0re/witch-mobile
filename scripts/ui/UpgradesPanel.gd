class_name UpgradesPanel
extends Control
## Shared shell for the hub upgrade menus opened from Upgrades: a dimmer
## that closes on tap, the home-menu branch frame, a title, and a list of buy
## cells. Each cell is an inventory_cell (picture, name, price, owned count)
## with a Buy button beside it. Subclasses add cells in _build_rows() and fill
## them in _refresh().

signal upgraded

const DIM_COLOR := HomeMenuOverlay.DIM_COLOR
const CAPTION_FONT_SIZE := 16
const TITLE_FONT_SIZE := 22
const BUY_FONT_SIZE := 18
const CELL_SCALE := 3
const BUY_SIZE := Vector2(72.0, 52.0)
const ROW_GAP := 8
const LIST_TOP_MARGIN := 24
const UNAFFORDABLE_MODULATE := Color(0.6, 0.6, 0.6)
const FLASH_MODULATE := Color(1.6, 1.5, 1.1)


## One buy cell. `box` holds the cell and its button (hide it to hide the row).
class BuyRow:
	var box: HBoxContainer
	var cell: TextureRect
	var name_label: Label
	var price_label: Label
	var owned_label: Label
	var button: Button


var _panel: PanelContainer
var _column: VBoxContainer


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

	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_top", LIST_TOP_MARGIN)
	_panel.add_child(margin)

	var outer := VBoxContainer.new()
	outer.name = "Outer"
	outer.alignment = BoxContainer.ALIGNMENT_BEGIN
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", ROW_GAP)
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(outer)

	var title := make_label(TITLE_FONT_SIZE)
	title.name = "Title"
	title.text = _title()
	outer.add_child(title)
	outer.add_child(HSeparator.new())

	var scroll := DragScrollContainer.new()
	scroll.name = "Scroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	outer.add_child(scroll)

	_column = VBoxContainer.new()
	_column.name = "Column"
	_column.alignment = BoxContainer.ALIGNMENT_BEGIN
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_theme_constant_override("separation", ROW_GAP)
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(_column)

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


## Adds a cell to the list. `buy` runs when Buy is pressed and returns false
## when the player can't pay.
func add_buy_row(id: StringName, icon: Texture2D, item_name: String, buy: Callable) -> BuyRow:
	var row := BuyRow.new()
	row.box = HBoxContainer.new()
	row.box.name = "%sRow" % String(id).to_pascal_case()
	row.box.alignment = BoxContainer.ALIGNMENT_CENTER
	row.box.add_theme_constant_override("separation", 6)
	row.box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(row.box)

	row.cell = CellList.make_cell(icon, item_name, "", CELL_SCALE, "")
	row.cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.box.add_child(row.cell)
	row.name_label = row.cell.get_node("Name") as Label
	row.price_label = row.cell.get_node("Detail") as Label
	row.owned_label = row.cell.get_node("Line3") as Label

	row.button = Button.new()
	row.button.name = "BuyButton"
	row.button.text = "Buy"
	row.button.focus_mode = Control.FOCUS_NONE
	row.button.custom_minimum_size = BUY_SIZE
	row.button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	MiniGameTheme.style_wood_button(row.button, MiniGameTheme.map_palette())
	row.button.add_theme_font_size_override("font_size", BUY_FONT_SIZE)
	row.button.pressed.connect(_on_buy_pressed.bind(row, buy))
	row.box.add_child(row.button)
	return row


## Shows `owned_text`, and either "Full"/`blocked_text` or the price. A full
## cell's button is disabled; an unaffordable one is greyed but still says why
## when pressed.
## Fills a pet-slot row. The slot stays locked until its renown, then Buy
## spends RenownUnlocks.PET_SLOT_PRICE. Slot 3 waits until slot 2 is owned.
func set_pet_slot_row(row: BuyRow, job: String, slot: int, job_level: int) -> void:
	var need := RenownUnlocks.job_slot_renown(slot, job_level)
	if GameState.job_slot_owned_count(job) >= slot:
		row.owned_label.text = "Owned"
		row.price_label.text = ""
		row.button.text = "Owned"
		row.button.disabled = true
		row.button.self_modulate = Color.WHITE
		return
	if GameState.job_slot_unlocked_count(job) < slot:
		row.owned_label.text = "Locked"
		row.price_label.text = "Renown %d" % need
		row.button.text = "Locked"
		row.button.disabled = true
		row.button.self_modulate = Color.WHITE
		return
	if not GameState.job_slot_can_buy(job, slot):
		row.owned_label.text = "Locked"
		row.price_label.text = "Buy the second pet first"
		row.button.text = "Buy"
		row.button.disabled = true
		row.button.self_modulate = Color.WHITE
		return
	set_row(row, "Ready", RenownUnlocks.PET_SLOT_PRICE, false)
	row.button.text = "Buy"


func set_row(row: BuyRow, owned_text: String, price: int, full: bool, blocked_text: String = "Full") -> void:
	row.owned_label.text = owned_text
	row.price_label.text = blocked_text if full else "%dg" % price
	row.button.disabled = full
	var affordable := full or GameState.gold >= GameState.buy_price(price)
	row.button.self_modulate = Color.WHITE if affordable else UNAFFORDABLE_MODULATE


func _place() -> void:
	if _panel != null:
		MenuPanelLayout.place(_panel, get_viewport().get_visible_rect().size)


func _on_buy_pressed(row: BuyRow, buy: Callable) -> void:
	if row != null and DragScrollContainer.blocks_click(row.button):
		return
	if not bool(buy.call()):
		_play_denied(row)
		PickupPopup.spawn_text(row.cell, "Not enough gold", row.cell.size * 0.5)
		_refresh()
		return
	_play_bought(row)
	_refresh()
	upgraded.emit()


## Buy squishes and pops back while the cell flashes.
func _play_bought(row: BuyRow) -> void:
	var button := row.button
	button.pivot_offset = button.size * 0.5
	var pop := button.create_tween()
	pop.tween_property(button, "scale", Vector2(0.82, 0.82), 0.06)
	pop.tween_property(button, "scale", Vector2(1.15, 1.15), 0.1)
	pop.tween_property(button, "scale", Vector2.ONE, 0.1)
	row.cell.modulate = FLASH_MODULATE
	row.cell.create_tween().tween_property(row.cell, "modulate", Color.WHITE, 0.35)


## Buy wobbles side to side.
func _play_denied(row: BuyRow) -> void:
	var button := row.button
	button.pivot_offset = button.size * 0.5
	var wobble := button.create_tween()
	for angle in [-0.12, 0.12, -0.08, 0.08, 0.0]:
		wobble.tween_property(button, "rotation", angle, 0.05)


func _on_dim_input(event: InputEvent) -> void:
	var tap := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap = true
	elif event is InputEventScreenTouch and event.pressed:
		tap = true
	if tap:
		accept_event()
		close()
