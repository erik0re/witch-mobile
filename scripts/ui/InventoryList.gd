class_name InventoryList
extends CellList
## One cell per item (bag stacks summed): item icon, name, and total quantity.
## A Filter by button stays pinned above the list and drops down item categories.
## Subclasses can list other items (the shop's sellable items) and turn on a
## Sort by button and an "only items I have" filter option.

const FILTER_IDS: Array[String] = ["", "plants", "dried", "tinctures", "candles", "jars", "baths", "smudges", "oils", "poultice", "runes", "pancakes", "breads", "cakes", "jewelry", "animal", "decor"]
const FILTER_LABELS: Array[String] = [
	"All", "Plants", "Dried plants", "Dyes", "Candles", "Spell jars", "Bath bombs", "Incense", "Oils", "Poultice", "Rune sets", "Pancakes", "Breads", "Cakes", "Jewelry", "Animal products", "Decor",
]
const FILTER_BUTTON_TEXT := "Filter by"
const OWNED_ONLY_LABEL := "Only items I have"

enum Sort { NAME, QUANTITY, PRICE }
const SORT_LABELS: Array[String] = ["A to Z", "Quantity", "Price"]
const SORT_BUTTON_TEXT := "Sort by"
const INK := Color(0.22, 0.16, 0.08)
const PAPER := Color(0.96, 0.91, 0.78)
const CELL_H := 56.0
## Home inventory uses the shop item list's paper menu. Shop and workshop lists
## mount their own menus, so this stays off unless the home menu turns it on.
var paper_menu := false

## Place buttons on decor rows. Home turns this on; other screens leave it off.
signal place_requested(item_id: String)

## Filter by stays on the bag. A type picker turns it off and keeps Sort by.
var show_filter := true
var place_enabled := false:
	set(value):
		place_enabled = value
		if is_inside_tree():
			refresh()
## Tutorial: this item's row comes first whatever the filters say, with a Place
## button once `pinned_place` is on.
var pinned_item := ""
var pinned_place := false
var _filter := ""
## Category the list is held to with Filter by hidden ("" = free), and the
## filter to go back to when it's lifted.
var _locked_filter := ""
var _filter_before_lock := ""
var _owned_only := false
var _sort := Sort.NAME
## Cell builds stop after this many microseconds so a long list cannot hitch a frame.
const REFRESH_BUDGET_USEC := 4000
## Lists longer than this keep only the rows near the visible area.
const VIRTUAL_AFTER := 32
const VIRTUAL_BUFFER := 8
var _refresh_pending := false
var _refresh_items: Array[Dictionary] = []
var _refresh_index := 0
var _refresh_pinned := false
var _refresh_scroll := -1
var _virtual := false
var _top_pad: Control
var _bot_pad: Control
var _win_start := 0
var _win_end := 0
var _virt_scroll := -1
var _virt_view := -1.0
var _filter_button: Button
var _sort_button: Button
var _dropdown: Control
var _host: Control


func _ready() -> void:
	super._ready()
	if not GameState.bag_changed.is_connected(_on_bag_changed):
		GameState.bag_changed.connect(_on_bag_changed)
	_pin_header()
	if paper_menu:
		_mount_paper_menu()
	visibility_changed.connect(_sync_host_visible)
	set_process(true)


## Plants, dried plants, tinctures, candles, spell jars, bath bombs, jewelry, animal products
## (honey, wax, and eggs), or decor. Anything else (seeds, stones, hats) is "".
static func category_of(item_id: String) -> String:
	if DecorCatalog.is_inventory_decor(item_id):
		return "decor"
	if WorkshopCatalog.is_plant(item_id):
		return "plants"
	if WorkshopCatalog.is_dried(item_id):
		return "dried"
	if WorkshopCatalog.is_tincture(item_id) or DyeCatalog.is_dye(item_id):
		return "tinctures"
	if not WorkshopCatalog.color_from_candle(item_id).is_empty():
		return "candles"
	if WorkshopCatalog.is_jar(item_id):
		return "jars"
	if BathCatalog.is_bath(item_id):
		return "baths"
	if SmudgeCatalog.is_smudge(item_id):
		return "smudges"
	if OilCatalog.is_oil(item_id):
		return "oils"
	if PoulticeCatalog.is_poultice(item_id):
		return "poultice"
	if RuneCatalog.is_rune(item_id):
		return "runes"
	if OvenCatalog.is_pancake(item_id):
		return "pancakes"
	if OvenCatalog.is_bread(item_id):
		return "breads"
	if OvenCatalog.is_cake(item_id):
		return "cakes"
	if JewelryCatalog.is_jewelry(item_id):
		return "jewelry"
	if item_id in [RanchCatalog.HONEY_ID, RanchCatalog.EGG_ID, RanchCatalog.MILK_ID, WorkshopCatalog.WAX_ID] or RanchCatalog.is_flavored_honey(item_id):
		return "animal"
	return ""


