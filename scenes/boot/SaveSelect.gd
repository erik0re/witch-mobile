extends Control

const PREVIEW_SCRIPT := preload("res://scenes/ui/CharacterPreviewView.gd")

@onready var _slots_box: VBoxContainer = %SlotsBox
@onready var _new_button: Button = %NewSaveButton
@onready var _title_label: Label = %TitleLabel
@onready var _main_panel: PanelContainer = %MainPanel


func _ready() -> void:
	_style()
	_new_button.pressed.connect(_on_new_pressed)
	_rebuild_slots()


func _style() -> void:
	var palette := ProfileMenuTheme.palette()
	var outer := get_node_or_null("OuterMargin") as MarginContainer
	if outer != null:
		## Leave a slim green gutter so the 9-sliced paper is almost full-screen.
		outer.add_theme_constant_override("margin_left", 12)
		outer.add_theme_constant_override("margin_top", 14)
		outer.add_theme_constant_override("margin_right", 12)
		outer.add_theme_constant_override("margin_bottom", 18)
	if _main_panel != null:
		_main_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_main_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		MiniGameTheme.style_paper_page(_main_panel)
	if _title_label != null:
		_title_label.add_theme_color_override("font_color", palette.title)
		_title_label.add_theme_font_size_override("font_size", 28)
	if _new_button != null:
		MiniGameTheme.style_wood_button(_new_button, palette)
		_new_button.add_theme_font_size_override("font_size", 36)
		_new_button.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)


func _rebuild_slots() -> void:
	if _slots_box == null:
		return
	for child in _slots_box.get_children():
		child.queue_free()
	var palette := ProfileMenuTheme.palette()
	for entry in GameState.list_save_slots():
		_slots_box.add_child(_make_slot_card(entry, palette))


func _make_slot_card(entry: Dictionary, palette: MiniGameTheme.Palette) -> Control:
	var slot_id := str(entry.get("id", ""))
	var slot_name := str(entry.get("name", "Witch")).strip_edges()
	if slot_name.is_empty():
		slot_name = "Witch"
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0, 108)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MiniGameTheme.style_wood_button(btn, palette)
	btn.pressed.connect(_on_slot_pressed.bind(slot_id))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 16)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 16
	row.offset_right = -16
	row.offset_top = 8
	row.offset_bottom = -8
	var preview_host := Control.new()
	preview_host.custom_minimum_size = Vector2(72, 92)
	preview_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var preview: CharacterPreviewView = PREVIEW_SCRIPT.new() as CharacterPreviewView
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_host.add_child(preview)
	row.add_child(preview_host)
	var name_label := Label.new()
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.text = slot_name
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_label.add_theme_font_size_override("font_size", 22)
	name_label.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name_label)
	btn.add_child(row)
	var appearance := CharacterAppearance.from_dict(entry.get("appearance", {}))
	preview.call_deferred("apply_appearance", appearance)
	return btn


func _on_new_pressed() -> void:
	SceneManager.go_to_character_creation()


func _on_slot_pressed(slot_id: String) -> void:
	if slot_id.is_empty():
		return
	if not GameState.load_slot(slot_id):
		return
	SceneManager.go_to_cottage()
