class_name WorkshopTablePanel
extends Panel
## Table menu: product choice, one square per ingredient, an arrow to the output
## square, Recipes, a 1 / infinity toggle, and Start/Stop on its own line.

signal ingredient_requested(kind: String, slot: int, index: int, slot_type: String)
signal recipes_requested(kind: String)
signal guide_recipe_requested(recipe_id: String)
signal mismatch(message: String)
## Back arrow on the table menu.
signal close_requested

const INK := Color(0.22, 0.16, 0.08)
const PAPER := Color(0.96, 0.91, 0.78)
const SQUARE := 52.0
const LABEL_H := 30.0

var kind := ""
var table := -1
var slot := -1

var _back: TextureButton
var _title: Label
var _title_rule: ColorRect
var _alert: Label
var _product_name: RichTextLabel
var _product_pick: Button
var _product_list: VBoxContainer
var _squares: Array[Panel] = []
var _square_labels: Array[Label] = []
var _square_qtys: Array[Label] = []
var _product_square: Panel
var _product_icon: TextureRect
var _product_unknown: Label
var _output_arrow: Control
var _recipes: Button
var _once: Button
var _forever: Button
var _minus: Button
var _plus: Button
var _hold_kind := ""
var _hold_slot := -1
var _hold_dir := 0
var _hold_elapsed := 0.0
var _hold_wait := 0.0
## Count when the step press began, restored if that press becomes a scroll.
var _hold_start_count := 0
var _start: Button
var _status: Label
var _hooks: HBoxContainer
var _hook_buttons: Array[Button] = []
var _shown_product := ""
var _dry_columns: Array[Dictionary] = []
var _scroll: DragScrollContainer
var _body: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_theme_stylebox_override("panel", MiniGameTheme.paper_menu_style())
	_build()


func show_table(next_kind: String, next_table: int) -> void:
	var changed := kind != next_kind or table != next_table
	kind = next_kind
	table = next_table
	if kind == "dry":
		slot = table * WorkshopCatalog.SLOTS_PER_TABLE
	else:
		slot = table
	visible = true
	if changed and _scroll != null:
		_scroll.scroll_vertical = 0
	refresh()


func refresh() -> void:
	if kind.is_empty() or slot < 0:
		return
	_title.text = WorkshopStations.table_name(kind)
	_alert.visible = false
	_hooks.visible = false
	if kind == "dry":
		_refresh_dry()
		return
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
	var matched := WorkshopRecipes.match_board(kind, board)
	_set_product_name("???" if matched.is_empty() else ItemCatalog.get_display_name(matched))
	_rebuild_squares(kind, board, fills)
	_refresh_product_square(board)
	var repeat := bool(board.get("repeat", false))
	_mark_toggle(_once, not repeat)
	_mark_toggle(_forever, repeat)
	_show_count(_once, _minus, _plus, kind, slot, repeat)
	var running := GameState.craft_is_running(kind, slot)
	_start.text = "Stop" if running else "Start"
	_status.text = _status_text(running)
	if _product_list.visible:
		_raise_product_list()


func set_unreachable(on: bool) -> void:
	_alert.visible = on


func first_square() -> Control:
	if kind == "dry" and not _dry_columns.is_empty():
		return _dry_columns[0].get("square") as Control
	for square in _squares:
		if square.visible:
			return square
	if _product_pick.visible:
		return _product_pick
	return _start


func start_button() -> Button:
	return _start


