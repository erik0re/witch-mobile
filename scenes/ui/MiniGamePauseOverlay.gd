extends CanvasLayer

const _UI := preload("res://scripts/ui/MiniGameUi.gd")
const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")

@export var theme_id: String = "map"

@onready var _menu_root: Control = %MenuRoot
@onready var _resume_button: Button = %ResumeButton
@onready var _restart_button: Button = %RestartButton
@onready var _book_button: Button = %BookButton
@onready var _hint_button: Button = %HintButton
@onready var _return_button: Button = %ReturnButton

var _opened_subpanel := false


func _ready() -> void:
	_UI.make_process_always(self)
	_menu_root.visible = false
	_resume_button.pressed.connect(close_menu)
	_restart_button.pressed.connect(_restart_run)
	_book_button.pressed.connect(_open_book)
	_hint_button.pressed.connect(_open_hint)
	_return_button.pressed.connect(_quit_to_selection)
	call_deferred("_bind_subpanels")
	call_deferred("_apply_theme")


func _apply_theme() -> void:
	_UI.decorate_pause_overlay(self, _THEME.palette_for_id(theme_id))


func _bind_subpanels() -> void:
	var book := _encyclopedia()
	if book != null and book.has_signal("closed") and not book.closed.is_connected(_on_subpanel_closed):
		book.closed.connect(_on_subpanel_closed)
	var hint := _hint_control()
	if hint != null and not hint.hint_toggled.is_connected(_on_hint_toggled):
		hint.hint_toggled.connect(_on_hint_toggled)


func open_menu() -> void:
	_opened_subpanel = false
	_menu_root.visible = true
	get_tree().paused = true


func close_menu() -> void:
	_opened_subpanel = false
	_menu_root.visible = false
	get_tree().paused = false


func _restart_run() -> void:
	close_menu()
	var hud := _play_hud()
	if hud != null and hud.has_method("request_restart"):
		hud.request_restart()
	elif hud != null:
		hud.restart_pressed.emit()


func _open_book() -> void:
	var book := _encyclopedia()
	if book == null or not book.has_method("open"):
		return
	_opened_subpanel = true
	_menu_root.visible = false
	book.open()


func _open_hint() -> void:
	var hint := _hint_control()
	if hint == null:
		return
	_opened_subpanel = true
	_menu_root.visible = false
	hint.open_hint()


func _on_hint_toggled(is_open: bool) -> void:
	if not is_open:
		_on_subpanel_closed()


func _on_subpanel_closed() -> void:
	if not _opened_subpanel:
		return
	_opened_subpanel = false
	if get_tree().paused:
		_menu_root.visible = true


func _quit_to_selection() -> void:
	_menu_root.visible = false
	get_tree().paused = false
	var host := get_parent()
	if host != null and host.has_method("settle_run_from_pause"):
		host.call("settle_run_from_pause")
		return
	GameState.award_current_level_gold_if_needed()
	SceneManager.go_to_level_selection()


func _play_hud() -> MiniGamePlayHud:
	return get_parent().find_child("MiniGamePlayHud", false, false) as MiniGamePlayHud


func _encyclopedia() -> CanvasLayer:
	return get_parent().find_child("MiniGameEncyclopediaOverlay", false, false) as CanvasLayer


func _hint_control() -> MiniGameHintControl:
	var hud := _play_hud()
	if hud != null:
		return hud.get_hint_control()
	return get_parent().find_child("MiniGameHintControl", true, false) as MiniGameHintControl
