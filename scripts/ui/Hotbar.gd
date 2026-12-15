class_name Hotbar
extends TextureRect
## Bottom hotbar. Tracks which buttons are displayed, left to right.
## Permanent buttons (home) can't be removed. Chosen (non-permanent) buttons are
## saved to GameState.hotbar_buttons and restored on load.

signal button_pressed(id: StringName)

const HOME_TEX := preload("res://assets/ui/home_menu_icons/home_menu.png")
const HOME_ID := &"home"
## Home plus 4 chosen buttons.
const MAX_BUTTONS := 5
## Button icons (frame + symbol) are drawn 1:1 at this size, here and in the
## home menu. The medium wood bar fits MAX_BUTTONS of them with SLOT_GAP_PX
## between and PAD_PX around.
const ICON_PX := 64
const SLOT_GAP_PX := 8
## Clears the wood rim (WoodlandUi.WOOD_SLICE × pixel_scale = 12 px) with room to spare.
const PAD_X_PX := 16
const PAD_Y_PX := 16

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
	var wood := Panel.new()
	wood.name = "WoodBg"
	wood.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wood.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wood.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wood.add_theme_stylebox_override(
		"panel", WoodlandUi.wood_textbox_style(WoodlandUi.wood_textbox_medium(), pixel_scale)
	)
	add_child(wood)

	_row = HBoxContainer.new()
	_row.name = "Slots"
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	_row.add_theme_constant_override("separation", SLOT_GAP_PX)
	_row.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_row.offset_left = PAD_X_PX
	add_child(_row)
	add_button(HOME_ID, HOME_TEX, true)
	_restore_saved()


## Returns null if the hotbar is full.
func add_button(id: StringName, tex: Texture2D, permanent: bool = false) -> TextureButton:
	if has_button(id):
		return get_button(id)
	if is_full():
		return null
	var button := _append(id, tex, permanent)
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
	return Vector2(
		PAD_X_PX * 2 + ICON_PX * MAX_BUTTONS + SLOT_GAP_PX * (MAX_BUTTONS - 1),
		PAD_Y_PX * 2 + ICON_PX
	)


## Icon button at ICON_PX (also used by the home menu).
static func make_icon_button(id: StringName, tex: Texture2D, icon_px: int = ICON_PX) -> TextureButton:
	var button := TextureButton.new()
	button.name = "%sButton" % String(id).to_pascal_case()
	button.texture_normal = tex
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_SCALE
	button.custom_minimum_size = Vector2(icon_px, icon_px)
	button.focus_mode = Control.FOCUS_NONE
	return button


## Returns false if the button is missing or permanent.
func remove_button(id: StringName) -> bool:
	for i in _slots.size():
		var slot: Dictionary = _slots[i]
		if slot["id"] != id:
			continue
		if slot["permanent"]:
			return false
		(slot["button"] as TextureButton).queue_free()
		_slots.remove_at(i)
		_save()
		return true
	return false


func has_button(id: StringName) -> bool:
	return get_button(id) != null


func get_button(id: StringName) -> TextureButton:
	for slot in _slots:
		if slot["id"] == id:
			return slot["button"] as TextureButton
	return null


func is_permanent(id: StringName) -> bool:
	for slot in _slots:
		if slot["id"] == id:
			return bool(slot["permanent"])
	return false


## Displayed button ids, left to right.
func get_button_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for slot in _slots:
		ids.append(slot["id"] as StringName)
	return ids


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
		_append(id, HomeButtonCatalog.texture_for(id), false)


func _append(id: StringName, tex: Texture2D, permanent: bool) -> TextureButton:
	var button := make_icon_button(id, tex)
	button.self_modulate = HomeButtonCatalog.modulate_for(id)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(func() -> void: button_pressed.emit(id))
	_row.add_child(button)
	_slots.append({"id": id, "permanent": permanent, "button": button})
	return button
