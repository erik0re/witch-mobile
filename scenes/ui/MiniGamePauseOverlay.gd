extends CanvasLayer

const _UI := preload("res://scripts/ui/MiniGameUi.gd")
const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")

@export var theme_id: String = "map"

@onready var _menu_root: Control = %MenuRoot
@onready var _resume_button: Button = %ResumeButton
@onready var _return_button: Button = %ReturnButton


func _ready() -> void:
	_UI.make_process_always(self)
	_menu_root.visible = false
	_resume_button.pressed.connect(close_menu)
	_return_button.pressed.connect(_quit_to_selection)
	call_deferred("_apply_theme")


func _apply_theme() -> void:
	_UI.decorate_pause_overlay(self, _THEME.palette_for_id(theme_id))


func open_menu() -> void:
	_menu_root.visible = true
	get_tree().paused = true


func close_menu() -> void:
	_menu_root.visible = false
	get_tree().paused = false


func _quit_to_selection() -> void:
	_menu_root.visible = false
	get_tree().paused = false
	var host := get_parent()
	if host != null and host.has_method("settle_run_from_pause"):
		host.call("settle_run_from_pause")
		return
	GameState.award_current_level_gold_if_needed()
	SceneManager.go_to_level_selection()