## --- Hooks ----------------------------------------------------------------------


## item_id -> quantity for every item the list can show. Default: the bag.
func _source_quantities() -> Dictionary:
	GameState.ensure_bag_initialized()
	var totals := {}
	for slot in GameState.bag_slots:
		var item_id := str(slot.get("item_id", ""))
		var quantity := int(slot.get("quantity", 0))
		if item_id.is_empty() or quantity <= 0:
			continue
		totals[item_id] = int(totals.get(item_id, 0)) + quantity
	return totals


func _has_sort() -> bool:
	return true


## Adds "Only items I have" to the filter list (pointless for the bag itself).
func _has_owned_filter() -> bool:
	return false


## Value used by Sort by Price.
func _price_of(item_id: String) -> int:
	var item := ItemCatalog.get_item(item_id)
	return item.sale_cost if item != null else 0


## Rows above the items (the shop's Clear row).
func _add_leading_cells() -> void:
	pass


func _add_cell(key: String, icon_tex: Texture2D, name_text: String, detail_text: String, third_text: Variant = null) -> Control:
	if not paper_menu:
		var plain_cell := super._add_cell(key, icon_tex, name_text, detail_text, third_text)
		_seat_cell(plain_cell)
		return plain_cell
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
	name_label.name = "Name"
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
	detail.name = "Detail"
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


## Height of one item row, used to size the scroll range of a long list.
func _item_row_height() -> float:
	if paper_menu:
		return CELL_H
	return cell_size().y


func _seat_cell(cell: Control) -> void:
	if cell == null or not _virtual or _bot_pad == null:
		return
	if _bot_pad.get_parent() != _column:
		return
	_column.move_child(cell, _bot_pad.get_index())


func _add_item_cell(item_id: String, quantity: int) -> void:
	var cell := _add_cell(
		item_id,
		ItemCatalog.get_icon(item_id),
		ItemCatalog.get_display_name(item_id),
		"x%d" % quantity
	)
	if item_id == pinned_item:
		if pinned_place:
			_add_place_button(item_id)
	elif place_enabled and _filter == "decor" and DecorCatalog.is_outdoor_placeable(item_id):
		_add_place_button(item_id)
	if cell != null and _refresh_index > 0:
		cell.set_meta("row", _refresh_index - 1)


func _empty_message() -> String:
	if _filter.is_empty():
		return "Your inventory is empty"
	for slot in GameState.bag_slots:
		var item_id := str(slot.get("item_id", ""))
		if not item_id.is_empty() and int(slot.get("quantity", 0)) > 0:
			return "Nothing in this category"
	return "Your inventory is empty"


## --- List -----------------------------------------------------------------------


func refresh() -> void:
	var keep_scroll := _refresh_scroll
	_clear()
	_virtual = false
	_top_pad = null
	_bot_pad = null
	_win_start = 0
	_win_end = 0
	_virt_scroll = -1
	_virt_view = -1.0
	_add_leading_cells()
	var totals := _source_quantities()
	_refresh_items = _display_rows(totals)
	_refresh_index = 0
	if _refresh_items.is_empty():
		_add_empty_message(_empty_message())
		_refresh_pending = false
		return
	if keep_scroll >= 0:
		scroll_vertical = keep_scroll
		_refresh_scroll = -1
	if _refresh_items.size() > VIRTUAL_AFTER:
		_begin_virtual()
	_refresh_pending = true
	_continue_refresh()


func _display_rows(totals: Dictionary) -> Array[Dictionary]:
	var items := _collect_items_from(totals)
	var pinned_count := int(totals.get(pinned_item, 0)) if not pinned_item.is_empty() else 0
	_refresh_pinned = pinned_count > 0
	if not _refresh_pinned:
		return items
	var rows: Array[Dictionary] = [{"item_id": pinned_item, "quantity": pinned_count}]
	for entry in items:
		if str(entry["item_id"]) != pinned_item:
			rows.append(entry)
	return rows


