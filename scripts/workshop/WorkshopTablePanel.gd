class_name WorkshopTablePanel
extends Panel
## Table menu: product choice, one square per ingredient, an arrow to the output
## square, Recipes, a 1 / infinity toggle, and Start/Stop on its own line.

signal ingredient_requested(kind: String, slot: int, index: int, slot_type: String)
signal recipes_requested(kind: String)
signal guide_recipe_requested(recipe_id: String)
signal mismatch

const INK := Color(0.22, 0.16, 0.08)
const PAPER := Color(0.96, 0.91, 0.78)
const SQUARE := 52.0
const LABEL_H := 30.0

var kind := ""
var table := -1
var slot := -1

var _title: Label
var _title_rule: ColorRect
var _alert: Label
var _product_name: RichTextLabel
var _product_pick: Button
var _product_list: VBoxContainer
var _squares: Array[Panel] = []
var _square_labels: Array[Label] = []
var _product_square: Panel
var _product_icon: TextureRect
var _output_arrow: Control
var _recipes: Button
var _once: Button
var _forever: Button
var _start: Button
var _status: Label
var _hooks: HBoxContainer
var _hook_buttons: Array[Button] = []
var _shown_product := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.96, 0.91, 0.78)
	style.border_color = INK
	style.set_border_width_all(4)
	style.set_corner_radius_all(6)
	add_theme_stylebox_override("panel", style)
	_build()


func show_table(next_kind: String, next_table: int) -> void:
	kind = next_kind
	table = next_table
	if kind == "dry":
		slot = table * WorkshopCatalog.SLOTS_PER_TABLE
	else:
		slot = table
	visible = true
	refresh()


func refresh() -> void:
	if kind.is_empty() or slot < 0:
		return
	_title.text = WorkshopStations.table_name(kind)
	_alert.visible = false
	_hooks.visible = kind == "dry"
	if kind == "dry":
		slot = table * WorkshopCatalog.SLOTS_PER_TABLE + _selected_hook()
	var board := GameState.get_craft_board(kind, slot)
	var product := str(board.get("product", ""))
	var fills: Array = board.get("fills", [])
	var level := GameState.get_renown_level()
	var types := WorkshopRecipes.item_types(kind, level)
	var chosen_type := str(board.get("item_type", ""))
	if chosen_type.is_empty() and not product.is_empty():
		chosen_type = WorkshopRecipes.type_id(kind, product)
	if chosen_type.is_empty() and types.size() == 1:
		chosen_type = str(types[0].get("id", ""))
	_product_pick.visible = types.size() > 1
	_product_pick.text = "Choose item type"
	for item_type in types:
		if str(item_type.get("id", "")) == chosen_type:
			_product_pick.text = str(item_type.get("label", ""))
			break
	var matched := WorkshopRecipes.match_product(kind, fills, product, chosen_type)
	var named := matched if not matched.is_empty() else product
	_set_product_name("???" if named.is_empty() else ItemCatalog.get_display_name(named))
	_rebuild_squares(kind, board, fills)
	_refresh_product_square(board)
	var repeat := bool(board.get("repeat", false))
	_mark_toggle(_once, not repeat)
	_mark_toggle(_forever, repeat)
	var running := GameState.craft_is_running(kind, slot)
	_start.text = "Stop" if running else "Start"
	_status.text = _status_text(running)


func set_unreachable(on: bool) -> void:
	_alert.visible = on


func first_square() -> Control:
	for square in _squares:
		if square.visible:
			return square
	if _product_pick.visible:
		return _product_pick
	return _start


func start_button() -> Button:
	return _start


