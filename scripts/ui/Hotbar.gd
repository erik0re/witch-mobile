class_name Hotbar
extends TextureRect
## Bottom hotbar. Tracks which buttons are displayed, left to right.
## Permanent buttons (home) can't be removed. Chosen (non-permanent) buttons are
## saved to GameState.hotbar_buttons and restored on load.

signal button_pressed(id: StringName)

const BAR_TEX := preload("res://assets/ui/hotbar.png")
const BUTTON_TEX := preload("res://assets/ui/button_base.png")
const BUTTON_PRESSED_TEX := preload("res://assets/ui/button_base_pressed.png")
const SHADOW_TEX := preload("res://assets/ui/button_shadow.png")
const HOME_ID := &"home"
## Permanent hotbar button that opens the home menu.
const HOME_LABEL := "Menu"
## Home plus 4 chosen buttons.
const MAX_BUTTONS := 5
## Shadow art is 79 px around a 73 px button. The slot is drawn at this size
## on the hotbar, scaled with the bar so five slots fit the 390 px screen.
const ICON_PX := 64
const SLOT_GAP_PX := 8
const BAR_ART_SIZE := Vector2(476, 118)
const BAR_WIDTH := 386.0
## Button art inside the shadow, as a fraction of the slot.
const BUTTON_FRAC := 73.0 / 79.0
## Name drawn on the button face. Dark so it reads on the pale green base.
const LABEL_COLOR := Color(0.16, 0.24, 0.10)
const LABEL_FONT_PX := 13
const LABEL_MIN_FONT_PX := 9
const LABEL_INSET_PX := 2.0

## Scale of the wood bar's pixel art.
var pixel_scale := 1

## Each slot: { "id": StringName, "permanent": bool, "button": TextureButton }.
var _slots: Array[Dictionary] = []
var _row: HBoxContainer


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	## Swallow taps so they don't start the joystick under the bar.
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	texture = BAR_TEX
	stretch_mode = TextureRect.STRETCH_SCALE

	_row = HBoxContainer.new()
	_row.name = "Slots"
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", SLOT_GAP_PX)
	_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_row)
	add_button(HOME_ID, true)
	_restore_saved()


## Returns null if the hotbar is full.
func add_button(id: StringName, permanent: bool = false) -> TextureButton:
	if has_button(id):
		return get_button(id)
	if is_full():
		return null
	var button := _append(id, permanent)
	if not permanent:
		_save()
	return button


## Default state: only the permanent buttons (home).
func reset_to_default() -> void:
	for i in range(_slots.size() - 1, -1, -1):
		var slot: Dictionary = _slots[i]
		if slot["permanent"]:
			continue
		var button := slot["button"] as TextureButton
		_row.remove_child(button)
		button.queue_free()
		_slots.remove_at(i)
	_save()


func is_full() -> bool:
	return _slots.size() >= MAX_BUTTONS


## On-screen size of the bar.
static func bar_size() -> Vector2:
	return Vector2(BAR_WIDTH, roundf(BAR_WIDTH * BAR_ART_SIZE.y / BAR_ART_SIZE.x))


## Button with the shadow, base, and the button name centered on top.
## `icon_px` is the slot size, including the shadow. Also used by the home menu.
static func make_icon_button(id: StringName, icon_px: int = ICON_PX) -> TextureButton:
	var button := TextureButton.new()
	button.name = "%sButton" % String(id).to_pascal_case()
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.ignore_texture_size = true
	button.custom_minimum_size = Vector2(icon_px, icon_px)
	button.size = Vector2(icon_px, icon_px)
	button.focus_mode = Control.FOCUS_NONE

	var shadow := _button_layer("Shadow", SHADOW_TEX)
	shadow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.add_child(shadow)

	var base := _button_layer("Base", BUTTON_TEX)
	var base_px := roundf(float(icon_px) * BUTTON_FRAC)
	base.size = Vector2(base_px, base_px)
	base.position = ((Vector2(icon_px, icon_px) - base.size) * 0.5).round()
	button.add_child(base)

	var label := Label.new()
	label.name = "Label"
	label.text = label_for(id)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.clip_text = true
	label.add_theme_color_override("font_color", LABEL_COLOR)
	label.position = base.position + Vector2(LABEL_INSET_PX, LABEL_INSET_PX)
	label.size = base.size - Vector2(LABEL_INSET_PX, LABEL_INSET_PX) * 2.0
	button.add_child(label)
	var font_px := maxi(LABEL_MIN_FONT_PX, int(round(float(icon_px) * float(LABEL_FONT_PX) / float(ICON_PX))))
	label.add_theme_font_size_override("font_size", _fit_label_font(label, font_px))

	button.button_down.connect(func() -> void: base.texture = BUTTON_PRESSED_TEX)
	button.button_up.connect(func() -> void: base.texture = BUTTON_TEX)
	button.mouse_exited.connect(func() -> void:
		if not button.button_pressed:
			base.texture = BUTTON_TEX
	)
	return button


## Largest size, down to LABEL_MIN_FONT_PX, where every word fits the label width.
static func _fit_label_font(label: Label, start_px: int) -> int:
	var font := label.get_theme_font("font")
	if font == null:
		return start_px
	var max_w := label.size.x
	var font_px := start_px
	while font_px > LABEL_MIN_FONT_PX:
		var fits := true
		for word in label.text.split(" ", false):
			if font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x > max_w:
				fits = false
				break
		if fits:
			break
		font_px -= 1
	return font_px


## Name shown on the button. The permanent hotbar button opens the menu.
static func label_for(id: StringName) -> String:
	if id == HOME_ID:
		return HOME_LABEL
	return HomeButtonCatalog.label_for(id)


static func _button_layer(node_name: String, tex: Texture2D) -> TextureRect:
	var layer := TextureRect.new()
	layer.name = node_name
	layer.texture = tex
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.stretch_mode = TextureRect.STRETCH_SCALE
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return layer


func has_button(id: StringName) -> bool:
	return get_button(id) != null


func get_button(id: StringName) -> TextureButton:
	for slot in _slots:
		if slot["id"] == id:
			return slot["button"] as TextureButton
	return null


func _save() -> void:
	var chosen: Array[String] = []
	for slot in _slots:
		if not slot["permanent"]:
			chosen.append(String(slot["id"]))
	GameState.set_hotbar_buttons(chosen)


func _restore_saved() -> void:
	for raw_id in GameState.hotbar_buttons:
		var id := StringName(raw_id)
		if not HomeButtonCatalog.is_hotbar_choosable(id) or has_button(id) or is_full():
			continue
		_append(id, false)


func _append(id: StringName, permanent: bool) -> TextureButton:
	var button := make_icon_button(id)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(func() -> void: button_pressed.emit(id))
	_row.add_child(button)
	_slots.append({"id": id, "permanent": permanent, "button": button})
	return button