func _begin_virtual() -> void:
	_virtual = true
	_top_pad = _make_pad("TopPad")
	_bot_pad = _make_pad("BotPad")
	_column.add_child(_top_pad)
	_column.add_child(_bot_pad)
	_win_start = -1
	_win_end = -1


func _make_pad(pad_name: String) -> Control:
	var pad := Control.new()
	pad.name = pad_name
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.visible = false
	return pad


func _process(delta: float) -> void:
	super._process(delta)
	if not is_visible_in_tree():
		return
	if _virtual:
		if _refresh_pending or scroll_vertical != _virt_scroll or not is_equal_approx(size.y, _virt_view):
			_refresh_pending = true
			_continue_refresh()
	elif _refresh_pending:
		_continue_refresh()


## Adds list cells until the frame budget is used. The same items still appear,
## in the same order. A short list finishes over the next frames; a long list
## builds the rows near the visible area and leaves the rest as scroll space.
func _continue_refresh() -> void:
	if not _refresh_pending:
		return
	var deadline := Time.get_ticks_usec() + REFRESH_BUDGET_USEC
	if _virtual:
		_sync_virtual(deadline)
		return
	while _refresh_index < _refresh_items.size():
		var entry := _refresh_items[_refresh_index]
		_refresh_index += 1
		_add_item_cell(str(entry["item_id"]), int(entry["quantity"]))
		if Time.get_ticks_usec() >= deadline:
			return
	_refresh_pending = false
	_refresh_items.clear()
	if _refresh_scroll >= 0:
		scroll_vertical = _refresh_scroll
		_refresh_scroll = -1


func _sync_virtual(deadline: int) -> void:
	var span := _visible_span()
	if span.x != _win_start or span.y != _win_end:
		_win_start = span.x
		_win_end = span.y
		_apply_pads()
		_drop_outside_window()
	_virt_scroll = scroll_vertical
	_virt_view = size.y
	for row in range(_win_start, _win_end):
		if _cell_for_row(row) != null:
			continue
		var entry := _refresh_items[row]
		_refresh_index = row + 1
		_add_item_cell(str(entry["item_id"]), int(entry["quantity"]))
		var cell := cell_for(str(entry["item_id"]))
		if cell != null:
			cell.set_meta("row", row)
		if Time.get_ticks_usec() >= deadline:
			return
	_refresh_pending = false


func _visible_span() -> Vector2i:
	var count := _refresh_items.size()
	if count <= 0:
		return Vector2i(0, 0)
	var sep := float(_column.get_theme_constant("separation"))
	var stride := _item_row_height() + sep
	if stride < 1.0:
		stride = 1.0
	var view := size.y
	if view < 8.0:
		view = 640.0
	var y := float(scroll_vertical) - _leading_height()
	var first := 0
	if y > 0.0:
		first = int(floor(y / stride))
	first = maxi(0, first - VIRTUAL_BUFFER)
	var visible_rows := int(ceil(view / stride)) + 1
	var last := mini(count, first + visible_rows + VIRTUAL_BUFFER * 2)
	var need := visible_rows + VIRTUAL_BUFFER * 2
	if last - first < need:
		first = maxi(0, last - need)
	return Vector2i(first, last)


func _leading_height() -> float:
	var sep := float(_column.get_theme_constant("separation"))
	var height := 0.0
	for child in _column.get_children():
		if child == _top_pad:
			break
		var control := child as Control
		if control == null or not control.visible:
			continue
		var row_h := control.size.y
		if row_h <= 1.0:
			row_h = control.get_combined_minimum_size().y
		height += row_h + sep
	return height


func _apply_pads() -> void:
	if _top_pad == null or _bot_pad == null:
		return
	var sep := float(_column.get_theme_constant("separation"))
	var stride := _item_row_height() + sep
	var count := _refresh_items.size()
	if _win_start <= 0:
		_top_pad.visible = false
		_top_pad.custom_minimum_size.y = 0.0
	else:
		_top_pad.visible = true
		_top_pad.custom_minimum_size.y = maxf(0.0, float(_win_start) * stride - sep)
	var below := count - _win_end
	if below <= 0:
		_bot_pad.visible = false
		_bot_pad.custom_minimum_size.y = 0.0
	else:
		_bot_pad.visible = true
		_bot_pad.custom_minimum_size.y = maxf(0.0, float(below) * stride - sep)