func _build() -> void:
	_title = _label("StationName", 28)
	add_child(_title)
	_title_rule = ColorRect.new()
	_title_rule.name = "TitleRule"
	_title_rule.color = INK
	_title_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title_rule)
	_alert = _label("UnreachableAlert", 16)
	_alert.text = "station unreachable"
	_alert.add_theme_color_override("font_color", Color(0.78, 0.12, 0.1))
	_alert.visible = false
	add_child(_alert)

	_product_square = _square_panel("ProductSquare")
	_product_square.gui_input.connect(_on_product_square_input)
	add_child(_product_square)
	_product_icon = TextureRect.new()
	_product_icon.name = "Icon"
	_product_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_product_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_product_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_product_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_product_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_product_square.add_child(_product_icon)

	_output_arrow = OutputArrow.new()
	_output_arrow.name = "OutputArrow"
	_output_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_output_arrow)

	_hooks = HBoxContainer.new()
	_hooks.name = "Hooks"
	add_child(_hooks)
	for i in 2:
		var hook := Button.new()
		hook.text = "Hook %d" % (i + 1)
		hook.focus_mode = Control.FOCUS_NONE
		hook.toggle_mode = true
		hook.button_pressed = i == 0
		MiniGameTheme.style_wood_button(hook, ProfileMenuTheme.palette())
		hook.pressed.connect(_on_hook.bind(i))
		_hooks.add_child(hook)
		_hook_buttons.append(hook)

	_product_name = RichTextLabel.new()
	_product_name.name = "ProductName"
	_product_name.bbcode_enabled = true
	_product_name.fit_content = true
	_product_name.scroll_active = false
	_product_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_product_name.add_theme_color_override("default_color", INK)
	_product_name.add_theme_font_size_override("normal_font_size", 22)
	add_child(_product_name)

	_product_pick = Button.new()
	_product_pick.name = "ProductPick"
	_product_pick.focus_mode = Control.FOCUS_NONE
	_product_pick.clip_text = true
	MiniGameTheme.style_wood_button(_product_pick, ProfileMenuTheme.palette())
	_product_pick.pressed.connect(_toggle_product_list)
	add_child(_product_pick)

	_product_list = VBoxContainer.new()
	_product_list.name = "ProductList"
	_product_list.visible = false
	add_child(_product_list)

	_recipes = Button.new()
	_recipes.name = "Recipes"
	_recipes.text = "Recipes"
	_recipes.focus_mode = Control.FOCUS_NONE
	MiniGameTheme.style_wood_button(_recipes, ProfileMenuTheme.palette())
	_recipes.pressed.connect(func() -> void: recipes_requested.emit(kind))
	add_child(_recipes)

	_once = _toggle_button("Once", "1")
	_forever = _toggle_button("Forever", "∞")
	_once.pressed.connect(_choose_repeat.bind(false))
	_forever.pressed.connect(_choose_repeat.bind(true))
	add_child(_once)
	add_child(_forever)

	_start = Button.new()
	_start.name = "Start"
	_start.text = "Start"
	_start.focus_mode = Control.FOCUS_NONE
	MiniGameTheme.style_wood_button(_start, ProfileMenuTheme.palette())
	_start.pressed.connect(_on_start)
	add_child(_start)

	_status = _label("Status", 14)
	add_child(_status)


