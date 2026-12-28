class_name ChallengesPanel
extends PanelContainer
## Challenges menu. The current challenge sits at the top with its progress
## and the player's challenge points. Below, each benefit costs 1 point and
## raises that benefit by 1%.

signal back_requested

const TITLE_FONT_SIZE := 26
const BODY_FONT_SIZE := 16

var _list: VBoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	MiniGameTheme.style_paper_outline(self, 8.0)
	var palette := ProfileMenuTheme.palette()

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.name = "Body"
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)
	var back := PlayerProfileMenu.make_back_arrow()
	back.pressed.connect(func() -> void: back_requested.emit())
	header.add_child(back)
	var title := Label.new()
	title.text = "Challenges"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	title.add_theme_color_override("font_color", palette.title)
	header.add_child(title)
	var balance := Control.new()
	balance.custom_minimum_size.x = back.custom_minimum_size.x
	balance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(balance)

	var scroll := DragScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	vbox.add_child(scroll)

	_list = VBoxContainer.new()
	_list.name = "ChallengeList"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	if not GameState.challenges_changed.is_connected(refresh):
		GameState.challenges_changed.connect(refresh)


func refresh() -> void:
	if _list == null:
		return
	GameState.refresh_challenges()
	for child in _list.get_children():
		child.queue_free()
	_list.add_child(_challenge_card())
	for benefit in ChallengeCatalog.BENEFITS:
		_list.add_child(_benefit_card(benefit))


func _challenge_card() -> Control:
	var palette := ProfileMenuTheme.palette()
	var card := _card()
	var box := _card_body(card)
	box.add_child(_label("Challenge points: %d" % GameState.challenge_points, BODY_FONT_SIZE, palette.title))
	var challenge := ChallengeCatalog.challenge_at(GameState.challenge_index)
	if challenge.is_empty():
		box.add_child(_label("All challenges complete.", BODY_FONT_SIZE, palette.text))
		return card
	box.add_child(_label("%d. %s" % [GameState.challenge_index + 1, str(challenge.get("text", ""))], BODY_FONT_SIZE, palette.text))
	if GameState.challenge_waiting():
		box.add_child(_label("Waiting on renown %d" % int(challenge.get("unlock", 1)), BODY_FONT_SIZE, palette.muted))
	else:
		var need := int(challenge.get("count", 1))
		var have := GameState.challenge_progress_value()
		box.add_child(_label("%d / %d" % [mini(have, need), need], BODY_FONT_SIZE, palette.muted))
	box.add_child(_label("Challenge %d / %d" % [GameState.challenge_index + 1, ChallengeCatalog.COUNT], 14, palette.muted))
	return card


func _benefit_card(benefit: Dictionary) -> Control:
	var palette := ProfileMenuTheme.palette()
	var id := str(benefit.get("id", ""))
	var level := GameState.challenge_benefit_level(id)
	var now := ChallengeCatalog.benefit_percent(level)
	var card := VBoxContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_constant_override("separation", 4)
	var box := card
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 44
	button.add_theme_font_size_override("font_size", 16)
	MiniGameTheme.style_paper_button(button, palette)
	if level >= ChallengeCatalog.BENEFIT_CAP:
		button.text = "%s %d%%" % [str(benefit.get("name", "")), now]
		button.disabled = true
	else:
		button.text = "%s %d%% -> %d%%" % [str(benefit.get("name", "")), now, now + ChallengeCatalog.BENEFIT_STEP]
		button.disabled = GameState.challenge_points < 1
	button.pressed.connect(func() -> void:
		GameState.try_buy_challenge_benefit(id)
	)
	box.add_child(button)
	var cost := Label.new()
	cost.text = "Max" if level >= ChallengeCatalog.BENEFIT_CAP else "1 point"
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost.add_theme_font_size_override("font_size", 14)
	cost.add_theme_color_override("font_color", palette.muted)
	box.add_child(cost)
	return card


func _card() -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", WoodlandUi.paper_textbox_style(WoodlandUi.paper_textbox_medium(), 0.0, Color.WHITE, 6.0))
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	card.add_child(pad)
	var box := VBoxContainer.new()
	box.name = "CardBody"
	box.add_theme_constant_override("separation", 6)
	pad.add_child(box)
	return card


func _card_body(card: PanelContainer) -> VBoxContainer:
	return card.find_child("CardBody", true, false) as VBoxContainer


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label
