class_name PlayerBagGrid
extends GridContainer

signal slot_pressed(slot_index: int, item_id: String, display_name: String, anchor_global_pos: Vector2)

const ROWS := 15
const COLS := 4
const SLOT_COUNT := ROWS * COLS
## Phone-friendly touch target (~60px).
const CELL_SIZE := 60

var _slot_buttons: Array[Button] = []
var _palette: MiniGameTheme.Palette
var _required_tag := ""


func _ready() -> void:
	columns = COLS
	add_theme_constant_override("h_separation", 8)
	add_theme_constant_override("v_separation", 8)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_slots()
	refresh()


func apply_theme_palette(p: MiniGameTheme.Palette) -> void:
	_palette = p
	for slot_button in _slot_buttons:
		_style_slot_button(slot_button, false)
		var quantity := slot_button.get_node("Quantity") as Label
		if quantity:
			quantity.add_theme_color_override("font_color", p.gold)
			quantity.add_theme_font_size_override("font_size", 13)


func set_required_tag(tag: String) -> void:
	_required_tag = tag
	refresh()


func clear_required_tag() -> void:
	set_required_tag("")


func get_required_tag() -> String:
	return _required_tag


func refresh() -> void:
	GameState.ensure_bag_initialized()
	for i in SLOT_COUNT:
		_update_slot(i)


func _build_slots() -> void:
	for i in SLOT_COUNT:
		var slot_button := Button.new()
		slot_button.custom_minimum_size = Vector2(CELL_SIZE, CELL_SIZE)
		slot_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_button.focus_mode = Control.FOCUS_NONE
		slot_button.pressed.connect(_on_slot_pressed.bind(i))
		slot_button.mouse_entered.connect(_on_slot_mouse_entered.bind(slot_button))
		slot_button.mouse_exited.connect(_on_slot_mouse_exited.bind(slot_button))

		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 8.0
		icon.offset_top = 6.0
		icon.offset_right = -8.0
		icon.offset_bottom = -14.0
		slot_button.add_child(icon)

		var quantity := Label.new()
		quantity.name = "Quantity"
		quantity.mouse_filter = Control.MOUSE_FILTER_IGNORE
		quantity.add_theme_font_size_override("font_size", 13)
		quantity.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		quantity.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		quantity.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		quantity.offset_left = 4.0
		quantity.offset_top = 28.0
		quantity.offset_right = -6.0
		quantity.offset_bottom = -4.0
		slot_button.add_child(quantity)

		add_child(slot_button)
		_slot_buttons.append(slot_button)


func _style_slot_button(button: Button, _hovered: bool) -> void:
	if _palette == null:
		return
	var normal := ProfileMenuTheme.inventory_slot_style(_palette, false)
	var hover := ProfileMenuTheme.inventory_slot_style(_palette, true)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("focus", normal)


func _on_slot_mouse_entered(slot_button: Button) -> void:
	_style_slot_button(slot_button, true)


func _on_slot_mouse_exited(slot_button: Button) -> void:
	_style_slot_button(slot_button, false)


func _slot_matches_filter(item_id: String) -> bool:
	if _required_tag.is_empty():
		return true
	if _required_tag == PetHatCatalog.TAG_HAT and PetHatCatalog.is_hat(item_id):
		return true
	return ItemCatalog.has_tag(item_id, _required_tag)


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
		slot_button.modulate = Color.WHITE
		slot_button.disabled = false
		return

	icon.texture = ItemCatalog.get_icon(item_id)
	quantity.text = str(amount) if amount > 1 else ""
	slot_button.tooltip_text = ""
	var allowed := _slot_matches_filter(item_id)
	slot_button.modulate = Color(1, 1, 1, 1) if allowed else Color(0.45, 0.45, 0.45, 0.85)
	slot_button.disabled = not allowed


func _on_slot_pressed(index: int) -> void:
	var slot := GameState.get_bag_slot(index)
	var item_id: String = slot.get("item_id", "")
	if item_id.is_empty() or int(slot.get("quantity", 0)) <= 0:
		return
	if not _slot_matches_filter(item_id):
		return
	var display_name: String = ItemCatalog.get_display_name(item_id)
	var slot_button := _slot_buttons[index]
	var icon := slot_button.get_node("Icon") as TextureRect
	var icon_rect := icon.get_global_rect()
	var anchor := icon_rect.position + Vector2(icon_rect.size.x, 0.0)
	slot_pressed.emit(index, item_id, display_name, anchor)