func layout_panel(area: Vector2) -> void:
	var width := minf(340.0, area.x - 24.0)
	var height := minf(520.0, area.y - 24.0)
	size = Vector2(width, height)
	position = ((area - size) * 0.5).round()
	_title.position = Vector2(12, 6)
	_title.size = Vector2(width - 24, 36)
	_title_rule.position = Vector2(16, 50)
	_title_rule.size = Vector2(width - 32, 2)
	_alert.position = Vector2(12, 58)
	_alert.size = Vector2(width - 24, 20)
	var y := 62.0
	if _alert.visible:
		y = 82.0
	_hooks.position = Vector2(12, y)
	_hooks.size = Vector2(width - 24, 32)
	if _hooks.visible:
		y += 36.0
	_product_name.position = Vector2(12, y)
	_product_name.size = Vector2(width - 24, 30)
	y += 36.0
	_product_pick.position = Vector2(12, y)
	_product_pick.size = Vector2(width - 24, 32)
	if _product_pick.visible:
		y += 52.0
	else:
		y += 16.0
	_product_list.position = Vector2(12, y)
	_product_list.size = Vector2(width - 24, 120)
	var cols := 5
	var gap := 6.0
	var cell_w := 62.0
	var row_h := SQUARE + 2.0 + LABEL_H
	var shown: Array[int] = []
	for i in _squares.size():
		if _squares[i].visible:
			shown.append(i)
	for n in shown.size():
		var index := shown[n]
		var square := _squares[index]
		var label := _square_labels[index]
		var col := n % cols
		var row := int(n / cols)
		var in_row := mini(cols, shown.size() - row * cols)
		var row_width := float(in_row) * cell_w + float(in_row - 1) * gap
		var start_x := roundf((width - row_width) * 0.5)
		var cell_x := start_x + float(col) * (cell_w + gap)
		var cell_y := y + float(row) * (row_h + gap)
		square.position = Vector2(cell_x + roundf((cell_w - SQUARE) * 0.5), cell_y)
		square.size = Vector2(SQUARE, SQUARE)
		label.position = Vector2(cell_x, cell_y + SQUARE + 2.0)
		label.size = Vector2(cell_w, LABEL_H)
		label.visible = true
	for i in _squares.size():
		if not _squares[i].visible:
			_square_labels[i].visible = false
	var rows := int(ceil(float(maxi(shown.size(), 1)) / float(cols)))
	y += rows * (row_h + gap) + 8.0
	var arrow_w := 28.0
	var output_gap := 8.0
	var output_w := arrow_w + output_gap + SQUARE
	var output_x := roundf((width - output_w) * 0.5)
	_output_arrow.position = Vector2(output_x, y)
	_output_arrow.size = Vector2(arrow_w, SQUARE)
	_output_arrow.queue_redraw()
	_product_square.position = Vector2(output_x + arrow_w + output_gap, y)
	_product_square.size = Vector2(SQUARE, SQUARE)
	y += SQUARE + 12.0
	var action_w := 160.0
	var action_x := roundf((width - action_w) * 0.5)
	_recipes.position = Vector2(action_x, y)
	_recipes.size = Vector2(action_w, 32)
	y += 52.0
	var toggle_w := 64.0
	var toggle_gap := 6.0
	var pair_w := toggle_w * 2.0 + toggle_gap
	var pair_x := roundf((width - pair_w) * 0.5)
	_once.position = Vector2(pair_x, y)
	_once.size = Vector2(toggle_w, 32)
	_forever.position = Vector2(pair_x + toggle_w + toggle_gap, y)
	_forever.size = Vector2(toggle_w, 32)
	y += 60.0
	_start.position = Vector2(action_x, y)
	_start.size = Vector2(action_w, 32)
	y += 36.0
	_status.position = Vector2(12, y)
	_status.size = Vector2(width - 24, 24)


func _rebuild_squares(for_kind: String, board: Dictionary, fills: Array) -> void:
	var slots := WorkshopRecipes.slots_for_board(for_kind, board, GameState.get_renown_level())
	var matched := WorkshopRecipes.match_product(for_kind, fills, str(board.get("product", "")), str(board.get("item_type", "")))
	if not matched.is_empty():
		slots = WorkshopRecipes.slots_for(for_kind, matched)
	while _squares.size() < slots.size():
		var square := _square_panel("Ingredient%d" % _squares.size())
		var index := _squares.size()
		square.gui_input.connect(_on_square_input.bind(index))
		add_child(square)
		var type_label := _label("Type%d" % _squares.size(), 10)
		type_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		type_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(type_label)
		_square_labels.append(type_label)
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.position = Vector2(6, 6)
		icon.size = Vector2(SQUARE - 12, SQUARE - 12)
		square.add_child(icon)
		_squares.append(square)
	for i in _squares.size():
		var square := _squares[i]
		var show := i < slots.size()
		square.visible = show
		_square_labels[i].visible = show
		if not show:
			continue
		_square_labels[i].text = str(slots[i].get("label", ""))
		var icon := square.get_node("Icon") as TextureRect
		var filled := str(fills[i]) if i < fills.size() else ""
		icon.texture = ItemCatalog.get_icon(filled) if not filled.is_empty() else null
		icon.visible = not filled.is_empty()


