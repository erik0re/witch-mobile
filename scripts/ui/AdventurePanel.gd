class_name AdventurePanel
extends PanelContainer
## Adventure page of the home menu: the mini game list in the branch frame.
## Pressing Play starts that mini game (MiniGameLauncher).

## The back arrow was tapped.
signal back_requested

const MINI_GAMES_LOCATION_ID := "mini_games"
const ACCENTS: Array[Color] = [
	Color(0.62, 0.48, 0.88),
	Color(0.38, 0.62, 0.92),
	Color(0.92, 0.48, 0.28),
	Color(0.42, 0.72, 0.48),
]
const TITLE_FONT_SIZE := 26

var _list: VBoxContainer


func _ready() -> void:
	## Taps on the panel must not reach the home menu's dimmer.
	mouse_filter = Control.MOUSE_FILTER_STOP
	MiniGameTheme.apply_menu_frame(self, MiniGameTheme.MenuFrameKind.BRANCHES)
	var palette := MiniGameTheme.map_palette()

	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var header := HBoxContainer.new()
	header.name = "HeaderRow"
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)
	var back := PlayerProfileMenu.make_back_arrow()
	back.pressed.connect(func() -> void: back_requested.emit())
	header.add_child(back)
	var title := Label.new()
	title.name = "TitleLabel"
	title.text = "Mini games"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	title.add_theme_color_override("font_color", palette.title)
	header.add_child(title)
	## Same width as the arrow so the title stays centered on the panel.
	var balance := Control.new()
	balance.custom_minimum_size.x = back.custom_minimum_size.x
	balance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(balance)

	var scroll := ScrollContainer.new()
	scroll.name = "ChallengeScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_list = VBoxContainer.new()
	_list.name = "ChallengeList"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)


func refresh() -> void:
	for child in _list.get_children():
		child.queue_free()
	var location := LevelRegistry.get_location(MINI_GAMES_LOCATION_ID)
	if location == null:
		var fallback := Label.new()
		fallback.text = "No mini games found."
		fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list.add_child(fallback)
		return
	var challenges := location.challenges.duplicate()
	challenges.sort_custom(func(a: LevelDefinition, b: LevelDefinition) -> bool:
		return a.challenge_index < b.challenge_index
	)
	var palette := MiniGameTheme.map_palette()
	for i in challenges.size():
		var accent := ACCENTS[i % ACCENTS.size()]
		_list.add_child(MiniGameUi.make_world_map_card(challenges[i], palette, accent, MiniGameLauncher.start))
	for title in ["Jelly Blobs of Doom", "Poker", "Battle Ship"]:
		_list.add_child(MiniGameUi.make_locked_game_button(title, palette))
