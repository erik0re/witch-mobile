class_name CottageDialogueOverlay
extends CanvasLayer

signal closed
signal choice_made(choice_id: String)

const LAYER := 45
const SIDE_MARGIN := 16.0
const BOTTOM_MARGIN := 20.0
const TOP_SAFE_MARGIN := 72.0
const PANEL_PAD := 20.0

var _root: Control
var _panel: PanelContainer
var _portrait: TextureRect
var _speaker_label: Label
var _body_label: Label
var _continue_button: Button
var _choices_row: VBoxContainer
var _choice_buttons: Array[Button] = []
var _open := false
var _awaiting_continue := false
var _awaiting_choice := false
var _awaiting_name := false
var _name_row: HBoxContainer
var _name_edit: LineEdit
var _name_confirm: Button
var _content_body: VBoxContainer
var _dim: ColorRect


func _ready() -> void:
	layer = LAYER
	_build_ui()
	visible = false
	get_viewport().size_changed.connect(_fit_panel_to_viewport)


func is_open() -> bool:
	return _open


func show_line(speaker: String, text: String, portrait: Texture2D = null) -> void:
	_open = true
	visible = true
	_awaiting_continue = true
	_awaiting_choice = false
	_awaiting_name = false
	_speaker_label.text = speaker
	_body_label.text = text
	_portrait.texture = portrait
	_portrait.visible = portrait != null
	_continue_button.visible = true
	_choices_row.visible = false
	_name_row.visible = false
	_clear_choices()
	_fit_panel_to_viewport()


func show_choices(speaker: String, prompt: String, choices: Array[Dictionary], portrait: Texture2D = null) -> void:
	## Each choice: { "id": String, "label": String, "icon": Texture2D (optional) }
	_open = true
	visible = true
	_awaiting_continue = false
	_awaiting_choice = true
	_awaiting_name = false
	_speaker_label.text = speaker
	_body_label.text = prompt
	_portrait.texture = portrait
	_portrait.visible = portrait != null
	_continue_button.visible = false
	_name_row.visible = false
	_choices_row.visible = true
	_clear_choices()
	var palette := ProfileMenuTheme.palette()
	for choice in choices:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 48)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.text = str(choice.get("label", "…"))
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.clip_text = false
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
	_fit_panel_to_viewport()


func show_name_prompt(speaker: String, prompt: String, placeholder: String = "", portrait: Texture2D = null) -> void:
	_open = true
	visible = true
	_awaiting_continue = false
	_awaiting_choice = false
	_awaiting_name = true
	_speaker_label.text = speaker
	_body_label.text = prompt
	_portrait.texture = portrait
	_portrait.visible = portrait != null
	_continue_button.visible = false
	_choices_row.visible = false
	_clear_choices()
	_name_row.visible = true
	_name_edit.text = placeholder
	_name_edit.placeholder_text = "Pet name"
	_fit_panel_to_viewport()
	_name_edit.grab_focus()
	_name_edit.caret_column = _name_edit.text.length()


func close() -> void:
	if not _open:
		return
	_open = false
	_awaiting_continue = false
	_awaiting_choice = false
	_awaiting_name = false
	visible = false
	_name_row.visible = false
	_clear_choices()
	closed.emit()


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if not _open:
		return
	var dismiss := false
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		dismiss = mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		dismiss = (event as InputEventScreenTouch).pressed
	if dismiss:
		close()
		get_viewport().set_input_as_handled()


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


func _on_name_confirm_pressed() -> void:
	if not _awaiting_name:
		return
	var cleaned := _name_edit.text.strip_edges()
	if cleaned.is_empty():
		return
	_awaiting_name = false
	_name_row.visible = false
	choice_made.emit("name:%s" % cleaned)


func _clear_choices() -> void:
	for btn in _choice_buttons:
		if is_instance_valid(btn):
			btn.queue_free()
	_choice_buttons.clear()