func _drop_outside_window() -> void:
	for child in _column.get_children():
		if not child.has_meta("row"):
			continue
		var row := int(child.get_meta("row"))
		if row < _win_start or row >= _win_end:
			_column.remove_child(child)
			child.queue_free()


func _cell_for_row(row: int) -> Control:
	for child in _column.get_children():
		if int(child.get_meta("row", -1)) == row and not child.is_queued_for_deletion():
			return child as Control
	return null


## Holds the list to one category (the forest's décor bag) with Filter by
## hidden; "" lifts it and puts the earlier filter back.
func lock_filter(filter_id: String) -> void:
	if filter_id == _locked_filter:
		return
	if _locked_filter.is_empty():
		_filter_before_lock = _filter
	_locked_filter = filter_id
	_filter = filter_id if not filter_id.is_empty() else _filter_before_lock
	if _filter_button != null:
		_filter_button.visible = filter_id.is_empty()
	_fit_top_cell()
	_close_dropdown()
	_refresh_filter_text()
	refresh()


## Tutorial: list only what the bag holds.
func set_owned_only(on: bool) -> void:
	if _owned_only == on:
		return
	_owned_only = on
	_refresh_filter_text()
	refresh()


## Items come and go while the list is open (a pet stocking a table); stay put.
func _on_bag_changed() -> void:
	## A closed list does not rebuild. The shop list holds every sellable item,
	## including hundreds of incense recipes, and a sale would otherwise hitch.
	if not is_visible_in_tree():
		return
	_refresh_scroll = scroll_vertical
	refresh()


## True when `_source_quantities` already walks items A to Z by display name.
func _source_keeps_name_order() -> bool:
	return false


## [{ item_id, quantity }], one entry per item that passes the filters, in the
## chosen sort order (ties fall back to A to Z by display name).
func _collect_items() -> Array[Dictionary]:
	return _collect_items_from(_source_quantities())


func _collect_items_from(totals: Dictionary) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for item_id in totals:
		if not _filter.is_empty() and category_of(str(item_id)) != _filter:
			continue
		if _owned_only and int(totals[item_id]) <= 0:
			continue
		items.append({"item_id": item_id, "quantity": totals[item_id]})
	## Shop lists already arrive A to Z, so the default sort can keep that order.
	if _sort == Sort.NAME and _source_keeps_name_order():
		return items
	var prices := {}
	var names := {}
	for entry in items:
		var item_id := str(entry["item_id"])
		names[item_id] = ItemCatalog.get_display_name(item_id)
		if _sort == Sort.PRICE:
			prices[item_id] = _price_of(item_id)
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if _sort == Sort.QUANTITY and int(a["quantity"]) != int(b["quantity"]):
			return int(a["quantity"]) > int(b["quantity"])
		if _sort == Sort.PRICE and int(prices[a["item_id"]]) != int(prices[b["item_id"]]):
			return int(prices[a["item_id"]]) > int(prices[b["item_id"]])
		var compared := str(names[a["item_id"]]).nocasecmp_to(str(names[b["item_id"]]))
		if compared == 0:
			return str(a["item_id"]) < str(b["item_id"])
		return compared < 0
	)
	return items


func _add_place_button(item_id: String) -> void:
	var cell := cell_for(item_id)
	if cell == null:
		return
	var place := Button.new()
	place.name = "Place"
	place.text = "Place"
	place.focus_mode = Control.FOCUS_NONE
	place.mouse_filter = Control.MOUSE_FILTER_STOP
	place.custom_minimum_size = Vector2(72, 32)
	place.size = place.custom_minimum_size
	if paper_menu:
		place.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		place.anchor_left = 1.0
		place.anchor_right = 1.0
		place.offset_left = -80.0
		place.offset_right = -8.0
		place.offset_top = -16.0
		place.offset_bottom = 16.0
		var name_label := cell.get_node_or_null("Name") as Label
		var detail := cell.get_node_or_null("Detail") as Label
		if name_label != null:
			name_label.offset_right = -88.0
		if detail != null:
			detail.offset_right = -88.0
	else:
		place.position = Vector2(cell.size.x - place.size.x - 8.0, (cell.size.y - place.size.y) * 0.5)
	MiniGameTheme.style_wood_button(place, ProfileMenuTheme.palette())
	place.add_theme_font_size_override("font_size", 14)
	place.pressed.connect(_on_place_pressed.bind(item_id))
	cell.add_child(place)


