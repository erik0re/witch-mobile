class_name GuidePanel
extends PanelContainer
## In-game guide opened from the question-mark button on the home menu.
## The first page is a table of contents. A topic opens its article.
## Mini games opens a list, and each game opens its instructions.
## Every page has a back arrow: an article returns to the contents,
## a game returns to the game list, and the contents returns to the menu.

signal back_requested

const TITLE_FONT_SIZE := 26
const BODY_FONT_SIZE := 16
## Recipe cards added per frame while the guide list is filling.
const RECIPE_BUDGET_USEC := 4000
## Long recipe lists keep only the cards near the visible area.
const RECIPE_VIRTUAL_AFTER := 20
const RECIPE_BUFFER := 6

var _page := "toc"
var _topic := ""
var _game := ""
var _table := ""
var _focus_recipe := ""
var _recipes_from_table := false
var _from_table_menu := false
var _title: Label
var _scroll: DragScrollContainer
var _list: VBoxContainer
var _page_list: VBoxContainer
var _recipe_list: VBoxContainer
var _recipe_cache_level := -1
var _recipe_cache_found := -1
var _recipe_build_ids: Array[String] = []
var _recipe_build_index := 0
var _recipe_building := false
var _recipe_sorting := false
var _recipe_sort_ids: Array[String] = []
var _recipe_sort_keys: Array = []
var _recipe_sort_index := 0
var _recipe_made_count := 0
var _recipe_sort_task := -1
var _recipe_virtual := false
var _recipe_top: Control
var _recipe_bot: Control
var _recipe_win_start := 0
var _recipe_win_end := 0
var _recipe_scroll := -1
var _recipe_view := -1.0
var _recipe_row_h := 56.0
var _recipe_header_h := 0.0
var _source_card: PanelContainer
var _source_title: Label
var _source_body: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(true)
	MiniGameTheme.style_paper_outline(self, 8.0)
	var palette := ProfileMenuTheme.palette()

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)
	var back := PlayerProfileMenu.make_back_arrow()
	back.pressed.connect(_on_back)
	header.add_child(back)
	_title = Label.new()
	_title.name = "Title"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.clip_text = true
	_title.custom_minimum_size.x = 0
	_title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	_title.add_theme_color_override("font_color", palette.title)
	header.add_child(_title)
	var balance := Control.new()
	balance.custom_minimum_size.x = back.custom_minimum_size.x
	balance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(balance)

	_scroll = DragScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	vbox.add_child(_scroll)

	_page_list = _make_list("GuideList")
	_recipe_list = _make_list("RecipeList")
	_recipe_list.visible = false
	_list = _page_list
	_scroll.add_child(_page_list)
	_scroll.add_child(_recipe_list)
	_source_card = PanelContainer.new()
	_source_card.name = "SourcePopup"
	_source_card.visible = false
	_source_card.mouse_filter = Control.MOUSE_FILTER_STOP
	MiniGameTheme.style_paper_card(_source_card, palette)
	vbox.add_child(_source_card)
	var source_margin := MarginContainer.new()
	source_margin.add_theme_constant_override("margin_left", 10)
	source_margin.add_theme_constant_override("margin_right", 10)
	source_margin.add_theme_constant_override("margin_top", 8)
	source_margin.add_theme_constant_override("margin_bottom", 8)
	_source_card.add_child(source_margin)
	var source_box := VBoxContainer.new()
	source_box.add_theme_constant_override("separation", 4)
	source_margin.add_child(source_box)
	_source_title = Label.new()
	_source_title.name = "SourceTitle"
	_source_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_source_title.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	_source_title.add_theme_color_override("font_color", palette.title)
	source_box.add_child(_source_title)
	_source_body = Label.new()
	_source_body.name = "SourceBody"
	_source_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_source_body.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	_source_body.add_theme_color_override("font_color", palette.text)
	source_box.add_child(_source_body)
	var close := Button.new()
	close.text = "Close"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(_hide_source)
	MiniGameTheme.style_paper_button(close, palette)
	source_box.add_child(close)
	if not GameState.circle_buff_changed.is_connected(_on_buffs_changed):
		GameState.circle_buff_changed.connect(_on_buffs_changed)


