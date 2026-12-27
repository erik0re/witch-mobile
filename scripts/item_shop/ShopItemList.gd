class_name ShopItemList
extends InventoryList
## Sellable items for one shop table, in the same paper menu as a workshop
## ingredient list. The top cell stays put and holds Filter by and Sort by.
## Every item this renown can sell is listed, even ones the bag has none of.
## Cells show the name, how many the bag holds, and the sale price.

const LIST_ID := &"shop_items"
## Key of the top row that empties the table.
const CLEAR_KEY := "__clear__"
const INK := Color(0.22, 0.16, 0.08)
const PAPER := Color(0.96, 0.91, 0.78)
const CELL_H := 56.0

## Set before opening: the table already has an item, so offer Clear.
var show_clear := false


func _ready() -> void:
	super._ready()
	_mount_table_menu()


func _source_quantities() -> Dictionary:
	var totals := {}
	for item_id in ItemShopCatalog.sellable_ids(GameState.get_renown_level()):
		totals[item_id] = GameState.count_item(item_id)
	return totals


func _source_keeps_name_order() -> bool:
	return true


func _has_sort() -> bool:
	return true


func _has_owned_filter() -> bool:
	return true


func _price_of(item_id: String) -> int:
	return ItemShopCatalog.price_for(item_id)


func _item_row_height() -> float:
	return CELL_H


func _add_leading_cells() -> void:
	if show_clear:
		_add_cell(CLEAR_KEY, null, "Clear table", "Take the item off")


func _add_item_cell(item_id: String, quantity: int) -> void:
	_add_cell(
		item_id,
		ItemCatalog.get_icon(item_id),
		ItemCatalog.get_display_name(item_id),
		"x%d   %dg" % [quantity, _price_of(item_id)]
	)


func _empty_message() -> String:
	if _filter.is_empty() and not _owned_only:
		return "Nothing to sell yet"
	return "Nothing matches"


## Same paper panel as the shop table menu. Filter by and Sort by stay in the top cell.
func _mount_table_menu() -> void:
	var host := get_parent() as Control
	var hub := host.get_parent() if host != null else null
	if host == null or hub == null or host.name == "ShopItemMenu":
		return
	var panel := Panel.new()
	panel.name = "ShopItemMenu"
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
	var filter := host.get_node_or_null("FilterButton") as Control
	var top_cell := Panel.new()
	top_cell.name = "TopCell"
	top_cell.custom_minimum_size = Vector2(0, 112)
	top_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_cell.mouse_filter = Control.MOUSE_FILTER_STOP
	top_cell.add_theme_stylebox_override("panel", _cell_style())
	host.add_child(top_cell)
	host.move_child(top_cell, 0)
	var column := VBoxContainer.new()
	column.name = "TopControls"
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 8
	column.offset_top = 8
	column.offset_right = -8
	column.offset_bottom = -8
	column.add_theme_constant_override("separation", 6)
	top_cell.add_child(column)
	if top != null:
		host.remove_child(top)
		column.add_child(top)
	if filter != null:
		host.remove_child(filter)
		column.add_child(filter)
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


## Filter and sort open above the paper menu.
func _open_dropdown(anchor: Button, options: Array[Dictionary]) -> void:
	super._open_dropdown(anchor, options)
	if _dropdown != null:
		_dropdown.z_index = 24