func _refresh_product_square(board: Dictionary) -> void:
	var fills: Array = board.get("fills", [])
	var matched := WorkshopRecipes.match_product(kind, fills, str(board.get("product", "")), str(board.get("item_type", "")))
	var chosen := str(board.get("product", ""))
	_shown_product = ""
	if not matched.is_empty():
		_shown_product = matched
	elif not chosen.is_empty() and FieldGuide.recipe_made(chosen):
		_shown_product = chosen
	_product_icon.texture = ItemCatalog.get_icon(_shown_product) if not _shown_product.is_empty() else null
	_product_icon.visible = _product_icon.texture != null


func _status_text(running: bool) -> String:
	if running and not GameState._craft_slot_empty(kind, slot):
		var left := 0.0
		match kind:
			"dry":
				left = GameState.drying_seconds_left(slot)
			"tincture":
				left = GameState.tincture_seconds_left(slot)
			"candle":
				left = GameState.candle_seconds_left(slot)
			_:
				left = GameState.table_recipe_seconds_left(kind, slot)
		if left > 0.0:
			return "In progress"
		return "Finished"
	if running:
		return "Waiting"
	return ""


func _on_start() -> void:
	if GameState.craft_is_running(kind, slot):
		GameState.stop_craft(kind, slot)
		refresh()
		return
	if not GameState.request_craft_start(kind, slot):
		mismatch.emit()
	refresh()


func _choose_repeat(repeat: bool) -> void:
	GameState.set_craft_repeat(kind, slot, repeat)
	refresh()


func _on_hook(index: int) -> void:
	for i in _hook_buttons.size():
		_hook_buttons[i].button_pressed = i == index
	refresh()


func _selected_hook() -> int:
	for i in _hook_buttons.size():
		if _hook_buttons[i].button_pressed:
			return i
	return 0


func _toggle_product_list() -> void:
	_product_list.visible = not _product_list.visible
	if not _product_list.visible:
		return
	for child in _product_list.get_children():
		_product_list.remove_child(child)
		child.queue_free()
	for item_type in WorkshopRecipes.item_types(kind, GameState.get_renown_level()):
		var row := Button.new()
		row.text = str(item_type.get("label", ""))
		row.focus_mode = Control.FOCUS_NONE
		row.clip_text = true
		MiniGameTheme.style_wood_button(row, ProfileMenuTheme.palette())
		row.pressed.connect(_choose_item_type.bind(str(item_type.get("id", ""))))
		_product_list.add_child(row)


func _choose_item_type(item_type: String) -> void:
	_product_list.visible = false
	GameState.set_craft_item_type(kind, slot, item_type)
	refresh()


func _set_product_name(text: String) -> void:
	_product_name.text = "[center][u]%s[/u][/center]" % text


func _on_square_input(event: InputEvent, index: int) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	var board := GameState.get_craft_board(kind, slot)
	var slots := WorkshopRecipes.slots_for_board(kind, board, GameState.get_renown_level())
	var matched := WorkshopRecipes.match_product(kind, board.get("fills", []), str(board.get("product", "")), str(board.get("item_type", "")))
	if not matched.is_empty():
		slots = WorkshopRecipes.slots_for(kind, matched)
	if index < 0 or index >= slots.size():
		return
	ingredient_requested.emit(kind, slot, index, str(slots[index].get("type", "")))


func _on_product_square_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if _shown_product.is_empty():
		return
	accept_event()
	guide_recipe_requested.emit(_shown_product)


func _toggle_button(node_name: String, text: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.toggle_mode = true
	MiniGameTheme.style_wood_button(button, ProfileMenuTheme.palette())
	return button


func _mark_toggle(button: Button, on: bool) -> void:
	button.button_pressed = on
	button.modulate = Color.WHITE if on else Color(0.7, 0.7, 0.7)


func _square_panel(node_name: String) -> Panel:
	var panel := Panel.new()
	panel.name = node_name
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = INK
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", style)
	return panel


class OutputArrow extends Control:
	func _draw() -> void:
		var mid := size.y * 0.5
		var ink := Color(0.22, 0.16, 0.08)
		draw_line(Vector2(2, mid), Vector2(size.x - 10, mid), ink, 3.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(size.x - 12, mid - 7),
			Vector2(size.x - 2, mid),
			Vector2(size.x - 12, mid + 7),
		]), ink)


func _label(node_name: String, font_size: int) -> Label:
	var label := Label.new()
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
