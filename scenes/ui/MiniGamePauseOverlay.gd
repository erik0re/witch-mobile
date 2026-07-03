extends CanvasLayer

@onready var _pause_button: Button = %PauseButton
@onready var _menu_root: Control = %MenuRoot
@onready var _resume_button: Button = %ResumeButton
@onready var _return_button: Button = %ReturnButton


func _ready() -> void:
	_make_pause_friendly(self)
	_menu_root.visible = false
	_pause_button.pressed.connect(_open_menu)
	_resume_button.pressed.connect(_close_menu)
	_return_button.pressed.connect(_return_to_selection)


func _make_pause_friendly(node: Node) -> void:
	node.process_mode = Node.PROCESS_MODE_ALWAYS
	for child in node.get_children():
		_make_pause_friendly(child)


func _open_menu() -> void:
	_menu_root.visible = true
	get_tree().paused = true


func _close_menu() -> void:
	_menu_root.visible = false
	get_tree().paused = false


func _return_to_selection() -> void:
	_menu_root.visible = false
	SceneManager.go_to_level_selection()
