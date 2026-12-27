class_name PlayerCharacterEditor
extends Control

signal appearance_saved

const OPTION_ROW_SCENE := preload("res://scenes/ui/CharacterOptionRow.tscn")

const STYLE_ROW_SPECS := [
	{"key": "bangs", "title": "Hair"},
	{"key": "hair_highlights", "title": "Highlights"},
]

const HUMAN_COLOR_PARTS := ["skin_color", "eye_color", "hair_color"]
const HUMAN_HIGHLIGHT_COLOR_PART := "hair_highlight_color"

const DEFAULT_COLOR_PART := "skin_color"

@onready var _preview: CharacterPreviewView = %CharacterPreview
@onready var _options_box: VBoxContainer = %OptionsBox
@onready var _color_picker: CharacterColorPicker = %CharacterColorPicker
@onready var _save_button: Button = %SaveCharacterButton
@onready var _unsaved_hint: Label = %UnsavedHint

var _draft := CharacterAppearance.defaults()
var _saved_snapshot := CharacterAppearance.defaults()
var _rows: Dictionary = {}
var _active_color_part := DEFAULT_COLOR_PART


func _get_minimum_size() -> Vector2:
	var box := get_node_or_null("EditorVBox") as Control
	if box == null:
		return custom_minimum_size
	return box.get_combined_minimum_size()


func _ready() -> void:
	_build_style_rows()
	_color_picker.part_selected.connect(_on_color_part_selected)
	_color_picker.color_selected.connect(_on_color_selected)
	_save_button.pressed.connect(_on_save_pressed)
	load_saved()
	update_minimum_size()


func load_saved() -> void:
	_saved_snapshot = GameState.get_character_appearance().duplicate_appearance()
	_draft = _saved_snapshot.duplicate_appearance()
	_active_color_part = DEFAULT_COLOR_PART
	_refresh_all()


func configure_for_creation() -> void:
	_saved_snapshot = CharacterAppearance.defaults()
	_draft = _saved_snapshot.duplicate_appearance()
	_active_color_part = DEFAULT_COLOR_PART
	if _save_button != null:
		_save_button.visible = false
	if _unsaved_hint != null:
		_unsaved_hint.visible = false
	_refresh_all()


func get_draft() -> CharacterAppearance:
	return _draft.duplicate_appearance()


func discard_unsaved() -> void:
	_draft = _saved_snapshot.duplicate_appearance()
	_refresh_all()


func has_unsaved_changes() -> bool:
	return not _draft.matches(_saved_snapshot)


func _build_style_rows() -> void:
	for spec in STYLE_ROW_SPECS:
		var row: CharacterOptionRow = OPTION_ROW_SCENE.instantiate()
		var key: String = spec["key"]
		_options_box.add_child(row)
		row.setup(spec["title"])
		row.arrow_pressed.connect(func(direction: int) -> void: _on_row_arrow(key, direction))
		_rows[key] = row


func _on_row_arrow(key: String, direction: int) -> void:
	_draft.cycle(key, direction)
	if key == "hair_highlights":
		_sync_style_ui()
		if not _draft.hair_highlights_enabled and _active_color_part == HUMAN_HIGHLIGHT_COLOR_PART:
			_active_color_part = "hair_color"
		_refresh_color_picker()
	_refresh_row(key)
	_refresh_preview()
	_update_save_state()


func _on_color_part_selected(part_key: String) -> void:
	_active_color_part = part_key
	_refresh_color_picker()


func _on_color_selected(color_index: int) -> void:
	_draft.set_index(_active_color_part, color_index)
	_refresh_color_picker()
	_refresh_preview()
	_update_save_state()


func _refresh_all() -> void:
	_sync_style_ui()
	_color_picker.set_active_part(_active_color_part)
	_refresh_rows()
	_refresh_color_picker()
	_refresh_preview()
	_update_save_state()


func _sync_style_ui() -> void:
	for spec in STYLE_ROW_SPECS:
		var key: String = spec["key"]
		var row: CharacterOptionRow = _rows.get(key)
		if row == null:
			continue
		row.visible = true
	var color_parts: Array = HUMAN_COLOR_PARTS.duplicate()
	if _draft.hair_highlights_enabled:
		color_parts.append(HUMAN_HIGHLIGHT_COLOR_PART)
	_color_picker.set_visible_parts(color_parts)
	var part_allowed := false
	for part_key in color_parts:
		if str(part_key) == _active_color_part:
			part_allowed = true
			break
	if not part_allowed:
		_active_color_part = DEFAULT_COLOR_PART
		_color_picker.set_active_part(_active_color_part)


func _refresh_preview() -> void:
	if _preview:
		_preview.apply_appearance(_draft)


func _refresh_rows() -> void:
	for key in _rows:
		_refresh_row(key)


func _refresh_row(key: String) -> void:
	var row: CharacterOptionRow = _rows.get(key)
	if row == null:
		return
	row.set_value_text(CharacterAppearance.option_label(key, _draft.get_index(key), _draft))


func _refresh_color_picker() -> void:
	if _color_picker == null:
		return
	_color_picker.set_active_part(_active_color_part)
	_color_picker.set_color_state(
		_draft.get_index(_active_color_part),
		_saved_snapshot.get_index(_active_color_part),
	)


func _update_save_state() -> void:
	var dirty := has_unsaved_changes()
	_save_button.disabled = not dirty
	_unsaved_hint.modulate.a = 1.0 if dirty else 0.0


func _on_save_pressed() -> void:
	if DragScrollContainer.blocks_click(_save_button):
		return
	if not has_unsaved_changes():
		return
	GameState.set_character_appearance(_draft)
	_saved_snapshot = _draft.duplicate_appearance()
	_refresh_color_picker()
	_update_save_state()
	appearance_saved.emit()