## Opens on the table of contents. Called when the menu button is pressed.
## Opens the recipes this table has discovered.
func open_table_recipes(kind: String) -> void:
	_from_table_menu = true
	_page = "workshop_table"
	_topic = "workshop"
	_table = kind
	_focus_recipe = ""
	_recipes_from_table = false
	_fill()


## Opens one recipe, including one the output square just matched.
func open_recipe(recipe_id: String) -> void:
	_from_table_menu = true
	_open_recipe_from_table(recipe_id)


func refresh() -> void:
	_page = "toc"
	_topic = ""
	_game = ""
	_table = ""
	_focus_recipe = ""
	_recipes_from_table = false
	_from_table_menu = false
	_fill()


func _on_buffs_changed() -> void:
	if visible and _page == "topic" and _topic == "buffs":
		_fill()


func _on_back() -> void:
	if _source_card != null and _source_card.visible:
		_hide_source()
		return
	if _page == "game":
		_page = "games"
		_game = ""
		_fill()
		return
	if _page == "workshop_table":
		if _from_table_menu:
			_from_table_menu = false
			back_requested.emit()
			return
		_page = "topic"
		_topic = "workshop"
		_table = ""
		_fill()
		return
	if _page == "topic" and _topic == "recipes" and _recipes_from_table:
		_page = "workshop_table"
		_topic = "workshop"
		_focus_recipe = ""
		_recipes_from_table = false
		_fill()
		return
	if _page == "games" or _page == "topic":
		_page = "toc"
		_topic = ""
		_table = ""
		_focus_recipe = ""
		_recipes_from_table = false
		_fill()
		return
	back_requested.emit()


func _make_list(node_name: String) -> VBoxContainer:
	var list := VBoxContainer.new()
	list.name = node_name
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	return list


## Recipes stay in their own list so opening one does not rebuild every card.
func _show_scroll_list(recipes: bool) -> void:
	_page_list.visible = not recipes
	_recipe_list.visible = recipes
	_list = _recipe_list if recipes else _page_list


func _fill() -> void:
	if _page_list == null:
		return
	var recipes_page := _page == "topic" and _topic == "recipes"
	_show_scroll_list(recipes_page)
	_list.modulate.a = 1.0
	_hide_source()
	if recipes_page:
		_ensure_recipe_cache()
		_set_title(_topic_title(_topic))
		return
	var old := _list.get_children()
	for child in old:
		_list.remove_child(child)
		child.queue_free()
	match _page:
		"topic":
			_set_title(_topic_title(_topic))
			if _topic == "plants":
				_fill_found(FieldGuide.available_plants(), "No plants are available yet.")
			elif _topic == "stones":
				_fill_found(FieldGuide.available_stones(), "No stones are available yet.")
			elif _topic == "recipes":
				_fill_recipes()
			elif _topic == "workshop":
				_fill_workshop()
			elif _topic == "achievements":
				_fill_achievements()
			else:
				_add_body(GuideCatalog.topic_body(_topic))
		"workshop_table":
			_set_title(WorkshopStations.table_name(_table))
			_fill_table_recipes()
		"games":
			_set_title("Mini games")
			for game in GuideCatalog.games():
				_add_link(str(game["title"]), _open_game.bind(str(game["id"])))
		"game":
			_set_title(_game_title(_game))
			_add_body(GuideCatalog.game_body(_game_theme(_game)))
		_:
			_set_title("Guide")
			for topic in GuideCatalog.topics_for(GameState.get_renown_level()):
				_add_link(str(topic["title"]), _open_topic.bind(str(topic["id"])))
	_keep_panel_size()


## Stay inside the same panel size the home menu uses.
func _keep_panel_size() -> void:
	if not is_inside_tree():
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var want := MenuPanelLayout.layout_size(viewport_size)
	if size != want:
		size = want


func _open_topic(id: String) -> void:
	if id == "minigames":
		_page = "games"
	else:
		_page = "topic"
		_topic = id
	_table = ""
	_focus_recipe = ""
	_recipes_from_table = false
	_fill()


func _open_game(id: String) -> void:
	_page = "game"
	_game = id
	_fill()


func _fill_found(ids: Array[String], empty_text: String) -> void:
	if ids.is_empty():
		_add_body(empty_text)
		return
	for item_id in ids:
		_add_found_row(item_id)