func _build() -> void:
	_back = PlayerProfileMenu.make_back_arrow()
	_back.pressed.connect(func() -> void: close_requested.emit())
	add_child(_back)
	_title = _label("StationName", 28)
	add_child(_title)
	_title_rule = ColorRect.new()
	_title_rule.name = "TitleRule"
	_title_rule.color = INK
	_title_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title_rule)
	_scroll = DragScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	add_child(_scroll)
	_body = Control.new()
	_body.name = "Body"
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(_body)
	_alert = _label("UnreachableAlert", 16)
	_alert.text = "station unreachable"
	_alert.add_theme_color_override("font_color", Color(0.78, 0.12, 0.1))
	_alert.visible = false
	_body.add_child(_alert)

	_product_square = _square_panel("ProductSquare")
	_product_square.gui_input.connect(_on_product_square_input)
	_body.add_child(_product_square)
	_product_icon = TextureRect.new()
	_product_icon.name = "Icon"
	_product_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_product_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_product_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_product_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_product_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_product_square.add_child(_product_icon)
	_product_unknown = _unknown_mark("ProductUnknown")
	_product_square.add_child(_product_unknown)

	_output_arrow = OutputArrow.new()
	_output_arrow.name = "OutputArrow"
	_output_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(_output_arrow)

	_hooks = HBoxContainer.new()
	_hooks.name = "Hooks"
	_body.add_child(_hooks)
	for i in 2:
		var hook := Button.new()
		hook.text = "Hook %d" % (i + 1)
		hook.focus_mode = Control.FOCUS_NONE
		hook.toggle_mode = true
		hook.button_pressed = i == 0
		MiniGameTheme.style_wood_button(hook, ProfileMenuTheme.palette())
		hook.pressed.connect(func() -> void:
			if _scroll_dragged():
				return
			_on_hook(i)
		)
		_hooks.add_child(hook)
		_hook_buttons.append(hook)

	_product_name = RichTextLabel.new()
	_product_name.name = "ProductName"
	_product_name.bbcode_enabled = true
	_product_name.fit_content = false
	_product_name.scroll_active = false
	_product_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_product_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_product_name.add_theme_color_override("default_color", INK)
	_product_name.add_theme_font_size_override("normal_font_size", 22)
	_body.add_child(_product_name)

	_product_pick = Button.new()
	_product_pick.name = "ProductPick"
	_product_pick.focus_mode = Control.FOCUS_NONE
	_product_pick.clip_text = true
	MiniGameTheme.style_wood_button(_product_pick, ProfileMenuTheme.palette())
	_product_pick.pressed.connect(func() -> void:
		if _scroll_dragged():
			return
		_toggle_product_list()
	)
	_body.add_child(_product_pick)

	_product_list = VBoxContainer.new()
	_product_list.name = "ProductList"
	_product_list.visible = false
	_product_list.z_index = 8
	_product_list.mouse_filter = Control.MOUSE_FILTER_STOP
	_body.add_child(_product_list)

	_recipes = Button.new()
	_recipes.name = "Recipes"
	_recipes.text = "Recipes"
	_recipes.focus_mode = Control.FOCUS_NONE
	MiniGameTheme.style_wood_button(_recipes, ProfileMenuTheme.palette())
	_recipes.pressed.connect(func() -> void:
		if _scroll_dragged():
			return
		recipes_requested.emit(kind)
	)
	_body.add_child(_recipes)

	_once = _toggle_button("Once", "1")
	_forever = _toggle_button("Forever", "∞")
	_once.pressed.connect(func() -> void:
		if _scroll_dragged():
			return
		_choose_repeat(false)
	)
	_forever.pressed.connect(func() -> void:
		if _scroll_dragged():
			return
		_choose_repeat(true)
	)
	_body.add_child(_once)
	_body.add_child(_forever)
	_minus = _step_button("Minus", "-")
	_plus = _step_button("Plus", "+")
	_minus.button_down.connect(_begin_hold.bind("", -1, -1))
	_plus.button_down.connect(_begin_hold.bind("", -1, 1))
	_minus.button_up.connect(_end_hold)
	_plus.button_up.connect(_end_hold)
	_body.add_child(_minus)
	_body.add_child(_plus)

	_start = Button.new()
	_start.name = "Start"
	_start.text = "Start"
	_start.focus_mode = Control.FOCUS_NONE
	MiniGameTheme.style_wood_button(_start, ProfileMenuTheme.palette())
	_start.pressed.connect(func() -> void:
		if _scroll_dragged():
			return
		_on_start()
	)
	_body.add_child(_start)

	_status = _label("Status", 14)
	_body.add_child(_status)
	_build_dry_columns()


