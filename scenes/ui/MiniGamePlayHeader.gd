extends CanvasLayer

const _UI := preload("res://scripts/ui/MiniGameUi.gd")
const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")

@export var theme_id: String = "map"

@onready var _pause_button: Button = %PauseButton
@onready var _encyclopedia_button: Button = %EncyclopediaButton


func _ready() -> void:
	_UI.make_process_always(self)
	_pause_button.pressed.connect(_on_pause_pressed)
	_encyclopedia_button.pressed.connect(_on_encyclopedia_pressed)
	call_deferred("_apply_theme")


func _apply_theme() -> void:
	_UI.decorate_play_header(self, _THEME.palette_for_id(theme_id))
	_UI.apply_play_header_layout(self)


func _on_pause_pressed() -> void:
	var pause := get_parent().find_child("MiniGamePauseOverlay", false, false)
	if pause != null and pause.has_method("open_menu"):
		pause.open_menu()


func _on_encyclopedia_pressed() -> void:
	var encyclopedia := get_parent().find_child("MiniGameEncyclopediaOverlay", false, false)
	if encyclopedia != null and encyclopedia.has_method("open"):
		encyclopedia.open()