func _fill_workshop() -> void:
	_add_body(GuideCatalog.topic_body("workshop"))
	var tables := FieldGuide.workshop_tables()
	if tables.is_empty():
		_add_body("No workshop tables are open yet.")
		return
	for kind in tables:
		_add_link(WorkshopStations.table_name(kind), _open_workshop_table.bind(kind))
	_preload_recipes()


func _open_workshop_table(kind: String) -> void:
	_page = "workshop_table"
	_topic = "workshop"
	_table = kind
	_fill()
	_preload_recipes()


func _fill_table_recipes() -> void:
	var ids := FieldGuide.discovered_recipes_for_table(_table)
	if ids.is_empty():
		_add_body("No recipes discovered on this table yet.")
		return
	for recipe_id in ids:
		_add_link(ItemCatalog.get_display_name(recipe_id), _open_recipe_from_table.bind(recipe_id))


## Opens the recipes page on this recipe, with its ingredients showing.
func _open_recipe_from_table(recipe_id: String) -> void:
	_page = "topic"
	_topic = "recipes"
	_focus_recipe = recipe_id
	_recipes_from_table = true
	_ensure_recipe_cache()
	_fill()
	## Keep the recipes page hidden until the open cell is scrolled into place.
	_list.modulate.a = 0.0
	_reveal_recipe(recipe_id)
	_settle_recipe(recipe_id)


func _reveal_recipe(recipe_id: String) -> void:
	if _topic != "recipes" or _focus_recipe != recipe_id:
		return
	_collapse_recipe_details()
	var card := _list.get_node_or_null("Recipe_%s" % recipe_id) as Control
	if card == null:
		return
	var detail := card.find_child("RecipeDetail", true, false) as VBoxContainer
	if detail != null and not detail.visible:
		_toggle_recipe(recipe_id)
	_scroll_recipe_into_view(card)


## After the first layout, refit chips to the real card width and correct the scroll.
func _settle_recipe(recipe_id: String) -> void:
	await get_tree().process_frame
	if _topic != "recipes" or _focus_recipe != recipe_id:
		_list.modulate.a = 1.0
		return
	var card := _list.get_node_or_null("Recipe_%s" % recipe_id) as Control
	while card == null and _recipe_building:
		await get_tree().process_frame
		if _topic != "recipes" or _focus_recipe != recipe_id:
			_list.modulate.a = 1.0
			return
		card = _list.get_node_or_null("Recipe_%s" % recipe_id) as Control
	if card == null:
		_list.modulate.a = 1.0
		return
	var detail := card.find_child("RecipeDetail", true, false) as VBoxContainer
	if detail != null:
		_refit_recipe_detail(detail)
	if _scroll != null:
		_scroll.scroll_horizontal = 0
		_scroll.ensure_control_visible(card)
		_scroll.scroll_horizontal = 0
	_list.modulate.a = 1.0


func _collapse_recipe_details() -> void:
	for child in _list.get_children():
		var detail := child.find_child("RecipeDetail", true, false) as CanvasItem
		if detail != null:
			detail.visible = false


## Jump before the next draw, using each row's minimum height.
func _scroll_recipe_into_view(card: Control) -> void:
	if _scroll == null or card == null:
		return
	if _recipe_virtual:
		var recipe_id := str(card.name).trim_prefix("Recipe_")
		var index := _recipe_build_ids.find(recipe_id)
		if index >= 0:
			_scroll.scroll_horizontal = 0
			_scroll.scroll_vertical = int(_recipe_header_h + float(index) * _recipe_stride())
			return
	var y := 0.0
	var separation := float(_list.get_theme_constant("separation"))
	for child in _list.get_children():
		if child == card:
			break
		var row := child as Control
		if row == null:
			continue
		var height := row.size.y
		if height <= 1.0:
			height = row.get_combined_minimum_size().y
		y += height + separation
	_scroll.scroll_horizontal = 0
	_scroll.scroll_vertical = int(y)


func _fill_recipes() -> void:
	_ensure_recipe_cache()


func _recipe_cache_current() -> bool:
	return (
		_recipe_cache_level == GameState.get_renown_level()
		and _recipe_cache_found == GameState.discovered_recipes.size()
	)


func _recipe_cache_ready() -> bool:
	return _recipe_cache_current() and not _recipe_building and _recipe_list != null and _recipe_list.get_child_count() > 0


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _recipe_virtual and _recipe_list != null and _recipe_list.visible:
		if _recipe_building or _scroll.scroll_vertical != _recipe_scroll or not is_equal_approx(_scroll.size.y, _recipe_view):
			_recipe_building = true
			_build_recipe_budget()
	elif _recipe_building:
		_build_recipe_budget()


