extends Control

@onready var _adventure_button: Button = %AdventureButton
@onready var _gold_label: Label = %GoldLabel
@onready var _welcome_label: Label = %WelcomeLabel
@onready var _camera_button: Button = %CameraButton
@onready var _profile_button: Button = %ProfileButton
@onready var _profile_menu: PlayerProfileMenu = %PlayerProfileMenu
@onready var _forest_home: Node2D = $ForestHome

var _player: Node2D = null


func _ready() -> void:
	_refresh_player_labels()
	MiniGameTheme.style_wood_button(_adventure_button, MiniGameTheme.map_palette())
	_adventure_button.pressed.connect(func() -> void: SceneManager.go_to_world_map())
	_player = _forest_home.get_node_or_null("Player")
	if _camera_button:
		_camera_button.pressed.connect(_on_camera_button_pressed)
	if _profile_button:
		_profile_button.pressed.connect(_on_profile_button_pressed)
	if _profile_menu:
		_profile_menu.profile_updated.connect(_on_profile_updated)
	call_deferred("_update_camera_button_label")
	resized.connect(_layout_scene)
	_layout_scene()
	if size.x <= 0.0 or size.y <= 0.0:
		call_deferred("_layout_scene")


func _refresh_player_labels() -> void:
	_welcome_label.text = "Welcome home, %s!" % GameState.player_name
	_gold_label.text = "Gold: %d" % GameState.gold


func _on_profile_updated() -> void:
	_refresh_player_labels()
	if _player and _player.has_method("refresh_appearance"):
		_player.refresh_appearance()


func _on_profile_button_pressed() -> void:
	if _profile_menu:
		_profile_menu.toggle()


func _on_camera_button_pressed() -> void:
	if _player and _player.has_method("cycle_camera_zoom"):
		_player.cycle_camera_zoom()
	_update_camera_button_label()


func _update_camera_button_label() -> void:
	if _camera_button == null or _player == null:
		return
	if _player.has_method("get_camera_zoom_label"):
		_camera_button.text = "Camera: %s" % _player.get_camera_zoom_label()


func _layout_scene() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_forest_home.fit_to_viewport()
