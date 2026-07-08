extends Control

@onready var _name_input: LineEdit = %NameInput
@onready var _confirm_button: Button = %ConfirmButton


func _ready() -> void:
	_confirm_button.pressed.connect(_on_confirm_pressed)
	_name_input.text_submitted.connect(func(_text: String) -> void: _on_confirm_pressed())


func _on_confirm_pressed() -> void:
	var chosen_name := _name_input.text.strip_edges()
	if chosen_name.is_empty():
		chosen_name = "Witch"
	GameState.set_player_name(chosen_name)
	GameState.set_character_appearance(CharacterAppearance.defaults())
	SceneManager.go_to_cottage()
