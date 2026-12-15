class_name InventoryList
extends CellList
## One cell per item (bag stacks summed): item icon, name, and total quantity.
## A Filter by button stays pinned above the list and drops down item categories.

const FILTER_IDS: Array[String] = ["", "plants", "dried", "tinctures", "candles", "jars", "animal", "decor"]
const FILTER_LABELS: Array[String] = [
	"All", "Plants", "Dried plants", "Tinctures", "Candles", "Spell jars", "Animal products", "Decor",
]
const FILTER_BUTTON_TEXT := "Filter by"

## Place buttons on decor rows. Home turns this on; other screens leave it off.
signal place_requested(item_id: String)

var place_enabled := false:
	set(value):
		place_enabled = value
		if is_inside_tree():
			refresh()
var _filter := ""
var _filter_button: Button
var _dropdown: Control
var _host: Control


func _ready() -> void:
	super._ready()
	if not GameState.bag_changed.is_connected(refresh):
		GameState.bag_changed.connect(refresh)
	_pin_header()
	visibility_changed.connect(_sync_host_visible)


## Plants, dried plants, tinctures, candles, spell jars, animal products
## (honey and wax), or decor. Anything else (seeds, stones, hats) is "".
static func category_of(item_id: String) -> String:
	if DecorCatalog.is_inventory_decor(item_id):
		return "decor"
	if WorkshopCatalog.is_plant(item_id):
		return "plants"
	if WorkshopCatalog.is_dried(item_id):
		return "dried"
	if WorkshopCatalog.is_tincture(item_id):
		return "tinctures"
	if not WorkshopCatalog.color_from_candle(item_id).is_empty():
		return "candles"
	if WorkshopCatalog.is_jar(item_id):
		return "jars"
	if item_id == ApiaryCatalog.HONEY_ID or item_id == WorkshopCatalog.WAX_ID or ApiaryCatalog.is_flavored_honey(item_id):
		return "animal"
	return ""


func refresh() -> void:
	_clear()
	var items := _collect_items()
	if items.is_empty():
		_add_empty_message(_empty_message())
	for entry in items:
		var item_id: String = entry["item_id"]
		_add_cell(
			item_id,
			ItemCatalog.get_icon(item_id),
			ItemCatalog.get_display_name(item_id),
			"x%d" % entry["quantity"]
		)
		if place_enabled and _filter == "decor" and DecorCatalog.is_outdoor_placeable(item_id):
			_add_place_button(item_id)


## [{ item_id, quantity }], one entry per item, A to Z by display name.
func _collect_items() -> Array[Dictionary]:
	GameState.ensure_bag_initialized()
	var totals := {}
	for slot in GameState.bag_slots:
		var item_id := str(slot.get("item_id", ""))
		var quantity := int(slot.get("quantity", 0))
		if item_id.is_empty() or quantity <= 0:
			continue
		totals[item_id] = int(totals.get(item_id, 0)) + quantity
	var items: Array[Dictionary] = []
	for item_id in totals:
		if not _filter.is_empty() and category_of(str(item_id)) != _filter:
			continue
		items.append({"item_id": item_id, "quantity": totals[item_id]})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var name_a := ItemCatalog.get_display_name(str(a["item_id"]))
		var name_b := ItemCatalog.get_display_name(str(b["item_id"]))
		var compared := name_a.nocasecmp_to(name_b)
		if compared == 0:
			return str(a["item_id"]) < str(b["item_id"])
		return compared < 0
	)
	return items


func _add_place_button(item_id: String) -> void:
	var cell := _column.get_child(_column.get_child_count() - 1) as Control
	if cell == null:
		return
	var place := Button.new()
	place.name = "Place"
	place.text = "Place"
	place.focus_mode = Control.FOCUS_NONE
	place.mouse_filter = Control.MOUSE_FILTER_STOP
	place.custom_minimum_size = Vector2(72, 32)
	place.size = place.custom_minimum_size
	place.position = Vector2(cell.size.x - place.size.x - 8.0, (cell.size.y - place.size.y) * 0.5)
	MiniGameTheme.style_wood_button(place, ProfileMenuTheme.palette())
	place.add_theme_font_size_override("font_size", 14)
	place.pressed.connect(_on_place_pressed.bind(item_id))
	cell.add_child(place)


func _on_place_pressed(item_id: String) -> void:
	place_requested.emit(item_id)


func _empty_message() -> String:
	if _filter.is_empty():
		return "Your inventory is empty"
	for slot in GameState.bag_slots:
		var item_id := str(slot.get("item_id", ""))
		if not item_id.is_empty() and int(slot.get("quantity", 0)) > 0:
			return "Nothing in this category"
	return "Your inventory is empty"


## The back arrow and Filter by button stay put while the cells scroll.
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
	if back != null:
		back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		host.add_child(back)
	_filter_button = Button.new()
	_filter_button.name = "FilterButton"
	_filter_button.focus_mode = Control.FOCUS_NONE
	_filter_button.text = FILTER_BUTTON_TEXT
	_filter_button.custom_minimum_size = Vector2(0, 44)
	_filter_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MiniGameTheme.style_wood_button(_filter_button, ProfileMenuTheme.palette())
	_filter_button.add_theme_font_size_override("font_size", 18)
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
	if _host != null:
		_host.visible = visible
	if not visible:
		_close_dropdown()


func _on_filter_pressed() -> void:
	if _dropdown != null:
		_close_dropdown()
	else:
		_open_dropdown()


func _open_dropdown() -> void:
	var overlay: Node = _host.get_parent() if _host != null else null
	if overlay == null or _filter_button == null:
		return
	var dismiss := Control.new()
	dismiss.name = "InventoryFilterDismiss"
	dismiss.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dismiss.mouse_filter = Control.MOUSE_FILTER_STOP
	dismiss.z_index = 20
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
	for i in FILTER_IDS.size():
		var option := Button.new()
		option.focus_mode = Control.FOCUS_NONE
		option.text = FILTER_LABELS[i]
		option.custom_minimum_size = Vector2(0, 40)
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		MiniGameTheme.style_wood_button(option, palette)
		option.add_theme_font_size_override("font_size", 18)
		if FILTER_IDS[i] == _filter:
			option.modulate = Color(1.12, 1.08, 0.9)
		option.pressed.connect(_set_filter.bind(FILTER_IDS[i]))
		box.add_child(option)
	dismiss.add_child(panel)
	_dropdown = dismiss
	var width := _filter_button.get_global_rect().size.x
	panel.custom_minimum_size.x = width
	panel.reset_size()
	var origin := _filter_button.get_global_rect()
	var panel_size := panel.get_combined_minimum_size()
	var pos := Vector2(origin.position.x, origin.end.y + 4.0)
	var view := get_viewport_rect().size
	if pos.y + panel_size.y > view.y - 8.0:
		pos.y = maxf(8.0, origin.position.y - panel_size.y - 4.0)
	panel.global_position = pos
	panel.size = panel_size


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
	_close_dropdown()


func _set_filter(filter_id: String) -> void:
	_filter = filter_id
	if _filter_button != null:
		_filter_button.text = FILTER_BUTTON_TEXT if filter_id.is_empty() else _label_for(filter_id)
	_close_dropdown()
	refresh()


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