func layout_panel(area: Vector2) -> void:
	var width := minf(340.0, area.x - 24.0)
	var height := minf(520.0, area.y - 24.0)
	size = Vector2(width, height)
	position = ((area - size) * 0.5).round()
	clip_contents = true
	_place_back_and_title(width)
	_title_rule.position = Vector2(16, 50)
	_title_rule.size = Vector2(width - 32, 2)
	var scroll_top := 58.0
	_scroll.position = Vector2(0, scroll_top)
	_scroll.size = Vector2(width, height - scroll_top - 8.0)
	var body_w := width
	_alert.position = Vector2(12, 4)
	_alert.size = Vector2(body_w - 24, 20)
	var y := 4.0
	if _alert.visible:
		y = 28.0
	_hooks.visible = false
	if kind == "dry":
		_layout_dry(body_w, y)
		return
	_set_dry_visible(false)
	_product_name.visible = true
	_product_square.visible = true
	_output_arrow.visible = true
	_recipes.visible = true
	_once.visible = true
	_forever.visible = true
	_minus.visible = true
	_plus.visible = true
	_start.visible = true
	_status.visible = true
	_product_pick.position = Vector2(12, y)
	_product_pick.size = Vector2(body_w - 24, 32)
	if _product_pick.visible:
		y += 44.0
	else:
		y += 8.0
	_product_list.position = Vector2(12, y)
	_product_list.size = Vector2(body_w - 24, 120)
	var gap := 6.0
	var row_h := SQUARE + 2.0 + LABEL_H
	var shown: Array[int] = []
	for i in _squares.size():
		if _squares[i].visible:
			shown.append(i)
	var rows: Array = []
	var row: Array[int] = []
	var row_width := 0.0
	var max_row := body_w - 16.0
	for index in shown:
		var cell_w := _square_cell_width(index)
		var next_width := cell_w if row.is_empty() else row_width + gap + cell_w
		if not row.is_empty() and next_width > max_row:
			rows.append(row)
			row = []
			row_width = 0.0
			next_width = cell_w
		row.append(index)
		row_width = next_width
	if not row.is_empty() or rows.is_empty():
		rows.append(row)
	for row_i in rows.size():
		var indexes: Array = rows[row_i]
		var packed_width := 0.0
		for n in indexes.size():
			packed_width += _square_cell_width(int(indexes[n]))
			if n > 0:
				packed_width += gap
		var cell_x := roundf((body_w - packed_width) * 0.5)
		var cell_y := y + float(row_i) * (row_h + gap)
		for index_variant in indexes:
			var index := int(index_variant)
			var cell_w := _square_cell_width(index)
			var square := _squares[index]
			var label := _square_labels[index]
			var qty := _square_qtys[index]
			square.position = Vector2(cell_x, cell_y)
			square.size = Vector2(SQUARE, SQUARE)
			qty.position = Vector2(cell_x + SQUARE + 4.0, cell_y)
			qty.size = Vector2(maxf(0.0, cell_w - SQUARE - 4.0), SQUARE)
			qty.visible = square.visible and not qty.text.is_empty()
			label.position = Vector2(cell_x, cell_y + SQUARE + 2.0)
			label.size = Vector2(cell_w, LABEL_H)
			label.visible = true
			cell_x += cell_w + gap
	for i in _squares.size():
		if not _squares[i].visible:
			_square_labels[i].visible = false
			_square_qtys[i].visible = false
	y += float(rows.size()) * (row_h + gap) + 8.0
	var arrow_w := 28.0
	var output_gap := 8.0
	var output_w := arrow_w + output_gap + SQUARE
	var output_x := roundf((body_w - output_w) * 0.5)
	_output_arrow.position = Vector2(output_x, y)
	_output_arrow.size = Vector2(arrow_w, SQUARE)
	_output_arrow.queue_redraw()
	_product_square.position = Vector2(output_x + arrow_w + output_gap, y)
	_product_square.size = Vector2(SQUARE, SQUARE)
	y += SQUARE + 4.0
	## The product name sits under the output picture.
	_product_name.position = Vector2(12, y)
	_product_name.size = Vector2(body_w - 24, 40)
	y += 48.0
	var action_w := 160.0
	var action_x := roundf((body_w - action_w) * 0.5)
	_recipes.position = Vector2(action_x, y)
	_recipes.size = Vector2(action_w, 32)
	y += 52.0
	var toggle_w := 64.0
	var toggle_gap := 6.0
	var pair_w := toggle_w * 2.0 + toggle_gap
	var pair_x := roundf((body_w - pair_w) * 0.5)
	_once.position = Vector2(pair_x, y)
	_once.size = Vector2(toggle_w, 32)
	_forever.position = Vector2(pair_x + toggle_w + toggle_gap, y)
	_forever.size = Vector2(toggle_w, 32)
	y += 44.0
	var step_gap := 4.0
	var step_w := (toggle_w - step_gap) * 0.5
	_minus.position = Vector2(pair_x, y)
	_minus.size = Vector2(step_w, 12)
	_plus.position = Vector2(pair_x + step_w + step_gap, y)
	_plus.size = Vector2(step_w, 12)
	y += 28.0
	_start.position = Vector2(action_x, y)
	_start.size = Vector2(action_w, 32)
	y += 52.0
	_status.position = Vector2(12, y)
	_status.size = Vector2(body_w - 24, 24)
	_fit_body(body_w, y + 36.0)