func _fit_panel_to_viewport() -> void:
	if _panel == null or not is_instance_valid(_panel):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		return
	var max_w := maxf(viewport_size.x - SIDE_MARGIN * 2.0, 200.0)
	var max_h := maxf(viewport_size.y - TOP_SAFE_MARGIN - BOTTOM_MARGIN, 160.0)
	_panel.custom_minimum_size = Vector2(0, 0)
	_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	## Keep body text wrapping inside the available content width.
	var text_width := max_w - PANEL_PAD * 2.0
	if _portrait != null and _portrait.visible:
		text_width -= _portrait.custom_minimum_size.x + 14.0
	text_width = maxf(text_width, 120.0)
	_body_label.custom_minimum_size = Vector2(text_width, 0)
	_speaker_label.custom_minimum_size = Vector2(text_width, 0)
	_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	## Soft height/width cap so long text/choices don't shove the panel off-screen.
	_panel.custom_maximum_size = Vector2(max_w, max_h)
	call_deferred("_clamp_panel_after_layout", max_w, max_h)


func _clamp_panel_after_layout(max_w: float, max_h: float) -> void:
	if _panel == null or not is_instance_valid(_panel):
		return
	if _panel.size.x > max_w:
		_panel.size.x = max_w
	if _panel.size.y > max_h:
		_panel.size.y = max_h


func _build_ui() -> void:
	var palette := ProfileMenuTheme.palette()

	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.clip_contents = true
	add_child(_root)

	_dim = ColorRect.new()
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.02, 0.03, 0.05, 0.35)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.gui_input.connect(_on_backdrop_gui_input)
	_root.add_child(_dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", int(SIDE_MARGIN))
	margin.add_theme_constant_override("margin_right", int(SIDE_MARGIN))
	margin.add_theme_constant_override("margin_top", int(TOP_SAFE_MARGIN))
	margin.add_theme_constant_override("margin_bottom", int(BOTTOM_MARGIN))
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(margin)

	var bottom_align := VBoxContainer.new()
	bottom_align.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bottom_align.alignment = BoxContainer.ALIGNMENT_END
	bottom_align.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(bottom_align)

	_panel = PanelContainer.new()
	_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel.clip_contents = true
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	bottom_align.add_child(_panel)

	## Build content BEFORE apply_menu_frame so FrameContent can reparent it into the cream.
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 4)
	pad.add_theme_constant_override("margin_right", 4)
	pad.add_theme_constant_override("margin_top", 4)
	pad.add_theme_constant_override("margin_bottom", 4)
	_panel.add_child(pad)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(row)

	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(72, 72)
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(_portrait)

	_content_body = VBoxContainer.new()
	_content_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_body.add_theme_constant_override("separation", 6)
	row.add_child(_content_body)

	_speaker_label = Label.new()
	_speaker_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speaker_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker_label.add_theme_font_size_override("font_size", 18)
	_speaker_label.add_theme_color_override("font_color", palette.title)
	_content_body.add_child(_speaker_label)

	_body_label = Label.new()
	_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.add_theme_font_size_override("font_size", 16)
	_body_label.add_theme_color_override("font_color", palette.text)
	_content_body.add_child(_body_label)

	_continue_button = Button.new()
	_continue_button.text = "Continue"
	_continue_button.custom_minimum_size = Vector2(0, 44)
	_continue_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MiniGameTheme.style_button(_continue_button, palette, palette.accent)
	_continue_button.pressed.connect(_on_continue_pressed)
	_content_body.add_child(_continue_button)

	_name_row = HBoxContainer.new()
	_name_row.add_theme_constant_override("separation", 8)
	_name_row.visible = false
	_name_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_body.add_child(_name_row)

	_name_edit = LineEdit.new()
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.custom_minimum_size = Vector2(0, 44)
	_name_edit.max_length = 16
	_name_edit.text_submitted.connect(func(_t: String) -> void: _on_name_confirm_pressed())
	_name_row.add_child(_name_edit)

	_name_confirm = Button.new()
	_name_confirm.text = "OK"
	_name_confirm.custom_minimum_size = Vector2(72, 44)
	MiniGameTheme.style_button(_name_confirm, palette, palette.gold.darkened(0.05))
	_name_confirm.pressed.connect(_on_name_confirm_pressed)
	_name_row.add_child(_name_confirm)

	## Vertical choices so long labels wrap instead of spilling sideways.
	_choices_row = VBoxContainer.new()
	_choices_row.add_theme_constant_override("separation", 8)
	_choices_row.visible = false
	_choices_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_body.add_child(_choices_row)

	MiniGameTheme.apply_menu_frame(_panel)
