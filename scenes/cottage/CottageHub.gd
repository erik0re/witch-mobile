extends Control

const MAP_OVERLAY_SCRIPT := preload("res://scenes/ui/ForestAreaMapOverlay.gd")
const JOYSTICK_SCRIPT: GDScript = preload("res://scripts/ui/TouchJoystick.gd")

@onready var _adventure_button: Button = %AdventureButton
@onready var _gold_label: Label = %GoldLabel
@onready var _welcome_label: Label = %WelcomeLabel
@onready var _camera_button: Button = %CameraButton
@onready var _profile_button: Button = %ProfileButton
@onready var _map_button: Button = %MapButton
@onready var _profile_menu: PlayerProfileMenu = %PlayerProfileMenu
@onready var _forest_home: Node2D = $ForestHome

var _player: Node2D = null
var _forest_map_overlay: ForestAreaMapOverlay
var _joystick: CanvasLayer


func _ready() -> void:
	_refresh_player_labels()
	MiniGameTheme.style_wood_button(_adventure_button, MiniGameTheme.map_palette())
	_adventure_button.pressed.connect(func() -> void: SceneManager.go_to_world_map())
	_player = _forest_home.get_node_or_null("Player")
	var wood := MiniGameTheme.map_palette()
	if _camera_button:
		MiniGameTheme.style_wood_button(_camera_button, wood)
		_camera_button.pressed.connect(_on_camera_button_pressed)
	if _profile_button:
		MiniGameTheme.style_wood_button(_profile_button, wood)
		_profile_button.pressed.connect(_on_profile_button_pressed)
	if _map_button:
		MiniGameTheme.style_wood_button(_map_button, wood)
		_map_button.pressed.connect(_on_map_button_pressed)
	if _profile_menu:
		_profile_menu.profile_updated.connect(_on_profile_updated)
		_profile_menu.emote_requested.connect(_on_emote_requested)
	_setup_forest_map_overlay()
	_setup_clock_label()
	_setup_joystick()
	call_deferred("_update_camera_button_label")
	resized.connect(_layout_scene)
	_layout_scene()
	if size.x <= 0.0 or size.y <= 0.0:
		call_deferred("_layout_scene")


func _setup_joystick() -> void:
	_joystick = JOYSTICK_SCRIPT.new() as CanvasLayer
	_joystick.name = "VirtualJoystick"
	add_child(_joystick)
	if _player != null and _joystick.has_method("bind_player"):
		_joystick.call("bind_player", _player)


func _process(_delta: float) -> void:
	_sync_joystick_input()


func _sync_joystick_input() -> void:
	if _joystick == null:
		return
	var blocked := false
	if _forest_map_overlay != null and _forest_map_overlay.is_open():
		blocked = true
	if _profile_menu != null and _profile_menu.is_open():
		blocked = true
	if _joystick.has_method("set_input_enabled"):
		_joystick.call("set_input_enabled", not blocked)


func _setup_clock_label() -> void:
	var top_bar := get_node_or_null("TopControlsCanvas/TopBar/TopBarRow") as HBoxContainer
	ForestHudClock.attach(top_bar, 0)


func _setup_forest_map_overlay() -> void:
	_forest_map_overlay = MAP_OVERLAY_SCRIPT.new() as ForestAreaMapOverlay
	_forest_map_overlay.name = "ForestAreaMapOverlay"
	add_child(_forest_map_overlay)


func _on_map_button_pressed() -> void:
	if _forest_map_overlay == null:
		return
	_forest_map_overlay.toggle("home", _player)


func await_initial_load() -> void:
	if _forest_home != null and _forest_home.has_method("await_initial_load"):
		await _forest_home.await_initial_load()


func _refresh_player_labels() -> void:
	_welcome_label.text = "Welcome home, %s!" % GameState.player_name
	_gold_label.text = "Gold: %d" % GameState.gold


func _on_profile_updated() -> void:
	_refresh_player_labels()
	if _player and _player.has_method("refresh_appearance"):
		_player.refresh_appearance()


func _on_emote_requested(emote_id: String) -> void:
	if _player != null and _player.has_method("show_emote"):
		_player.call("show_emote", emote_id, 5.0)


func _on_profile_button_pressed() -> void:
	if _forest_map_overlay != null and _forest_map_overlay.is_open():
		_forest_map_overlay.close()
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
		_camera_button.text = _player.get_camera_zoom_label()


func _layout_scene() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_forest_home.fit_to_viewport()