func _rebuild_squares(for_kind: String, board: Dictionary, fills: Array) -> void:
	var slots := WorkshopRecipes.slots_for_board(for_kind, board, GameState.get_renown_level())
	var matched := WorkshopRecipes.match_board(for_kind, board)
	if not matched.is_empty():
		slots = WorkshopRecipes.slots_for(for_kind, matched)
	while _squares.size() < slots.size():
		var square := _square_panel("Ingredient%d" % _squares.size())
		var index := _squares.size()
		square.gui_input.connect(_on_square_input.bind(index))
		_body.add_child(square)
		var type_label := _label("Type%d" % _squares.size(), 10)
		type_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		type_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_body.add_child(type_label)
		_square_labels.append(type_label)
		var qty := _label("Qty%d" % _squares.size(), 26)
		qty.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_body.add_child(qty)
		_square_qtys.append(qty)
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
		var show_square := i < slots.size()
		square.visible = show_square
		_square_labels[i].visible = show_square
		_square_qtys[i].visible = show_square
		if not show_square:
			continue
		_square_labels[i].text = str(slots[i].get("label", ""))
		var count := int(slots[i].get("count", 1))
		_square_qtys[i].text = "x %d" % count if count > 1 else ""
		square.set_meta("count", count)
		_style_square(square, bool(slots[i].get("optional", false)))
		var icon := square.get_node("Icon") as TextureRect
		var filled := str(fills[i]) if i < fills.size() else ""
		icon.texture = ItemCatalog.get_icon(filled) if not filled.is_empty() else null
		icon.visible = not filled.is_empty()


func _refresh_product_square(board: Dictionary) -> void:
	var matched := WorkshopRecipes.match_board(kind, board)
	_shown_product = matched
	_product_icon.texture = ItemCatalog.get_icon(_shown_product) if not _shown_product.is_empty() else null
	_product_icon.visible = _product_icon.texture != null
	_product_unknown.visible = not _product_icon.visible


func _status_text(running: bool) -> String:
	return "Status: %s" % _status_word(kind, slot, running)


func _status_word(for_kind: String, for_slot: int, running: bool) -> String:
	if running and not GameState._craft_slot_empty(for_kind, for_slot):
		var left := 0.0
		match for_kind:
			"dry":
				left = GameState.drying_seconds_left(for_slot)
			"tincture":
				left = GameState.tincture_seconds_left(for_slot)
			"candle":
				left = GameState.candle_seconds_left(for_slot)
			_:
				left = GameState.table_recipe_seconds_left(for_kind, for_slot)
		if left > 0.0:
			return "In progress"
		return "Finished"
	if running and GameState.craft_waiting_for_ingredients(for_kind, for_slot):
		return "Waiting for ingredients"
	if running:
		return "Waiting"
	return "Idle"


## A matched recipe whose bag count ran short names that item. Anything else
## is the old mismatch line.
func _start_problem(for_kind: String = "", for_slot: int = -1) -> String:
	var use_kind := kind if for_kind.is_empty() else for_kind
	var use_slot := slot if for_slot < 0 else for_slot
	var board := GameState.get_craft_board(use_kind, use_slot)
	var fills: Array = WorkshopRecipes.expanded_fills(use_kind, board, GameState.get_renown_level())
	var recipe := WorkshopRecipes.match_board(use_kind, board)
	if not recipe.is_empty():
		var missing := WorkshopRecipes.missing_fills_text(fills)
		if not missing.is_empty():
			return missing
		if not bool(board.get("repeat", false)) and GameState.craft_count(use_kind, use_slot) <= 0:
			return "quantity is 0"
	return "Try different ingredients"


func _on_start() -> void:
	if GameState.craft_is_running(kind, slot):
		GameState.stop_craft(kind, slot)
		refresh()
		return
	if not GameState.request_craft_start(kind, slot):
		mismatch.emit(_start_problem())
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
	_raise_product_list()
	for child in _product_list.get_children():
		_product_list.remove_child(child)
		child.queue_free()
	for item_type in WorkshopRecipes.item_types(kind, GameState.get_renown_level()):
		var row := Button.new()
		row.text = str(item_type.get("label", ""))
		row.focus_mode = Control.FOCUS_NONE
		row.clip_text = true
		MiniGameTheme.style_wood_button(row, ProfileMenuTheme.palette())
		var type_id := str(item_type.get("id", ""))
		row.pressed.connect(func() -> void:
			if _scroll_dragged():
				return
			_choose_item_type(type_id)
		)
		_product_list.add_child(row)
	_raise_product_list()


## The open item-type list draws above Recipes, Start, and the count buttons.
func _raise_product_list() -> void:
	if _product_list == null or _body == null:
		return
	_body.move_child(_product_list, _body.get_child_count() - 1)


func _choose_item_type(item_type: String) -> void:
	_product_list.visible = false
	GameState.set_craft_item_type(kind, slot, item_type)
	refresh()


func _set_product_name(text: String) -> void:
	_product_name.text = "[center][u]%s[/u][/center]" % text