func _preload_recipes() -> void:
	if _recipe_cache_ready() or _recipe_building:
		return
	_begin_recipe_cache()
	_build_recipe_budget()


func _ensure_recipe_cache() -> void:
	if _recipe_cache_ready():
		return
	if not _recipe_building:
		_begin_recipe_cache()
	_build_recipe_budget()


func _begin_recipe_cache() -> void:
	if _recipe_sort_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_recipe_sort_task)
		_recipe_sort_task = -1
	_recipe_building = false
	_recipe_virtual = false
	_recipe_top = null
	_recipe_bot = null
	_recipe_win_start = 0
	_recipe_win_end = 0
	_recipe_scroll = -1
	_recipe_view = -1.0
	_recipe_build_ids.clear()
	_recipe_build_index = 0
	_recipe_sorting = false
	_recipe_sort_ids.clear()
	_recipe_sort_keys.clear()
	_recipe_sort_index = 0
	_recipe_made_count = 0
	_recipe_sort_task = -1
	for child in _recipe_list.get_children():
		_recipe_list.remove_child(child)
		child.queue_free()
	var ids: Array[String] = GameState.discovered_recipes.duplicate()
	if not _focus_recipe.is_empty() and _focus_recipe not in ids:
		ids.append(_focus_recipe)
	_recipe_cache_level = GameState.get_renown_level()
	_recipe_cache_found = GameState.discovered_recipes.size()
	if ids.is_empty():
		var body := RichTextLabel.new()
		body.name = "GuideBody"
		body.bbcode_enabled = false
		body.scroll_active = false
		body.fit_content = true
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_theme_font_size_override("normal_font_size", BODY_FONT_SIZE)
		body.add_theme_color_override("default_color", ProfileMenuTheme.palette().text)
		body.text = "No recipes discovered yet. Make one at a workshop table."
		_recipe_list.add_child(body)
		return
	_recipe_sort_ids = ids
	_recipe_sorting = true
	_recipe_building = true


func _sort_recipe_keys() -> void:
	_recipe_sort_keys.sort_custom(func(a: Array, b: Array) -> bool:
		var compared := str(a[0]).nocasecmp_to(str(b[0]))
		if compared == 0:
			return str(a[1]) < str(b[1])
		return compared < 0
	)


func _finish_recipe_sort() -> void:
	var ids: Array[String] = []
	for pair in _recipe_sort_keys:
		ids.append(str(pair[1]))
	_recipe_sort_keys.clear()
	_recipe_sort_ids.clear()
	_recipe_sorting = false
	var previous := _list
	_list = _recipe_list
	_add_recipe_progress(_recipe_made_count, ids.size())
	_list = previous
	_recipe_build_ids = ids
	if ids.size() > RECIPE_VIRTUAL_AFTER:
		_begin_recipe_virtual()


func _begin_recipe_virtual() -> void:
	_recipe_virtual = true
	_recipe_top = _make_recipe_pad("RecipeTopPad")
	_recipe_bot = _make_recipe_pad("RecipeBotPad")
	_recipe_list.add_child(_recipe_top)
	_recipe_list.add_child(_recipe_bot)
	_recipe_win_start = -1
	_recipe_win_end = -1
	_measure_recipe_header()
	if not _focus_recipe.is_empty() and _scroll != null:
		var index := _recipe_build_ids.find(_focus_recipe)
		if index >= 0:
			_scroll.scroll_vertical = int(_recipe_header_h + float(index) * _recipe_stride())


func _make_recipe_pad(pad_name: String) -> Control:
	var pad := Control.new()
	pad.name = pad_name
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.visible = false
	return pad


func _recipe_stride() -> float:
	var separation := 8.0
	if _recipe_list != null:
		separation = float(_recipe_list.get_theme_constant("separation"))
	return _recipe_row_h + separation


func _measure_recipe_header() -> void:
	var separation := 8.0
	if _recipe_list != null:
		separation = float(_recipe_list.get_theme_constant("separation"))
	var height := 0.0
	for child in _recipe_list.get_children():
		if child == _recipe_top:
			break
		var row := child as Control
		if row == null or not row.visible:
			continue
		var row_h := row.size.y
		if row_h <= 1.0:
			row_h = row.get_combined_minimum_size().y
		height += row_h + separation
	_recipe_header_h = height