func _on_place_pressed(item_id: String) -> void:
	if took_drag():
		return
	place_requested.emit(item_id)


## The back arrow and Filter by (and Sort by) buttons stay put while the cells scroll.
func _pin_header() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var host := VBoxContainer.new()
	host.name = "InventoryHost"
	host.mouse_filter = Control.MOUSE_FILTER_STOP
	host.anchor_left = anchor_left
	host.anchor_right = anchor_right
	host.anchor_top = anchor_top
	host.anchor_bottom = anchor_bottom
	host.offset_left = offset_left
	host.offset_right = offset_right
	host.offset_top = offset_top
	host.offset_bottom = offset_bottom
	host.add_theme_constant_override("separation", 8)
	host.visible = visible
	var index := get_index()
	var back := get_node_or_null("Content/BackButton") as TextureButton
	if back != null:
		back.get_parent().remove_child(back)
	parent.remove_child(self)
	parent.add_child(host)
	parent.move_child(host, index)
	## Sort by sits beside the back arrow; Filter by gets the full width below.
	var top_row := HBoxContainer.new()
	top_row.name = "TopRow"
	top_row.add_theme_constant_override("separation", 16)
	if back != null:
		back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		top_row.add_child(back)
	if _has_sort():
		_sort_button = _make_header_button("SortButton", _sort_text())
		_sort_button.pressed.connect(_on_sort_pressed)
		top_row.add_child(_sort_button)
	if top_row.get_child_count() > 0:
		host.add_child(top_row)
	else:
		top_row.free()
	if show_filter:
		_filter_button = _make_header_button("FilterButton", FILTER_BUTTON_TEXT)
		_filter_button.pressed.connect(_on_filter_pressed)
		host.add_child(_filter_button)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	host.add_child(self)
	_host = host


func _sync_host_visible() -> void:
	if paper_menu:
		var host := get_parent() as Control
		if host != null and host.name == "InventoryHost":
			host.visible = true
	if _host != null:
		_host.visible = visible
	if not visible:
		_close_dropdown()


func _make_header_button(node_name: String, text: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.focus_mode = Control.FOCUS_NONE
	button.text = text
	button.custom_minimum_size = Vector2(0, 44)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	MiniGameTheme.style_wood_button(button, ProfileMenuTheme.palette())
	button.add_theme_font_size_override("font_size", 18)
	return button


func _on_filter_pressed() -> void:
	var was_open: bool = _dropdown != null and _dropdown.get_meta("anchor", null) == _filter_button
	_close_dropdown()
	if was_open:
		return
	var options: Array[Dictionary] = []
	for i in FILTER_IDS.size():
		options.append({
			"text": FILTER_LABELS[i],
			"selected": FILTER_IDS[i] == _filter,
			"action": _set_filter.bind(FILTER_IDS[i]),
		})
	if _has_owned_filter():
		options.append({
			"text": OWNED_ONLY_LABEL,
			"selected": _owned_only,
			"action": _toggle_owned_only,
			"gap": true,
		})
	_open_dropdown(_filter_button, options)


func _on_sort_pressed() -> void:
	var was_open: bool = _dropdown != null and _dropdown.get_meta("anchor", null) == _sort_button
	_close_dropdown()
	if was_open:
		return
	var options: Array[Dictionary] = []
	for i in SORT_LABELS.size():
		options.append({
			"text": SORT_LABELS[i],
			"selected": i == _sort,
			"action": _set_sort.bind(i),
		})
	_open_dropdown(_sort_button, options)


## A paper panel of wood buttons under `anchor` ({ text, selected, action, gap }).
## A tap outside closes it.
func _open_dropdown(anchor: Button, options: Array[Dictionary]) -> void:
	var overlay: Node = _host.get_parent() if _host != null else null
	if overlay == null or anchor == null:
		return
	var dismiss := Control.new()
	dismiss.name = "InventoryFilterDismiss"
	dismiss.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dismiss.mouse_filter = Control.MOUSE_FILTER_STOP
	dismiss.z_index = 20
	dismiss.set_meta("anchor", anchor)
	dismiss.gui_input.connect(_on_dismiss_input)
	overlay.add_child(dismiss)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override(
		"panel",
		WoodlandUi.paper_textbox_style(WoodlandUi.paper_textbox_medium())
	)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var palette := ProfileMenuTheme.palette()
	for entry in options:
		if bool(entry.get("gap", false)):
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(0, 6)
			box.add_child(gap)
		var option := Button.new()
		option.focus_mode = Control.FOCUS_NONE
		option.text = str(entry["text"])
		option.custom_minimum_size = Vector2(0, 40)
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		MiniGameTheme.style_wood_button(option, palette)
		option.add_theme_font_size_override("font_size", 18)
		if bool(entry.get("selected", false)):
			option.modulate = Color(1.12, 1.08, 0.9)
		option.pressed.connect(entry["action"] as Callable)
		box.add_child(option)
	dismiss.add_child(panel)
	_dropdown = dismiss
	var origin := anchor.get_global_rect()
	panel.custom_minimum_size.x = origin.size.x
	panel.reset_size()
	var panel_size := panel.get_combined_minimum_size()
	var view := get_viewport_rect().size
	var pos := Vector2(origin.position.x, origin.end.y + 4.0)
	pos.x = clampf(pos.x, 8.0, maxf(8.0, view.x - panel_size.x - 8.0))
	if pos.y + panel_size.y > view.y - 8.0:
		pos.y = maxf(8.0, origin.position.y - panel_size.y - 4.0)
	panel.global_position = pos
	panel.size = panel_size
	if paper_menu and _dropdown != null:
		_dropdown.z_index = 24
		_fit_dropdown_to_menu(anchor)


func _on_dismiss_input(event: InputEvent) -> void:
	var pressed := false
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		pressed = button.pressed and button.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		pressed = (event as InputEventScreenTouch).pressed
	if not pressed:
		return
	if _dropdown != null:
		_dropdown.accept_event()
	var screen := _dismiss_screen_pos(event)
	var outside_menu := _host != null and screen != Vector2.INF and not _host.get_global_rect().has_point(screen)
	_close_dropdown()
	if outside_menu:
		_close_overlay_stack()


func _dismiss_screen_pos(event: InputEvent) -> Vector2:
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).global_position
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).position
	return Vector2.INF