func _scroll_dragged() -> bool:
	return _scroll != null and _scroll.took_drag()


func _on_square_input(event: InputEvent, index: int) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if _scroll_dragged():
		return
	accept_event()
	var board := GameState.get_craft_board(kind, slot)
	var slots := WorkshopRecipes.slots_shown(kind, board, GameState.get_renown_level())
	if index < 0 or index >= slots.size():
		return
	ingredient_requested.emit(kind, slot, index, str(slots[index].get("type", "")))


func _on_product_square_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if _scroll_dragged():
		return
	if _shown_product.is_empty():
		return
	accept_event()
	guide_recipe_requested.emit(_shown_product)


func _step_button(node_name: String, text: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = ""
	button.focus_mode = Control.FOCUS_NONE
	button.clip_contents = false
	button.flat = true
	button.custom_minimum_size = Vector2.ZERO
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, empty)
	var glyph := Label.new()
	glyph.name = "Glyph"
	glyph.text = text
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	glyph.add_theme_font_size_override("font_size", 28)
	glyph.add_theme_color_override("font_color", Color.BLACK)
	glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glyph.offset_top = -8
	glyph.offset_bottom = 8
	button.add_child(glyph)
	return button


## Step grows while the button stays held: 1, then 5, 10, 100, and 1000.
static func hold_step(elapsed: float) -> int:
	if elapsed < 0.8:
		return 1
	if elapsed < 1.6:
		return 5
	if elapsed < 2.6:
		return 10
	if elapsed < 4.0:
		return 100
	return 1000


func _show_count(once: Button, minus: Button, plus: Button, for_kind: String, for_slot: int, repeat: bool) -> void:
	once.text = str(GameState.craft_count(for_kind, for_slot))
	var on := not repeat
	minus.disabled = not on
	plus.disabled = not on
	minus.modulate = Color.WHITE if on else Color(0.7, 0.7, 0.7)
	plus.modulate = Color.WHITE if on else Color(0.7, 0.7, 0.7)


func _begin_dry_hold(hook: int, dir: int) -> void:
	_begin_hold("dry", _dry_slot(hook), dir)


func _begin_hold(kind_name: String, slot_index: int, dir: int) -> void:
	var use_kind := kind if kind_name.is_empty() else kind_name
	var use_slot := slot if slot_index < 0 else slot_index
	if use_kind.is_empty() or use_slot < 0:
		return
	if bool(GameState.get_craft_board(use_kind, use_slot).get("repeat", false)):
		return
	_hold_kind = use_kind
	_hold_slot = use_slot
	_hold_dir = dir
	_hold_elapsed = 0.0
	_hold_wait = 0.45
	_hold_start_count = GameState.craft_count(use_kind, use_slot)
	_nudge_count(1)


func _end_hold() -> void:
	_hold_dir = 0
	_hold_kind = ""
	_hold_slot = -1


func _nudge_count(step: int) -> void:
	if _hold_dir == 0 or _hold_slot < 0:
		return
	var current := GameState.craft_count(_hold_kind, _hold_slot)
	GameState.set_craft_count(_hold_kind, _hold_slot, current + step * _hold_dir)
	refresh()


func _process(delta: float) -> void:
	if _hold_dir != 0 and _scroll_dragged():
		var kind_name := _hold_kind
		var slot_index := _hold_slot
		var start_count := _hold_start_count
		_end_hold()
		GameState.set_craft_count(kind_name, slot_index, start_count)
		refresh()
		return
	if _hold_dir == 0:
		return
	_hold_elapsed += delta
	_hold_wait -= delta
	if _hold_wait > 0.0:
		return
	_hold_wait = 0.18
	_nudge_count(hold_step(_hold_elapsed))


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
	var dash := Control.new()
	dash.name = "Dash"
	dash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dash.visible = false
	dash.draw.connect(_draw_optional_border.bind(dash))
	panel.add_child(dash)
	return panel


## Optional squares use a dashed border. Required squares keep the solid one.
func _style_square(square: Panel, optional: bool) -> void:
	var style := square.get_theme_stylebox("panel") as StyleBoxFlat
	if style != null:
		style.set_border_width_all(0 if optional else 2)
	var dash := square.get_node_or_null("Dash") as Control
	if dash != null:
		dash.visible = optional
		if optional:
			dash.queue_redraw()


func _draw_optional_border(dash: Control) -> void:
	var rect := Rect2(Vector2(1, 1), dash.size - Vector2(2, 2))
	var dash_len := 5.0
	var gap := 3.0
	_dash_line(dash, rect.position, Vector2(rect.end.x, rect.position.y), dash_len, gap)
	_dash_line(dash, Vector2(rect.end.x, rect.position.y), rect.end, dash_len, gap)
	_dash_line(dash, rect.end, Vector2(rect.position.x, rect.end.y), dash_len, gap)
	_dash_line(dash, Vector2(rect.position.x, rect.end.y), rect.position, dash_len, gap)


