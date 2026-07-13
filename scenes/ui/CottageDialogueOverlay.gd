class_name CottageDialogueOverlay
extends CanvasLayer

signal closed
signal choice_made(choice_id: String)

const LAYER := 45

var _root: Control
var _panel: PanelContainer
var _portrait: TextureRect
var _speaker_label: Label
var _body_label: Label
var _continue_button: Button
var _choices_row: HBoxContainer
var _choice_buttons: Array[Button] = []
var _open := false
var _awaiting_continue := false
var _awaiting_choice := false


func _ready() -> void:
	layer = LAYER
	_build_ui()
	visible = false


func is_open() -> bool:
	return _open


func show_line(speaker: String, text: String, portrait: Texture2D = null) -> void:
	_open = true
	visible = true
	_awaiting_continue = true
	_awaiting_choice = false
	_speaker_label.text = speaker
	_body_label.text = text
	_portrait.texture = portrait
	_portrait.visible = portrait != null
	_continue_button.visible = true
	_choices_row.visible = false
	_clear_choices()


func show_choices(speaker: String, prompt: String, choices: Array[Dictionary], portrait: Texture2D = null) -> void:
	## Each choice: { "id": String, "label": String, "icon": Texture2D (optional) }
	_open = true
	visible = true
	_awaiting_continue = false
	_awaiting_choice = true
	_speaker_label.text = speaker
	_body_label.text = prompt
	_portrait.texture = portrait
	_portrait.visible = portrait != null
	_continue_button.visible = false
	_choices_row.visible = true
	_clear_choices()
	var palette := ProfileMenuTheme.palette()
	for choice in choices:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 52)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.text = str(choice.get("label", "…"))
		MiniGameTheme.style_button(btn, palette, palette.accent.darkened(0.08))
		var icon: Texture2D = choice.get("icon", null)
		if icon != null:
			btn.icon = icon
			btn.expand_icon = true
			btn.add_theme_constant_override("icon_max_width", 28)
		var choice_id := str(choice.get("id", ""))
		btn.pressed.connect(_on_choice_pressed.bind(choice_id))
		_choices_row.add_child(btn)
		_choice_buttons.append(btn)


func close() -> void:
	_open = false
	_awaiting_continue = false
	_awaiting_choice = false
	visible = false
	_clear_choices()
	closed.emit()


func _on_continue_pressed() -> void:
	if not _awaiting_continue:
		return
	_awaiting_continue = false
	choice_made.emit("continue")


func _on_choice_pressed(choice_id: String) -> void:
	if not _awaiting_choice:
		return
	_awaiting_choice = false
	choice_made.emit(choice_id)


func _clear_choices() -> void:
	for btn in _choice_buttons:
		if is_instance_valid(btn):
			btn.queue_free()
	_choice_buttons.clear()


func _build_ui() -> void:
	var palette := ProfileMenuTheme.palette()

	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.35)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 20)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(margin)

	var bottom_align := VBoxContainer.new()
	bottom_align.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bottom_align.alignment = BoxContainer.ALIGNMENT_END
	bottom_align.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(bottom_align)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(0, 148)
	_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel.add_theme_stylebox_override("panel", MiniGameTheme.panel_style(palette))
	bottom_align.add_child(_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_panel.add_child(row)

	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(96, 96)
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(_portrait)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	row.add_child(body)

	_speaker_label = Label.new()
	_speaker_label.add_theme_font_size_override("font_size", 18)
	_speaker_label.add_theme_color_override("font_color", palette.title)
	body.add_child(_speaker_label)

	_body_label = Label.new()
	_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.add_theme_font_size_override("font_size", 16)
	_body_label.add_theme_color_override("font_color", palette.text)
	body.add_child(_body_label)

	_continue_button = Button.new()
	_continue_button.text = "Continue"
	_continue_button.custom_minimum_size = Vector2(0, 44)
	MiniGameTheme.style_button(_continue_button, palette, palette.accent)
	_continue_button.pressed.connect(_on_continue_pressed)
	body.add_child(_continue_button)

	_choices_row = HBoxContainer.new()
	_choices_row.add_theme_constant_override("separation", 8)
	_choices_row.visible = false
	body.add_child(_choices_row)