func _measure_recipe_row() -> void:
	if _recipe_list == null:
		return
	for child in _recipe_list.get_children():
		if not str(child.name).begins_with("Recipe_"):
			continue
		var row := child as Control
		if row == null:
			continue
		var detail := row.find_child("RecipeDetail", true, false) as CanvasItem
		if detail != null and detail.visible:
			continue
		var row_h := row.size.y
		if row_h <= 1.0:
			row_h = row.get_combined_minimum_size().y
		if row_h > 1.0:
			_recipe_row_h = row_h
			return


func _build_recipe_budget() -> void:
	if not _recipe_building:
		return
	var deadline := Time.get_ticks_usec() + RECIPE_BUDGET_USEC
	if _recipe_sorting:
		while _recipe_sort_index < _recipe_sort_ids.size():
			var recipe_id := _recipe_sort_ids[_recipe_sort_index]
			_recipe_sort_index += 1
			_recipe_sort_keys.append([ItemCatalog.get_display_name(recipe_id), recipe_id])
			if FieldGuide.recipe_made(recipe_id):
				_recipe_made_count += 1
			if Time.get_ticks_usec() >= deadline:
				return
		if _recipe_sort_task < 0:
			_recipe_sort_task = WorkerThreadPool.add_task(_sort_recipe_keys)
			return
		if not WorkerThreadPool.is_task_completed(_recipe_sort_task):
			return
		WorkerThreadPool.wait_for_task_completion(_recipe_sort_task)
		_recipe_sort_task = -1
		_finish_recipe_sort()
		if Time.get_ticks_usec() >= deadline:
			return
	if _recipe_virtual:
		_sync_recipe_window(deadline)
		return
	var previous := _list
	_list = _recipe_list
	while _recipe_build_index < _recipe_build_ids.size():
		var recipe_id := _recipe_build_ids[_recipe_build_index]
		_add_recipe_row(recipe_id, FieldGuide.recipe_made(recipe_id))
		_recipe_build_index += 1
		if Time.get_ticks_usec() >= deadline:
			break
	_list = previous
	if _recipe_build_index >= _recipe_build_ids.size():
		_recipe_building = false


func _sync_recipe_window(deadline: int) -> void:
	_measure_recipe_header()
	_measure_recipe_row()
	var span := _recipe_visible_span()
	if span.x != _recipe_win_start or span.y != _recipe_win_end:
		_recipe_win_start = span.x
		_recipe_win_end = span.y
		_apply_recipe_pads()
		_drop_recipe_outside()
	if _scroll != null:
		_recipe_scroll = _scroll.scroll_vertical
		_recipe_view = _scroll.size.y
	var previous := _list
	_list = _recipe_list
	for index in range(_recipe_win_start, _recipe_win_end):
		var recipe_id := _recipe_build_ids[index]
		if _recipe_list.get_node_or_null("Recipe_%s" % recipe_id) != null:
			continue
		_add_recipe_row(recipe_id, FieldGuide.recipe_made(recipe_id))
		var card := _recipe_list.get_node_or_null("Recipe_%s" % recipe_id) as Control
		if card != null and _recipe_bot != null:
			_recipe_list.move_child(card, _recipe_bot.get_index())
		if Time.get_ticks_usec() >= deadline:
			_list = previous
			return
	_list = previous
	_recipe_building = false


func _recipe_visible_span() -> Vector2i:
	var count := _recipe_build_ids.size()
	if count <= 0:
		return Vector2i(0, 0)
	var stride := _recipe_stride()
	if stride < 1.0:
		stride = 1.0
	var view := 640.0
	var scroll_y := 0.0
	if _scroll != null:
		if _scroll.size.y >= 8.0:
			view = _scroll.size.y
		scroll_y = float(_scroll.scroll_vertical)
	var y := scroll_y - _recipe_header_h
	var first := 0
	if y > 0.0:
		first = int(floor(y / stride))
	first = maxi(0, first - RECIPE_BUFFER)
	var visible_rows := int(ceil(view / stride)) + 1
	var last := mini(count, first + visible_rows + RECIPE_BUFFER * 2)
	var need := visible_rows + RECIPE_BUFFER * 2
	if last - first < need:
		first = maxi(0, last - need)
	return Vector2i(first, last)


