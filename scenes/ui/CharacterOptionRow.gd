class_name CharacterOptionRow
extends HBoxContainer

signal arrow_pressed(direction: int)

const HIGHLIGHT_COLOR := Color(0.92, 0.72, 0.28, 1.0)
const NORMAL_COLOR := Color(1.0, 1.0, 1.0, 1.0)

@onready var _left_button: Button = %LeftButton
@onready var _title_label: Label = %TitleLabel
@onready var _value_label: Label = %ValueLabel
@onready var _right_button: Button = %RightButton


var _pending_title := ""
var _pending_value := ""


func _ready() -> void:
	_left_button.pressed.connect(func() -> void: _on_arrow_pressed(-1))
	_right_button.pressed.connect(func() -> void: _on_arrow_pressed(1))
	_apply_labels()


func setup(title: String, value_text: String = "") -> void:
	_pending_title = title
	_pending_value = value_text
	if is_node_ready():
		_apply_labels()


func set_value_text(value_text: String) -> void:
	_pending_value = value_text
	if is_node_ready():
		_value_label.text = value_text


func _apply_labels() -> void:
	_title_label.text = _pending_title
	_value_label.text = _pending_value


func _on_arrow_pressed(direction: int) -> void:
	if DragScrollContainer.blocks_click(self):
		return
	var button := _left_button if direction < 0 else _right_button
	_flash_button(button)
	arrow_pressed.emit(direction)


func _flash_button(button: Button) -> void:
	button.modulate = HIGHLIGHT_COLOR
	var tween := create_tween()
	tween.tween_property(button, "modulate", NORMAL_COLOR, 0.22).set_trans(Tween.TRANS_SINE)
