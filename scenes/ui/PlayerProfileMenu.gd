class_name PlayerProfileMenu
extends CanvasLayer

signal profile_updated

@onready var _root: Control = %Root
@onready var _name_value: Label = %NameValue
@onready var _name_edit: LineEdit = %NameEdit
@onready var _edit_button: Button = %EditButton
@onready var _save_button: Button = %SaveButton
@onready var _cancel_button: Button = %CancelButton
@onready var _gold_value: Label = %GoldValue
@onready var _panel: PanelContainer = %Panel

var _editing_name := false
var _name_before_edit := ""


func _ready() -> void:
	_root.visible = false
	_edit_button.pressed.connect(_start_name_edit)
	_save_button.pressed.connect(_save_name_edit)
	_cancel_button.pressed.connect(_cancel_name_edit)
	_name_edit.text_submitted.connect(func(_text: String) -> void: _save_name_edit())
	get_viewport().size_changed.connect(_update_panel_size)
	call_deferred("_update_panel_size")


func is_open() -> bool:
	return _root.visible


func toggle() -> void:
	if _root.visible:
		close_menu()
	else:
		open_menu()


func open_menu() -> void:
	_cancel_name_edit()
	_refresh()
	_root.visible = true


func close_menu() -> void:
	if _editing_name:
		_cancel_name_edit()
	_root.visible = false


func _refresh() -> void:
	_name_value.text = GameState.player_name
	_gold_value.text = str(GameState.gold)


func _update_panel_size() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	_panel.custom_minimum_size = viewport_size * 0.5


func _start_name_edit() -> void:
	if _editing_name:
		return
	_editing_name = true
	_name_before_edit = GameState.player_name
	_name_value.visible = false
	_name_edit.visible = true
	_name_edit.text = _name_before_edit
	_edit_button.visible = false
	_save_button.visible = true
	_cancel_button.visible = true
	_name_edit.grab_focus()
	_name_edit.caret_column = _name_edit.text.length()


func _save_name_edit() -> void:
	var trimmed := _name_edit.text.strip_edges()
	if trimmed.is_empty():
		_cancel_name_edit()
		return
	GameState.set_player_name(trimmed)
	_end_name_edit()
	_refresh()
	profile_updated.emit()


func _cancel_name_edit() -> void:
	if not _editing_name:
		return
	_name_edit.text = _name_before_edit
	_end_name_edit()
	_refresh()


func _end_name_edit() -> void:
	_editing_name = false
	_name_value.visible = true
	_name_edit.visible = false
	_edit_button.visible = true
	_save_button.visible = false
	_cancel_button.visible = false