func _apply_recipe_pads() -> void:
	if _recipe_top == null or _recipe_bot == null:
		return
	var separation := float(_recipe_list.get_theme_constant("separation"))
	var stride := _recipe_stride()
	var count := _recipe_build_ids.size()
	if _recipe_win_start <= 0:
		_recipe_top.visible = false
		_recipe_top.custom_minimum_size.y = 0.0
	else:
		_recipe_top.visible = true
		_recipe_top.custom_minimum_size.y = maxf(0.0, float(_recipe_win_start) * stride - separation)
	var below := count - _recipe_win_end
	if below <= 0:
		_recipe_bot.visible = false
		_recipe_bot.custom_minimum_size.y = 0.0
	else:
		_recipe_bot.visible = true
		_recipe_bot.custom_minimum_size.y = maxf(0.0, float(below) * stride - separation)


func _drop_recipe_outside() -> void:
	for child in _recipe_list.get_children():
		var node_name := str(child.name)
		if not node_name.begins_with("Recipe_"):
			continue
		var recipe_id := node_name.trim_prefix("Recipe_")
		var index := _recipe_build_ids.find(recipe_id)
		if index < _recipe_win_start or index >= _recipe_win_end:
			_recipe_list.remove_child(child)
			child.queue_free()


## Share of the recipes this renown can make that have been made at least once.
func _add_recipe_progress(made: int, total: int) -> void:
	var palette := ProfileMenuTheme.palette()
	var percent := 0
	if total > 0:
		percent = int(round(100.0 * float(made) / float(total)))
	var caption := Label.new()
	caption.name = "RecipeProgressLabel"
	caption.text = "Made %d of %d" % [made, total]
	caption.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	caption.add_theme_color_override("font_color", palette.title)
	_list.add_child(caption)
	var bar := ProgressBar.new()
	bar.name = "RecipeProgress"
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = float(percent)
	bar.show_percentage = true
	bar.custom_minimum_size = Vector2(0, 22)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.72, 0.66, 0.56, 0.9)
	back.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = palette.gold
	fill.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_color_override("font_color", palette.title)
	bar.add_theme_font_size_override("font_size", 13)
	_list.add_child(bar)


func _add_found_row(item_id: String) -> void:
	var box := _begin_card("Found_%s" % item_id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	row.add_child(_item_icon(item_id))
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 2)
	row.add_child(text)
	var item_name := Label.new()
	item_name.text = ItemCatalog.get_display_name(item_id)
	item_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item_name.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	item_name.add_theme_color_override("font_color", ProfileMenuTheme.palette().title)
	text.add_child(item_name)
	var where := Label.new()
	where.name = "Where"
	where.text = FieldGuide.source_of(item_id)
	where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	where.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	where.add_theme_color_override("font_color", ProfileMenuTheme.palette().text)
	text.add_child(where)
	_list.add_child(box.get_parent())


func _add_recipe_row(recipe_id: String, made: bool) -> void:
	var box := _begin_card("Recipe_%s" % recipe_id)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	box.add_child(column)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	column.add_child(name_row)
	var recipe_name := Button.new()
	recipe_name.name = "RecipeName"
	recipe_name.text = ItemCatalog.get_display_name(recipe_id)
	recipe_name.alignment = HORIZONTAL_ALIGNMENT_LEFT
	recipe_name.focus_mode = Control.FOCUS_NONE
	recipe_name.flat = true
	recipe_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	recipe_name.clip_text = true
	recipe_name.custom_minimum_size = Vector2(0, 32)
	recipe_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recipe_name.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	var ink := ProfileMenuTheme.palette().title
	recipe_name.add_theme_color_override("font_color", ink)
	recipe_name.add_theme_color_override("font_hover_color", ink)
	recipe_name.add_theme_color_override("font_pressed_color", ink)
	recipe_name.add_theme_color_override("font_focus_color", ink)
	var bare := StyleBoxEmpty.new()
	recipe_name.add_theme_stylebox_override("normal", bare)
	recipe_name.add_theme_stylebox_override("hover", bare)
	recipe_name.add_theme_stylebox_override("pressed", bare)
	recipe_name.add_theme_stylebox_override("focus", bare)
	recipe_name.pressed.connect(func() -> void:
		if _scroll != null and _scroll.took_drag():
			return
		_toggle_recipe(recipe_id)
	)
	name_row.add_child(recipe_name)
	if made:
		## Keep the wrapped name clear of the corner star.
		var star_gap := Control.new()
		star_gap.custom_minimum_size = Vector2(16, 0)
		star_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_row.add_child(star_gap)
		_add_made_star(box.get_parent() as Control)
	var detail := VBoxContainer.new()
	detail.name = "RecipeDetail"
	detail.visible = false
	detail.add_theme_constant_override("separation", 6)
	column.add_child(detail)
	_list.add_child(box.get_parent())


