class_name CottageDialogueOverlay
extends CanvasLayer

signal closed
signal choice_made(choice_id: String)

const LAYER := 45
const SIDE_MARGIN := 16.0
const BOTTOM_MARGIN := 20.0
const TOP_SAFE_MARGIN := 72.0
## 1px gap between portrait wood frame and paper textbox.
const PORTRAIT_TEXT_GAP := 1
const PORTRAIT_INNER_PX := 72.0
## Upscale wood button art for the portrait frame (keeps nearest-neighbor chunks).
const PORTRAIT_WOOD_SCALE := 4
## Extra cream inset so dialogue copy stays clear of the paper frame.
const DIALOGUE_PAPER_EXTRA_PAD := 4.0
## Display width for the continue arrow (nearest-neighbor upscale from atlas).
const CONTINUE_ARROW_WIDTH := 48

var _root: Control
var _stack: VBoxContainer
var _portrait_frame: PanelContainer
var _portrait: TextureRect
var _text_panel: PanelContainer
var _speaker_label: Label
var _body_label: Label
var _continue_button: Button
var _continue_row: HBoxContainer
var _choices_row: VBoxContainer
var _choices_scroll: ScrollContainer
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
	_set_portrait(portrait)
	_set_continue_visible(true)
	_choices_row.visible = false
	if _choices_scroll != null:
		_choices_scroll.visible = false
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
	_set_portrait(portrait)
	_set_continue_visible(false)
	_name_row.visible = false
	_choices_row.visible = true
	if _choices_scroll != null:
		_choices_scroll.visible = true
		var want_h := float(choices.size()) * 56.0
		_choices_scroll.custom_minimum_size = Vector2(0.0, clampf(want_h, 56.0, 280.0))
	_clear_choices()
	var palette := ProfileMenuTheme.palette()
	for choice in choices:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 48)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.text = str(choice.get("label", "…"))
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.clip_text = false
		MiniGameTheme.style_wood_button(btn, palette)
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
	_set_portrait(portrait)
	_set_continue_visible(false)
	_choices_row.visible = false
	if _choices_scroll != null:
		_choices_scroll.visible = false
	_clear_choices()
	_name_row.visible = true
	_name_edit.text = placeholder
	_name_edit.placeholder_text = "Pet name"
	_fit_panel_to_viewport()
	_name_edit.grab_focus()
	_name_edit.caret_column = _name_edit.text.length()


func _set_continue_visible(show_arrow: bool) -> void:
	if _continue_row != null:
		_continue_row.visible = show_arrow
	if _continue_button != null:
		_continue_button.visible = show_arrow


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


func _set_portrait(portrait: Texture2D) -> void:
	_portrait.texture = portrait
	_portrait_frame.visible = portrait != null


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
	if _text_panel == null or not is_instance_valid(_text_panel):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		return
	var max_w := maxf(viewport_size.x - SIDE_MARGIN * 2.0, 200.0)
	var portrait_h := 0.0
	if _portrait_frame != null and _portrait_frame.visible:
		portrait_h = _portrait_frame.get_combined_minimum_size().y + float(PORTRAIT_TEXT_GAP)
	var max_h := maxf(viewport_size.y - TOP_SAFE_MARGIN - BOTTOM_MARGIN - portrait_h, 120.0)
	_stack.custom_minimum_size = Vector2(0, 0)
	_text_panel.custom_minimum_size = Vector2(0, 0)
	_text_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	## Body wraps inside cream content width (stylebox margins already applied).
	var paper_margins := WoodlandUi.paper_content_margins(0.0, DIALOGUE_PAPER_EXTRA_PAD)
	var text_width := max_w - paper_margins.x - paper_margins.z
	text_width = maxf(text_width, 120.0)
	_body_label.custom_minimum_size = Vector2(text_width, 0)
	_speaker_label.custom_minimum_size = Vector2(text_width, 0)
	_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text_panel.custom_maximum_size = Vector2(max_w, max_h)
	_stack.custom_maximum_size = Vector2(max_w, max_h + portrait_h)
	call_deferred("_clamp_panel_after_layout", max_w, max_h)