func _dash_line(dash: Control, from: Vector2, to: Vector2, dash_len: float, gap: float) -> void:
	var span := from.distance_to(to)
	if span <= 0.0:
		return
	var dir := (to - from) / span
	var at := 0.0
	while at < span:
		var stop := minf(at + dash_len, span)
		dash.draw_line(from + dir * at, from + dir * stop, INK, 2.0)
		at += dash_len + gap


func _build_dry_columns() -> void:
	for hook in 2:
		var column := {}
		var product_name := RichTextLabel.new()
		product_name.name = "DryName%d" % hook
		product_name.bbcode_enabled = true
		product_name.fit_content = false
		product_name.scroll_active = false
		product_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		product_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		product_name.add_theme_color_override("default_color", INK)
		product_name.add_theme_font_size_override("normal_font_size", 18)
		_body.add_child(product_name)
		column["name"] = product_name

		var square := _square_panel("DryIngredient%d" % hook)
		square.gui_input.connect(_on_dry_square_input.bind(hook))
		_body.add_child(square)
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.position = Vector2(6, 6)
		icon.size = Vector2(SQUARE - 12, SQUARE - 12)
		square.add_child(icon)
		var plus := Label.new()
		plus.name = "Plus"
		plus.text = "+"
		plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plus.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		plus.add_theme_font_size_override("font_size", 28)
		plus.add_theme_color_override("font_color", INK)
		square.add_child(plus)
		column["square"] = square

		var label := _label("DryType%d" % hook, 10)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body.add_child(label)
		column["label"] = label

		var arrow := OutputArrow.new()
		arrow.name = "DryArrow%d" % hook
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_body.add_child(arrow)
		column["arrow"] = arrow

		var product_square := _square_panel("DryProduct%d" % hook)
		product_square.gui_input.connect(_on_dry_product_input.bind(hook))
		_body.add_child(product_square)
		var product_icon := TextureRect.new()
		product_icon.name = "Icon"
		product_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		product_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		product_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		product_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		product_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		product_square.add_child(product_icon)
		var unknown := _unknown_mark("DryUnknown%d" % hook)
		product_square.add_child(unknown)
		column["product_square"] = product_square
		column["product_icon"] = product_icon
		column["unknown"] = unknown
		column["shown_product"] = ""

		var recipes := Button.new()
		recipes.name = "DryRecipes%d" % hook
		recipes.text = "Recipes"
		recipes.focus_mode = Control.FOCUS_NONE
		MiniGameTheme.style_wood_button(recipes, ProfileMenuTheme.palette())
		recipes.pressed.connect(func() -> void:
			if _scroll_dragged():
				return
			recipes_requested.emit(kind)
		)
		_body.add_child(recipes)
		column["recipes"] = recipes

		var once := _toggle_button("DryOnce%d" % hook, "1")
		var forever := _toggle_button("DryForever%d" % hook, "∞")
		once.pressed.connect(func() -> void:
			if _scroll_dragged():
				return
			_choose_dry_repeat(hook, false)
		)
		forever.pressed.connect(func() -> void:
			if _scroll_dragged():
				return
			_choose_dry_repeat(hook, true)
		)
		_body.add_child(once)
		_body.add_child(forever)
		column["once"] = once
		column["forever"] = forever
		var step_minus := _step_button("DryMinus%d" % hook, "-")
		var step_plus := _step_button("DryPlus%d" % hook, "+")
		step_minus.button_down.connect(_begin_dry_hold.bind(hook, -1))
		step_plus.button_down.connect(_begin_dry_hold.bind(hook, 1))
		step_minus.button_up.connect(_end_hold)
		step_plus.button_up.connect(_end_hold)
		_body.add_child(step_minus)
		_body.add_child(step_plus)
		column["minus"] = step_minus
		column["plus"] = step_plus

		var start := Button.new()
		start.name = "DryStart%d" % hook
		start.text = "Start"
		start.focus_mode = Control.FOCUS_NONE
		MiniGameTheme.style_wood_button(start, ProfileMenuTheme.palette())
		start.pressed.connect(func() -> void:
			if _scroll_dragged():
				return
			_on_dry_start(hook)
		)
		_body.add_child(start)
		column["start"] = start

		var status := _label("DryStatus%d" % hook, 13)
		_body.add_child(status)
		column["status"] = status
		_dry_columns.append(column)
	_set_dry_visible(false)


