class_name MiniGameLevelSelect
extends Control

const DEFAULT_ACCENTS: Array[Color] = [
	Color(0.52, 0.74, 0.95),
	Color(0.95, 0.68, 0.45),
	Color(0.62, 0.48, 0.88),
	Color(0.42, 0.78, 0.72),
	Color(0.95, 0.78, 0.28),
	Color(0.9, 0.52, 0.38),
	Color(0.38, 0.62, 0.92),
	Color(0.72, 0.55, 0.92),
]

const _THEME_SCRIPT := preload("res://scripts/ui/MiniGameTheme.gd")

@export var hub_location_id: String = ""
@export var title_text: String = "Choose a level"
@export var subtitle_text: String = ""
@export var background_color: Color = Color(0.07, 0.12, 0.08, 1)
@export var panel_border_color: Color = Color(0.14, 0.38, 0.18, 1)
@export var panel_fill_color: Color = Color(0.64, 0.82, 0.58, 1)
@export var panel_corner_radius: int = 40
@export var panel_max_width: int = 320
@export var empty_message: String = "No levels found."

@onready var _level_list: VBoxContainer = %LevelList
@onready var _back_button: Button = %BackButton
@onready var _gold_label: Label = %GoldLabel
@onready var _title_label: Label = %TitleLabel
@onready var _subtitle_label: Label = %SubtitleLabel
@onready var _background: ColorRect = %Background
@onready var _main_panel: PanelContainer = %MainPanel


func _ready() -> void:
	_apply_theme()
	if _back_button != null:
		_back_button.pressed.connect(func() -> void: SceneManager.go_to_world_map())
	call_deferred("_refresh")


func _apply_theme() -> void:
	if _background != null:
		_background.color = background_color
	if _title_label != null:
		_title_label.text = title_text
		_title_label.add_theme_color_override("font_color", panel_border_color.darkened(0.2))
	if _subtitle_label != null:
		_subtitle_label.text = subtitle_text
		_subtitle_label.visible = not subtitle_text.is_empty()
		_subtitle_label.add_theme_color_override("font_color", panel_border_color.lightened(0.15))
	if _gold_label != null:
		_gold_label.add_theme_color_override("font_color", Color(0.62, 0.48, 0.12))
	if _main_panel == null:
		return

	var outer := get_node_or_null("OuterMargin") as MarginContainer
	if outer != null:
		outer.add_theme_constant_override("margin_left", 10)
		outer.add_theme_constant_override("margin_top", 12)
		outer.add_theme_constant_override("margin_right", 10)
		outer.add_theme_constant_override("margin_bottom", 10)

	_main_panel.custom_minimum_size = Vector2.ZERO
	_main_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var palette := _current_palette()
	_THEME_SCRIPT.apply_menu_frame(_main_panel, _THEME_SCRIPT.MenuFrameKind.BRANCHES)
	if _back_button != null:
		_THEME_SCRIPT.style_wood_button(_back_button, palette)


func _refresh() -> void:
	if _level_list == null or _gold_label == null:
		return
	_gold_label.text = "Gold: %d" % GameState.gold
	for child in _level_list.get_children():
		child.queue_free()

	var location := LevelRegistry.get_location(hub_location_id)
	if location == null:
		var missing := Label.new()
		missing.text = empty_message
		missing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		missing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		missing.add_theme_color_override("font_color", Color(0.16, 0.32, 0.18))
		_level_list.add_child(missing)
		return

	GameState.current_location = location
	var challenges := location.challenges.duplicate()
	challenges.sort_custom(func(a: LevelDefinition, b: LevelDefinition) -> bool:
		return a.challenge_index < b.challenge_index
	)

	_prepend_custom_rows()
	for challenge in challenges:
		_level_list.add_child(_make_level_row(challenge))
	_append_custom_rows()


func _prepend_custom_rows() -> void:
	pass


func _append_custom_rows() -> void:
	pass


func _level_accent_color(_challenge: LevelDefinition, list_index: int) -> Color:
	var palette_index := list_index % DEFAULT_ACCENTS.size()
	return DEFAULT_ACCENTS[palette_index]


func _current_palette() -> MiniGameTheme.Palette:
	var palette := MiniGameTheme.Palette.new()
	palette.background = background_color
	palette.panel_fill = panel_fill_color
	palette.panel_border = panel_border_color
	palette.panel_corner = panel_corner_radius
	palette.accent = panel_border_color.lightened(0.18)
	palette.title = panel_border_color.darkened(0.2)
	palette.subtitle = panel_border_color.lightened(0.1)
	palette.text = panel_border_color.darkened(0.12)
	palette.muted = panel_border_color.lightened(0.2)
	palette.gold = Color(0.62, 0.48, 0.12)
	palette.button_text = Color(0.98, 0.99, 0.96)
	return palette