func _clamp_panel_after_layout(max_w: float, max_h: float) -> void:
	if _text_panel == null or not is_instance_valid(_text_panel):
		return
	if _text_panel.size.x > max_w:
		_text_panel.size.x = max_w
	if _text_panel.size.y > max_h:
		_text_panel.size.y = max_h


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

	_stack = VBoxContainer.new()
	_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stack.alignment = BoxContainer.ALIGNMENT_END
	_stack.add_theme_constant_override("separation", PORTRAIT_TEXT_GAP)
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_align.add_child(_stack)

	## Portrait sits above the textbox, framed in a scaled wood button box.
	_portrait_frame = PanelContainer.new()
	_portrait_frame.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var wood_tex := WoodlandUi.wood_textbox_small()
	if wood_tex != null:
		_portrait_frame.add_theme_stylebox_override(
			"panel",
			WoodlandUi.wood_textbox_style(wood_tex, PORTRAIT_WOOD_SCALE)
		)
	_stack.add_child(_portrait_frame)

	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(PORTRAIT_INNER_PX, PORTRAIT_INNER_PX)
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_frame.add_child(_portrait)

	## Dialogue copy on paper medium — cream content margins keep text off the frame.
	_text_panel = PanelContainer.new()
	_text_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text_panel.clip_contents = true
	_text_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_text_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var paper_tex := WoodlandUi.paper_textbox_medium()
	if paper_tex != null:
		_text_panel.add_theme_stylebox_override(
			"panel",
			WoodlandUi.paper_textbox_style(paper_tex, 0.0, Color.WHITE, DIALOGUE_PAPER_EXTRA_PAD)
		)
	else:
		var flat := StyleBoxFlat.new()
		flat.bg_color = Color(0.94, 0.94, 0.86, 0.95)
		flat.set_corner_radius_all(10)
		flat.content_margin_left = 14
		flat.content_margin_top = 12
		flat.content_margin_right = 14
		flat.content_margin_bottom = 12
		_text_panel.add_theme_stylebox_override("panel", flat)
	_stack.add_child(_text_panel)

	_content_body = VBoxContainer.new()
	_content_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_body.add_theme_constant_override("separation", 6)
	_text_panel.add_child(_content_body)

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

	## Arrow asset instead of a labeled Continue button (bottom-right of the paper).
	_continue_row = HBoxContainer.new()
	_continue_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_continue_row.alignment = BoxContainer.ALIGNMENT_END
	_content_body.add_child(_continue_row)

	_continue_button = Button.new()
	_continue_button.text = ""
	_continue_button.flat = true
	_continue_button.focus_mode = Control.FOCUS_NONE
	_continue_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_continue_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_continue_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var arrow_tex := WoodlandUi.arrow_sign_texture()
	if arrow_tex != null:
		_continue_button.icon = arrow_tex
		_continue_button.expand_icon = true
		_continue_button.add_theme_constant_override("icon_max_width", CONTINUE_ARROW_WIDTH)
		var arrow_h := float(arrow_tex.get_height())
		var arrow_w := maxf(1.0, float(arrow_tex.get_width()))
		_continue_button.custom_minimum_size = Vector2(
			CONTINUE_ARROW_WIDTH,
			ceilf(CONTINUE_ARROW_WIDTH * arrow_h / arrow_w)
		)
	else:
		_continue_button.text = "▸"
		_continue_button.custom_minimum_size = Vector2(36, 28)
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		_continue_button.add_theme_stylebox_override(state, empty)
	_continue_button.add_theme_color_override("icon_normal_color", Color.WHITE)
	_continue_button.add_theme_color_override("icon_hover_color", Color(1.1, 1.1, 1.05, 1.0))
	_continue_button.add_theme_color_override("icon_pressed_color", Color(0.88, 0.86, 0.82, 1.0))
	_continue_button.pressed.connect(_on_continue_pressed)
	_continue_row.add_child(_continue_button)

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
	MiniGameTheme.style_wood_button(_name_confirm, palette)
	_name_confirm.pressed.connect(_on_name_confirm_pressed)
	_name_row.add_child(_name_confirm)

	_choices_scroll = ScrollContainer.new()
	_choices_scroll.visible = false
	_choices_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_choices_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_choices_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_body.add_child(_choices_scroll)

	_choices_row = VBoxContainer.new()
	_choices_row.add_theme_constant_override("separation", 8)
	_choices_row.visible = false
	_choices_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices_scroll.add_child(_choices_row)
