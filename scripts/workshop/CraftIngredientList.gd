class_name CraftIngredientList
extends InventoryList
## Bag items that can go in one workshop square.
## Sort by A to Z, Quantity, or Price. No filter button.

var slot_type := ""
## Specific item this square wants. Empty when any item of the type fits.
var slot_want := ""
## Items already chosen in another square of the same kind.
var slot_exclude: Array[String] = []


func _ready() -> void:
	super._ready()
	_mount_table_menu()


func _source_quantities() -> Dictionary:
	var totals := {}
	var bag := super._source_quantities()
	var slot := {"type": slot_type, "want": slot_want}
	for item_id in bag:
		if str(item_id) in slot_exclude:
			continue
		if WorkshopRecipes.item_fits_slot(str(item_id), slot):
			totals[item_id] = bag[item_id]
	return totals


func _has_sort() -> bool:
	return true


func _empty_message() -> String:
	if not slot_want.is_empty() and not WorkshopRecipes.want_accepts_type(slot_want):
		return "None of that item in the bag"
	return "Nothing of this type in the bag"


func _item_row_height() -> float:
	return CELL_H


func _add_leading_cells() -> void:
	_add_cell("__clear__", null, "Clear square", "Take this ingredient off")


## Same paper panel as the table menu. The sort cell stays put while ingredients scroll.
func _mount_table_menu() -> void:
	var host := get_parent() as Control
	var hub := host.get_parent() if host != null else null
	if host == null or hub == null or host.name == "IngredientMenu":
		return
	var panel := Panel.new()
	panel.name = "IngredientMenu"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.clip_contents = true
	panel.add_theme_stylebox_override("panel", _menu_style())
	var index := host.get_index()
	hub.remove_child(host)
	hub.add_child(panel)
	hub.move_child(panel, index)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.offset_left = 8
	host.offset_top = 8
	host.offset_right = -8
	host.offset_bottom = -8
	panel.add_child(host)
	## The list starts hidden, so the pinned host is hidden too. The paper
	## menu is what opens and closes; the host inside it stays shown.
	host.visible = true
	panel.visible = visible
	_host = panel
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var top := host.get_node_or_null("TopRow") as Control
	if top != null:
		host.remove_child(top)
		var sort_cell := Panel.new()
		sort_cell.name = "SortCell"
		sort_cell.custom_minimum_size = Vector2(0, 64)
		sort_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sort_cell.mouse_filter = Control.MOUSE_FILTER_STOP
		sort_cell.add_theme_stylebox_override("panel", _cell_style())
		host.add_child(sort_cell)
		host.move_child(sort_cell, 0)
		top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		top.offset_left = 8
		top.offset_top = 8
		top.offset_right = -8
		top.offset_bottom = -8
		sort_cell.add_child(top)
	_column.add_theme_constant_override("separation", 6)


func _add_cell(key: String, icon_tex: Texture2D, name_text: String, detail_text: String, _third_text: Variant = null) -> Control:
	var cell := Panel.new()
	cell.name = "Cell_%s" % key
	cell.set_meta("key", key)
	cell.custom_minimum_size = Vector2(0, CELL_H)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	cell.add_theme_stylebox_override("panel", _cell_style())
	var icon := TextureRect.new()
	icon.texture = icon_tex
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = Vector2(8, 8)
	icon.size = Vector2(40, 40)
	cell.add_child(icon)
	var name_label := Label.new()
	name_label.text = name_text
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.position = Vector2(56, 6)
	name_label.size = Vector2(220, 24)
	name_label.anchor_right = 1.0
	name_label.offset_right = -8
	name_label.add_theme_font_size_override("font_size", 16)
	name_label.add_theme_color_override("font_color", INK)
	cell.add_child(name_label)
	var detail := Label.new()
	detail.text = detail_text
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.position = Vector2(56, 28)
	detail.size = Vector2(220, 22)
	detail.anchor_right = 1.0
	detail.offset_right = -8
	detail.add_theme_font_size_override("font_size", 16)
	detail.add_theme_color_override("font_color", INK)
	cell.add_child(detail)
	_column.add_child(cell)
	_seat_cell(cell)
	return cell


func _add_empty_message(text: String) -> void:
	var empty := Label.new()
	empty.name = "Empty"
	empty.text = text
	empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty.add_theme_font_size_override("font_size", 16)
	empty.add_theme_color_override("font_color", INK)
	_column.add_child(empty)


func _menu_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = INK
	style.set_border_width_all(4)
	style.set_corner_radius_all(6)
	return style


func _cell_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = INK
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	return style


func _sync_host_visible() -> void:
	var host := get_parent() as Control
	if host != null and host.name == "InventoryHost":
		host.visible = true
	super._sync_host_visible()


## Sort by opens above the paper menu.
func _open_dropdown(anchor: Button, options: Array[Dictionary]) -> void:
	super._open_dropdown(anchor, options)
	if _dropdown != null:
		_dropdown.z_index = 24