## A tap outside the list closes the overlay stack and returns to the scene.
func _close_overlay_stack() -> void:
	var node: Node = self
	while node != null:
		var home := node as HomeMenuOverlay
		if home != null:
			home.close()
			return
		if node.has_method("_dismiss_ingredient_to_scene"):
			node.call("_dismiss_ingredient_to_scene")
			return
		if node.has_method("_dismiss_item_list_to_scene"):
			node.call("_dismiss_item_list_to_scene")
			return
		node = node.get_parent()


func _set_filter(filter_id: String) -> void:
	_filter = filter_id
	_close_dropdown()
	_refresh_filter_text()
	refresh()


func _toggle_owned_only() -> void:
	_owned_only = not _owned_only
	_close_dropdown()
	_refresh_filter_text()
	refresh()


func _set_sort(sort: int) -> void:
	_sort = sort as Sort
	_close_dropdown()
	if _sort_button != null:
		_sort_button.text = _sort_text()
	refresh()


## "Filter by", a category ("Candles"), or with Only items I have on,
## "Owned only" / "Owned candles".
func _refresh_filter_text() -> void:
	if _filter_button == null:
		return
	var text := FILTER_BUTTON_TEXT if _filter.is_empty() else _label_for(_filter)
	if _owned_only:
		text = "Owned only" if _filter.is_empty() else "Owned %s" % _label_for(_filter).to_lower()
	_filter_button.text = text


## "Sort by" on the default A to Z, else "By quantity" / "By price".
func _sort_text() -> String:
	if _sort == Sort.NAME:
		return SORT_BUTTON_TEXT
	return "By %s" % SORT_LABELS[_sort].to_lower()


func _label_for(filter_id: String) -> String:
	for i in FILTER_IDS.size():
		if FILTER_IDS[i] == filter_id:
			return FILTER_LABELS[i]
	return FILTER_BUTTON_TEXT


func _close_dropdown() -> void:
	if _dropdown == null:
		return
	var drop := _dropdown
	_dropdown = null
	drop.queue_free()


## An open Filter by or Sort by list sits over the cells. That press is not a row tap.
func _hits(screen_pos: Vector2) -> bool:
	if _dropdown != null and is_instance_valid(_dropdown) and _dropdown.visible:
		return false
	return super._hits(screen_pos)