## Opens the full recipe under its name, or closes it if it is already open.
func _toggle_recipe(recipe_id: String) -> void:
	var card := _list.get_node_or_null("Recipe_%s" % recipe_id)
	if card == null:
		return
	var detail := card.find_child("RecipeDetail", true, false) as VBoxContainer
	if detail == null:
		return
	if detail.visible:
		detail.visible = false
		if _recipe_virtual:
			_recipe_building = true
		return
	if detail.get_child_count() == 0:
		_fill_recipe_detail(detail, recipe_id)
	else:
		_refit_recipe_detail(detail)
	detail.visible = true
	if _recipe_virtual:
		_recipe_building = true


func _fill_recipe_detail(detail: VBoxContainer, recipe_id: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	detail.add_child(row)
	row.add_child(_item_icon(recipe_id))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(flow)
	var palette := ProfileMenuTheme.palette()
	for group in FieldGuide.ingredients_of(recipe_id):
		var item_id := str(group["id"])
		var button := Button.new()
		button.name = "Ingredient_%s" % item_id.replace(":", "_")
		button.text = FieldGuide.ingredient_label(item_id, int(group["count"]))
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.custom_minimum_size.y = 36
		button.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
		button.add_theme_color_override("font_color", Color(0.36, 0.16, 0.55))
		button.add_theme_color_override("font_hover_color", Color(0.5, 0.22, 0.72))
		button.add_theme_color_override("font_pressed_color", Color(0.28, 0.1, 0.42))
		MiniGameTheme.style_paper_button(button, palette)
		_fit_ingredient_button(button, detail)
		button.pressed.connect(func() -> void:
			if _scroll != null and _scroll.took_drag():
				return
			_show_source(item_id)
		)
		flow.add_child(button)


## Ingredient chips stay inside the recipe card. A label wider than the
## remaining row wraps instead of pushing the card past the popup.
func _fit_ingredient_button(button: Button, detail: Control) -> void:
	var natural := _ingredient_button_width(button)
	var limit := _recipe_flow_width(detail)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.clip_text = true
	if limit > 0.0 and natural > limit:
		button.custom_minimum_size.x = limit
	else:
		button.custom_minimum_size.x = natural


## Full chip width, including the paper padding around the label.
func _ingredient_button_width(button: Button) -> float:
	var font := button.get_theme_font("font")
	var font_size := button.get_theme_font_size("font_size")
	var text_w := 0.0
	if font != null:
		text_w = font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pad := 8.0
	var style := button.get_theme_stylebox("normal")
	if style != null:
		pad = style.content_margin_left + style.content_margin_right
	return ceilf(text_w + pad + 4.0)


## Re-measure chips that were sized before the recipe card had its final width.
func _refit_recipe_detail(detail: Control) -> void:
	if detail == null:
		return
	for button in detail.find_children("*", "Button", true, false):
		_fit_ingredient_button(button as Button, detail)


## Width left for ingredient chips beside the recipe icon.
func _recipe_flow_width(detail: Control) -> float:
	var card := detail
	while card != null and not str(card.name).begins_with("Recipe_"):
		card = card.get_parent() as Control
	var width := 0.0
	if card != null and card.size.x > 1.0:
		width = card.size.x
	elif _list != null and _list.size.x > 1.0:
		width = _list.size.x
	## A card that already overflowed must not be used as the chip limit.
	var stable := _stable_recipe_card_width()
	if stable > 1.0 and (width <= 1.0 or width > stable):
		width = stable
	elif _scroll != null and _scroll.size.x > 1.0:
		var room := _scroll.size.x
		if _list != null and _list.size.x > 1.0:
			room = minf(room, _list.size.x)
		if width <= 1.0 or width > room:
			width = room
	if card != null:
		var style := card.get_theme_stylebox("panel")
		if style != null:
			width -= style.content_margin_left + style.content_margin_right
	width -= 16.0
	return maxf(64.0, width - 48.0 - 10.0)


## Card width after the guide popup has its usual scrollbar. Used before layout.
func _stable_recipe_card_width() -> float:
	if size.x <= 1.0:
		return 0.0
	return size.x - 104.0


## A gold star in the top-right corner of a recipe that has been made.
func _add_made_star(card: Control) -> void:
	if card == null:
		return
	var star := Control.new()
	star.name = "MadeStar"
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star.draw.connect(func() -> void:
		var center := Vector2(star.size.x - 16.0, 16.0)
		star.draw_colored_polygon(_star_points(center, 7.0), ProfileMenuTheme.palette().gold)
	)
	star.resized.connect(star.queue_redraw)
	card.add_child(star)


func _star_points(center: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		var angle := -PI * 0.5 + float(i) * PI / 5.0
		var reach := radius if i % 2 == 0 else radius * 0.42
		points.append(center + Vector2(cos(angle), sin(angle)) * reach)
	return points


func _begin_card(node_name: String) -> MarginContainer:
	var card := PanelContainer.new()
	card.name = node_name
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MiniGameTheme.style_paper_card(card, ProfileMenuTheme.palette())
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	card.add_child(margin)
	return margin


func _item_icon(item_id: String) -> TextureRect:
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(48, 48)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = ItemCatalog.get_icon(item_id)
	return icon


func _show_source(item_id: String) -> void:
	if _source_card == null:
		return
	_source_title.text = FieldGuide.ingredient_label(item_id, 1)
	_source_body.text = FieldGuide.source_of(item_id)
	_source_card.visible = true


func _hide_source() -> void:
	if _source_card != null:
		_source_card.visible = false


func _add_link(text: String, on_press: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.clip_text = true
	button.custom_minimum_size = Vector2(0, 48)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	MiniGameTheme.style_paper_button(button, ProfileMenuTheme.palette())
	button.pressed.connect(func() -> void:
		if _scroll != null and _scroll.took_drag():
			return
		on_press.call()
	)
	_list.add_child(button)


## Each workshop station gets its own card, like a plant on the plants page.
func _fill_achievements() -> void:
	var entries := FieldGuide.achievement_entries()
	for i in entries.size():
		_add_achievement_row(entries[i], i)


func _add_achievement_row(entry: Dictionary, index: int) -> void:
	var box := _begin_card("Achievement_%d" % index)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 2)
	box.add_child(text)
	var achievement_name := Label.new()
	achievement_name.text = str(entry.get("name", ""))
	achievement_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	achievement_name.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	achievement_name.add_theme_color_override("font_color", ProfileMenuTheme.palette().title)
	text.add_child(achievement_name)
	var detail := Label.new()
	detail.name = "Where"
	detail.text = "%s recipes discovered" % str(entry.get("counts", ""))
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	detail.add_theme_color_override("font_color", ProfileMenuTheme.palette().text)
	text.add_child(detail)
	_list.add_child(box.get_parent())


func _add_body(text: String) -> void:
	var palette := ProfileMenuTheme.palette()
	var body := RichTextLabel.new()
	body.name = "GuideBody"
	body.bbcode_enabled = false
	body.scroll_active = false
	body.fit_content = true
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("normal_font_size", BODY_FONT_SIZE)
	body.add_theme_color_override("default_color", palette.text)
	body.text = text
	_list.add_child(body)


func _set_title(text: String) -> void:
	_title.text = text
	var font_size := TITLE_FONT_SIZE if text.length() <= 10 else 20
	_title.add_theme_font_size_override("font_size", font_size)


func _topic_title(id: String) -> String:
	for topic in GuideCatalog.topics_for(GameState.get_renown_level()):
		if str(topic["id"]) == id:
			return str(topic["title"])
	if id == "buffs":
		return "Buffs"
	return "Guide"


func _game_title(id: String) -> String:
	for game in GuideCatalog.games():
		if str(game["id"]) == id:
			return str(game["title"])
	return "Mini games"


func _game_theme(id: String) -> String:
	for game in GuideCatalog.games():
		if str(game["id"]) == id:
			return str(game["theme"])
	return ""