func _set_dry_visible(on: bool) -> void:
	for column in _dry_columns:
		for key in ["name", "square", "label", "arrow", "product_square", "recipes", "once", "forever", "minus", "plus", "start", "status"]:
			var node := column.get(key) as CanvasItem
			if node != null:
				node.visible = on


func _dry_slot(hook: int) -> int:
	return table * WorkshopCatalog.SLOTS_PER_TABLE + hook


func _refresh_dry() -> void:
	_product_name.visible = false
	_product_pick.visible = false
	_product_list.visible = false
	_product_square.visible = false
	_output_arrow.visible = false
	_recipes.visible = false
	_once.visible = false
	_forever.visible = false
	_minus.visible = false
	_plus.visible = false
	_start.visible = false
	_status.visible = false
	for square in _squares:
		square.visible = false
	for label in _square_labels:
		label.visible = false
	for qty in _square_qtys:
		qty.visible = false
	_set_dry_visible(true)
	for hook in _dry_columns.size():
		_refresh_dry_column(hook)


func _refresh_dry_column(hook: int) -> void:
	var column := _dry_columns[hook]
	var hook_slot := _dry_slot(hook)
	var board := GameState.get_craft_board("dry", hook_slot)
	var fills: Array = board.get("fills", [])
	var matched := WorkshopRecipes.match_board("dry", board)
	var product_name := column.get("name") as RichTextLabel
	product_name.text = "[center][u]%s[/u][/center]" % ("???" if matched.is_empty() else ItemCatalog.get_display_name(matched))
	var slots := WorkshopRecipes.slots_for_board("dry", board, GameState.get_renown_level())
	if not matched.is_empty():
		slots = WorkshopRecipes.slots_for("dry", matched)
	var label := column.get("label") as Label
	label.text = str(slots[0].get("label", "Plant")) if not slots.is_empty() else "Plant"
	var icon := (column.get("square") as Panel).get_node("Icon") as TextureRect
	var filled := str(fills[0]) if not fills.is_empty() else ""
	icon.texture = ItemCatalog.get_icon(filled) if not filled.is_empty() else null
	icon.visible = not filled.is_empty()
	var plus := (column.get("square") as Panel).get_node("Plus") as Label
	plus.visible = filled.is_empty()
	column["shown_product"] = matched
	var product_icon := column.get("product_icon") as TextureRect
	product_icon.texture = ItemCatalog.get_icon(matched) if not matched.is_empty() else null
	product_icon.visible = product_icon.texture != null
	(column.get("unknown") as Label).visible = not product_icon.visible
	var repeat := bool(board.get("repeat", false))
	_mark_toggle(column.get("once") as Button, not repeat)
	_mark_toggle(column.get("forever") as Button, repeat)
	_show_count(column.get("once") as Button, column.get("minus") as Button, column.get("plus") as Button, "dry", hook_slot, repeat)
	var running := GameState.craft_is_running("dry", hook_slot)
	(column.get("start") as Button).text = "Stop" if running else "Start"
	(column.get("status") as Label).text = "Status: %s" % _status_word("dry", hook_slot, running)