## Same paper panel as the shop table item list. Filter by and Sort by stay in the top cell.
func _mount_paper_menu() -> void:
	var host := get_parent() as Control
	var hub := host.get_parent() if host != null else null
	if host == null or hub == null or host.name == "InventoryMenu":
		return
	var panel := Panel.new()
	panel.name = "InventoryMenu"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.clip_contents = true
	panel.add_theme_stylebox_override("panel", _menu_style())
	var index := host.get_index()
	hub.remove_child(host)
	hub.add_child(panel)
	hub.move_child(panel, index)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.offset_left = 10
	host.offset_top = 10
	host.offset_right = -10
	host.offset_bottom = -10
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
	_fit_top_cell()


func _fit_top_cell() -> void:
	if not paper_menu or _host == null:
		return
	var top_cell := _host.find_child("TopCell", true, false) as Control
	if top_cell == null:
		return
	var filter_shown := _filter_button != null and _filter_button.visible
	top_cell.custom_minimum_size = Vector2(0, 112.0 if filter_shown else 64.0)


func _add_empty_message(text: String) -> void:
	if not paper_menu:
		super._add_empty_message(text)
		return
	var empty := Label.new()
	empty.name = "Empty"
	empty.text = text
	empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty.add_theme_font_size_override("font_size", 16)
	empty.add_theme_color_override("font_color", INK)
	_column.add_child(empty)


func _menu_style() -> StyleBox:
	return MiniGameTheme.paper_menu_style()


func _cell_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = INK
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	return style


## Filter and sort stay inside the paper menu. A long Filter by list scrolls.
func _fit_dropdown_to_menu(anchor: Button) -> void:
	var menu := _host as Control
	var panel := _dropdown.get_child(0) as PanelContainer if _dropdown.get_child_count() > 0 else null
	if menu == null or anchor == null or panel == null or panel.get_child_count() == 0:
		return
	var box := panel.get_child(0) as Control
	if box == null or box is ScrollContainer:
		return
	panel.remove_child(box)
	var scroll := DragScrollContainer.new()
	scroll.name = "FilterScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_guard_filter_taps(box, scroll)
	scroll.add_child(box)
	panel.add_child(scroll)

	var pad := 8.0
	var menu_rect := menu.get_global_rect()
	var inner := Rect2(menu_rect.position + Vector2(pad, pad), menu_rect.size - Vector2(pad, pad) * 2.0)
	var anchor_rect := anchor.get_global_rect()
	var width := minf(anchor_rect.size.x, inner.size.x)
	var content_h := box.get_combined_minimum_size().y + 16.0
	var below := inner.end.y - (anchor_rect.end.y + 4.0)
	var above := anchor_rect.position.y - 4.0 - inner.position.y
	var max_h := minf(inner.size.y, maxf(below, above))
	max_h = maxf(max_h, 80.0)
	var height := minf(content_h, max_h)
	scroll.custom_minimum_size = Vector2(maxf(0.0, width - 16.0), maxf(0.0, height - 16.0))
	panel.custom_minimum_size = Vector2(width, height)
	panel.size = Vector2(width, height)
	var pos := Vector2(anchor_rect.position.x, anchor_rect.end.y + 4.0)
	if pos.y + height > inner.end.y:
		pos.y = anchor_rect.position.y - height - 4.0
	pos.x = clampf(pos.x, inner.position.x, maxf(inner.position.x, inner.end.x - width))
	pos.y = clampf(pos.y, inner.position.y, maxf(inner.position.y, inner.end.y - height))
	panel.global_position = pos


func _guard_filter_taps(box: Control, scroll: DragScrollContainer) -> void:
	for child in box.get_children():
		var option := child as Button
		if option == null:
			continue
		for connection in option.pressed.get_connections():
			option.pressed.disconnect(connection["callable"])
		option.pressed.connect(_run_filter_tap.bind(scroll, option))


func _run_filter_tap(scroll: DragScrollContainer, option: Button) -> void:
	if scroll != null and scroll.took_drag():
		return
	if option == null:
		return
	## The original press handlers were disconnected so a drag can cancel the tap.
	## Sort options and filter options share this path; the button text picks the action.
	if option.text == OWNED_ONLY_LABEL:
		_toggle_owned_only()
		return
	for i in SORT_LABELS.size():
		if SORT_LABELS[i] == option.text:
			_set_sort(i)
			return
	for i in FILTER_IDS.size():
		if FILTER_LABELS[i] == option.text:
			_set_filter(FILTER_IDS[i])
			return