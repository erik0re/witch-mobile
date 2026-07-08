class_name PlayerBagGrid
extends GridContainer

signal slot_pressed(slot_index: int, item_id: String, display_name: String, anchor_global_pos: Vector2)

const ROWS := 10
const COLS := 6
const SLOT_COUNT := ROWS * COLS
const CELL_SIZE := 44

var _slot_buttons: Array[Button] = []


func _ready() -> void:
	columns = COLS
	add_theme_constant_override("h_separation", 4)
	add_theme_constant_override("v_separation", 4)
	_build_slots()
	refresh()


func refresh() -> void:
	GameState.ensure_bag_initialized()
	for i in SLOT_COUNT:
		_update_slot(i)


func _build_slots() -> void:
	for i in SLOT_COUNT:
		var slot_button := Button.new()
		slot_button.custom_minimum_size = Vector2(CELL_SIZE, CELL_SIZE)
		slot_button.focus_mode = Control.FOCUS_NONE
		slot_button.pressed.connect(_on_slot_pressed.bind(i))

		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.custom_minimum_size = Vector2(30, 30)
		icon.size = Vector2(30, 30)
		icon.position = Vector2(7, 4)
		slot_button.add_child(icon)

		var quantity := Label.new()
		quantity.name = "Quantity"
		quantity.mouse_filter = Control.MOUSE_FILTER_IGNORE
		quantity.add_theme_font_size_override("font_size", 11)
		quantity.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		quantity.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		quantity.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		quantity.offset_left = 2.0
		quantity.offset_top = 18.0
		quantity.offset_right = -3.0
		quantity.offset_bottom = -2.0
		slot_button.add_child(quantity)

		add_child(slot_button)
		_slot_buttons.append(slot_button)


func _update_slot(index: int) -> void:
	var slot_button := _slot_buttons[index]
	var icon := slot_button.get_node("Icon") as TextureRect
	var quantity := slot_button.get_node("Quantity") as Label
	var slot := GameState.get_bag_slot(index)
	var item_id: String = slot.get("item_id", "")
	var amount: int = int(slot.get("quantity", 0))

	if item_id.is_empty() or amount <= 0:
		icon.texture = null
		quantity.text = ""
		slot_button.tooltip_text = ""
		return

	icon.texture = ItemCatalog.get_icon(item_id)
	quantity.text = str(amount) if amount > 1 else ""
	slot_button.tooltip_text = ""


func _on_slot_pressed(index: int) -> void:
	var slot := GameState.get_bag_slot(index)
	var item_id: String = slot.get("item_id", "")
	if item_id.is_empty() or int(slot.get("quantity", 0)) <= 0:
		return
	var display_name: String = ItemCatalog.get_display_name(item_id)
	var slot_button := _slot_buttons[index]
	var icon := slot_button.get_node("Icon") as TextureRect
	var icon_rect := icon.get_global_rect()
	var anchor := icon_rect.position + Vector2(icon_rect.size.x, 0.0)
	slot_pressed.emit(index, item_id, display_name, anchor)
