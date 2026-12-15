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

var _page := "toc"
var _topic := ""
var _game := ""
var _title: Label
var _list: VBoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	MiniGameTheme.apply_menu_frame(self, MiniGameTheme.MenuFrameKind.BRANCHES)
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
	_title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	_title.add_theme_color_override("font_color", palette.title)
	header.add_child(_title)
	var balance := Control.new()
	balance.custom_minimum_size.x = back.custom_minimum_size.x
	balance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(balance)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	vbox.add_child(scroll)

	_list = VBoxContainer.new()
	_list.name = "GuideList"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	if not GameState.circle_buff_changed.is_connected(_on_buffs_changed):
		GameState.circle_buff_changed.connect(_on_buffs_changed)


## Opens on the table of contents. Called when the menu button is pressed.
func refresh() -> void:
	_page = "toc"
	_topic = ""
	_game = ""
	_fill()


func _on_buffs_changed() -> void:
	if visible and _page == "topic" and _topic == "buffs":
		_fill()


func _on_back() -> void:
	if _page == "game":
		_page = "games"
		_game = ""
		_fill()
		return
	if _page == "games" or _page == "topic":
		_page = "toc"
		_topic = ""
		_fill()
		return
	back_requested.emit()


func _fill() -> void:
	if _list == null:
		return
	var old := _list.get_children()
	for child in old:
		_list.remove_child(child)
		child.queue_free()
	match _page:
		"topic":
			_title.text = _topic_title(_topic)
			_add_body(GuideCatalog.topic_body(_topic))
		"games":
			_title.text = "Mini games"
			for game in GuideCatalog.games():
				_add_link(str(game["title"]), _open_game.bind(str(game["id"])))
		"game":
			_title.text = _game_title(_game)
			_add_body(GuideCatalog.game_body(_game_theme(_game)))
		_:
			_title.text = "Guide"
			for topic in GuideCatalog.topics_for(GameState.get_renown_level()):
				_add_link(str(topic["title"]), _open_topic.bind(str(topic["id"])))


func _open_topic(id: String) -> void:
	if id == "minigames":
		_page = "games"
	else:
		_page = "topic"
		_topic = id
	_fill()


func _open_game(id: String) -> void:
	_page = "game"
	_game = id
	_fill()


func _add_link(text: String, on_press: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 48
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	MiniGameTheme.style_paper_button(button, ProfileMenuTheme.palette())
	button.pressed.connect(on_press)
	_list.add_child(button)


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
