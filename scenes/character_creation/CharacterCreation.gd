extends Control

@onready var _name_input: LineEdit = %NameInput
@onready var _confirm_button: Button = %ConfirmButton
@onready var _back_button: Button = %BackButton
@onready var _title_label: Label = %TitleLabel
@onready var _editor: PlayerCharacterEditor = %PlayerCharacterEditor


func _ready() -> void:
	_style()
	_confirm_button.pressed.connect(_on_confirm_pressed)
	_back_button.pressed.connect(_on_back_pressed)
	_name_input.text_submitted.connect(func(_text: String) -> void: _on_confirm_pressed())
	if _editor != null:
		ProfileMenuTheme.style_character_editor(_editor, ProfileMenuTheme.palette())
		_editor.configure_for_creation()


func _style() -> void:
	var palette := ProfileMenuTheme.palette()
	if _title_label != null:
		_title_label.add_theme_color_override("font_color", palette.title)
	if _confirm_button != null:
		MiniGameTheme.style_wood_button(_confirm_button, palette)
		_confirm_button.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
	if _back_button != null:
		MiniGameTheme.style_wood_button(_back_button, palette)
		_back_button.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
	if _name_input != null:
		_name_input.add_theme_color_override("font_color", palette.text)
		_name_input.add_theme_color_override("font_placeholder_color", palette.muted)


func _on_back_pressed() -> void:
	SceneManager.go_to_save_select()


func _on_confirm_pressed() -> void:
	var chosen_name := _name_input.text.strip_edges()
	if chosen_name.is_empty():
		chosen_name = "Witch"
	var look := CharacterAppearance.defaults()
	if _editor != null:
		look = _editor.get_draft()
	GameState.create_new_slot(chosen_name, look)
	SceneManager.go_to_cottage()