func _make_level_row(challenge: LevelDefinition) -> Control:
	var list_index := _level_list.get_child_count()
	var accent := _level_accent_color(challenge, list_index)
	var completed := GameState.is_level_completed(challenge.id)
	var subtitle := _row_subtitle(challenge)
	var palette := _current_palette()
	if _row_details_collapsible():
		return _make_collapsible_level_row(
			challenge, list_index, accent, completed, subtitle, palette
		)
	return _make_standard_level_row(
		challenge, list_index, accent, completed, subtitle, palette
	)


func _row_details_collapsible() -> bool:
	return false


func _make_standard_level_row(
	challenge: LevelDefinition,
	list_index: int,
	accent: Color,
	completed: bool,
	subtitle: String,
	palette: MiniGameTheme.Palette,
) -> Control:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 72
	_THEME_SCRIPT.apply_menu_frame(card, _THEME_SCRIPT.MenuFrameKind.CARD, completed)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	card.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	margin.add_child(row)

	var badge := _make_level_badge(list_index, accent)
	row.add_child(badge)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_stretch_ratio = 1.0
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)

	var name_label := Label.new()
	name_label.text = challenge.display_name
	if completed:
		name_label.text = "%s  ✓" % challenge.display_name
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.add_theme_font_size_override("font_size", 17)
	name_label.add_theme_color_override("font_color", palette.text)
	info.add_child(name_label)

	if not subtitle.is_empty():
		var subtitle_label := Label.new()
		subtitle_label.text = subtitle
		subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		subtitle_label.add_theme_font_size_override("font_size", 12)
		subtitle_label.add_theme_color_override("font_color", palette.muted)
		info.add_child(subtitle_label)

	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 4)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(actions)

	var play_button := Button.new()
	play_button.text = "Play"
	play_button.custom_minimum_size = Vector2(68, 38)
	_THEME_SCRIPT.style_wood_button(play_button, palette)
	play_button.pressed.connect(_start_level.bind(challenge))
	actions.add_child(play_button)

	return card


func _make_collapsible_level_row(
	challenge: LevelDefinition,
	_list_index: int,
	_accent: Color,
	completed: bool,
	subtitle: String,
	palette: MiniGameTheme.Palette,
) -> Control:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 58
	_THEME_SCRIPT.apply_menu_frame(card, _THEME_SCRIPT.MenuFrameKind.CARD, completed)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 8)
	card.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	column.add_child(header)

	var title_label := Label.new()
	title_label.text = challenge.display_name
	if completed:
		title_label.text = "%s  ✓" % challenge.display_name
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.clip_text = true
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.add_theme_font_size_override("font_size", 17)
	title_label.add_theme_color_override("font_color", palette.text)
	header.add_child(title_label)

	var expand_button := Button.new()
	expand_button.text = "▶"
	expand_button.tooltip_text = "Level details"
	expand_button.custom_minimum_size = Vector2(34, 34)
	expand_button.focus_mode = Control.FOCUS_NONE
	_THEME_SCRIPT.style_button(expand_button, palette, palette.panel_border.lightened(0.12))
	expand_button.add_theme_font_size_override("font_size", 14)
	header.add_child(expand_button)

	var play_button := Button.new()
	play_button.text = "Play"
	play_button.custom_minimum_size = Vector2(68, 38)
	_THEME_SCRIPT.style_wood_button(play_button, palette)
	play_button.pressed.connect(_start_level.bind(challenge))
	header.add_child(play_button)

	var details := VBoxContainer.new()
	details.visible = false
	details.add_theme_constant_override("separation", 4)
	column.add_child(details)

	if not subtitle.is_empty():
		var subtitle_label := Label.new()
		subtitle_label.text = subtitle
		subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		subtitle_label.add_theme_font_size_override("font_size", 12)
		subtitle_label.add_theme_color_override("font_color", palette.muted)
		details.add_child(subtitle_label)

	expand_button.pressed.connect(func() -> void:
		details.visible = not details.visible
		expand_button.text = "▼" if details.visible else "▶"
		card.custom_minimum_size.y = 58.0 if not details.visible else 0.0
	)

	return card


func _make_level_badge(list_index: int, accent: Color) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(34, 34)
	badge.add_theme_stylebox_override("panel", _THEME_SCRIPT.badge_style(accent))

	var badge_label := Label.new()
	badge_label.text = str(list_index + 1)
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	badge_label.add_theme_font_size_override("font_size", 16)
	badge_label.add_theme_color_override("font_color", Color(0.98, 0.99, 0.96))
	badge.add_child(badge_label)
	return badge


func _row_subtitle(_challenge: LevelDefinition) -> String:
	return ""


func _start_level(challenge: LevelDefinition) -> void:
	SceneManager.go_to_level(challenge)