func _layout_dry(width: float, y: float) -> void:
	_product_name.visible = false
	_product_pick.visible = false
	_product_square.visible = false
	_output_arrow.visible = false
	_recipes.visible = false
	_once.visible = false
	_forever.visible = false
	_minus.visible = false
	_plus.visible = false
	_start.visible = false
	_status.visible = false
	for square in _squares:
		square.visible = false
	for label in _square_labels:
		label.visible = false
	for qty in _square_qtys:
		qty.visible = false
	_set_dry_visible(true)
	var gap := 8.0
	var column_w := (width - 24.0 - gap) * 0.5
	for hook in _dry_columns.size():
		var column := _dry_columns[hook]
		var x := 12.0 + float(hook) * (column_w + gap)
		var column_y := y
		var square := column.get("square") as Panel
		square.position = Vector2(x + roundf((column_w - SQUARE) * 0.5), column_y)
		square.size = Vector2(SQUARE, SQUARE)
		var label := column.get("label") as Label
		label.position = Vector2(x, column_y + SQUARE + 2.0)
		label.size = Vector2(column_w, LABEL_H)
		column_y += SQUARE + LABEL_H + 8.0
		var arrow_w := 24.0
		var output_gap := 6.0
		var output_w := arrow_w + output_gap + SQUARE
		var output_x := x + roundf((column_w - output_w) * 0.5)
		var arrow := column.get("arrow") as Control
		arrow.position = Vector2(output_x, column_y)
		arrow.size = Vector2(arrow_w, SQUARE)
		arrow.queue_redraw()
		var product_square := column.get("product_square") as Panel
		product_square.position = Vector2(output_x + arrow_w + output_gap, column_y)
		product_square.size = Vector2(SQUARE, SQUARE)
		column_y += SQUARE + 4.0
		## The dried product name sits under that hook's output picture.
		var product_name := column.get("name") as RichTextLabel
		product_name.position = Vector2(x, column_y)
		product_name.size = Vector2(column_w, 40)
		column_y += 44.0
		var action_w := minf(132.0, column_w)
		var action_x := x + roundf((column_w - action_w) * 0.5)
		var recipes := column.get("recipes") as Button
		recipes.position = Vector2(action_x, column_y)
		recipes.size = Vector2(action_w, 32)
		## Extra space under Recipes on the drying menu.
		column_y += 60.0
		var toggle_w := 48.0
		var toggle_gap := 6.0
		var pair_w := toggle_w * 2.0 + toggle_gap
		var pair_x := x + roundf((column_w - pair_w) * 0.5)
		var once := column.get("once") as Button
		var forever := column.get("forever") as Button
		once.position = Vector2(pair_x, column_y)
		once.size = Vector2(toggle_w, 32)
		forever.position = Vector2(pair_x + toggle_w + toggle_gap, column_y)
		forever.size = Vector2(toggle_w, 32)
		column_y += 44.0
		var step_gap := 4.0
		var step_w := (toggle_w - step_gap) * 0.5
		var minus := column.get("minus") as Button
		var plus := column.get("plus") as Button
		minus.position = Vector2(pair_x, column_y)
		minus.size = Vector2(step_w, 11)
		plus.position = Vector2(pair_x + step_w + step_gap, column_y)
		plus.size = Vector2(step_w, 11)
		column_y += 27.0
		var start := column.get("start") as Button
		start.position = Vector2(action_x, column_y)
		start.size = Vector2(action_w, 32)
		column_y += 50.0
		var status := column.get("status") as Label
		status.position = Vector2(x, column_y)
		status.size = Vector2(column_w, 22)
		column_y += 34.0
	_fit_body(width, y + 8.0)
	for hook in _dry_columns.size():
		var status := _dry_columns[hook].get("status") as Label
		_fit_body(width, status.position.y + status.size.y + 12.0)


func _fit_body(width: float, height: float) -> void:
	_body.custom_minimum_size = Vector2(width, height)
	_body.size = Vector2(width, height)


func _on_dry_start(hook: int) -> void:
	var hook_slot := _dry_slot(hook)
	if GameState.craft_is_running("dry", hook_slot):
		GameState.stop_craft("dry", hook_slot)
		refresh()
		return
	if not GameState.request_craft_start("dry", hook_slot):
		mismatch.emit(_start_problem("dry", hook_slot))
	refresh()


func _choose_dry_repeat(hook: int, repeat: bool) -> void:
	GameState.set_craft_repeat("dry", _dry_slot(hook), repeat)
	refresh()


func _on_dry_square_input(event: InputEvent, hook: int) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if _scroll_dragged():
		return
	accept_event()
	var hook_slot := _dry_slot(hook)
	var board := GameState.get_craft_board("dry", hook_slot)
	var slots := WorkshopRecipes.slots_shown("dry", board, GameState.get_renown_level())
	if slots.is_empty():
		return
	ingredient_requested.emit("dry", hook_slot, 0, str(slots[0].get("type", "plant")))


func _on_dry_product_input(event: InputEvent, hook: int) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if _scroll_dragged():
		return
	var shown := str(_dry_columns[hook].get("shown_product", ""))
	if shown.is_empty():
		return
	accept_event()
	guide_recipe_requested.emit(shown)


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


func _unknown_mark(node_name: String) -> Label:
	var mark := _label(node_name, 22)
	mark.text = "?"
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return mark


func _square_cell_width(index: int) -> float:
	if index < 0 or index >= _square_qtys.size() or _square_qtys[index].text.is_empty():
		return 62.0
	return SQUARE + 4.0 + 56.0


## Same back arrow as the item lists, on the left of the station name.
func _place_back_and_title(width: float) -> void:
	var back_size := _back.custom_minimum_size
	if back_size.x <= 0.0 or back_size.y <= 0.0:
		back_size = Vector2(36, 36)
	_back.position = Vector2(8, 4)
	_back.size = back_size
	var side := back_size.x + 8.0
	_title.position = Vector2(side, 6)
	_title.size = Vector2(maxf(0.0, width - side * 2.0), 36)


func _label(node_name: String, font_size: int) -> Label:
	var label := Label.new()
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
