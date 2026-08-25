class_name CottagePlayHubBase
extends Control
## Shared forest play HUD for outdoor + indoor hubs. Chrome is mounted from
## ForestTopHud (the visual source of truth). Subclasses supply the map.

const MAP_OVERLAY_SCRIPT := preload("res://scenes/ui/ForestAreaMapOverlay.gd")
const JOYSTICK_SCRIPT: GDScript = preload("res://scripts/ui/TouchJoystick.gd")

var _gold_label: Label
var _camera_button: Button
var _profile_button: Button
var _profile_menu: PlayerProfileMenu
var _top_bar: MarginContainer
var _bottom_bar: MarginContainer

var _play_map: Node2D
var _player: Node2D = null
var _joystick: CanvasLayer
var _forest_map_overlay: ForestAreaMapOverlay
var _fps_label: Label
var _busy := false
var _door_prompt: DoorPromptController


func _enter_tree() -> void:
	if _top_bar != null:
		return
	var chrome := ForestTopHud.mount(self, _background_color())
	_top_bar = chrome.get("top_bar") as MarginContainer
	_gold_label = chrome.get("gold_label") as Label
	_profile_button = chrome.get("profile_button") as Button
	_camera_button = chrome.get("camera_button") as Button
	_profile_menu = chrome.get("profile_menu") as PlayerProfileMenu
	_bottom_bar = chrome.get("bottom_bar") as MarginContainer


func _ready() -> void:
	_play_map = get_node_or_null(_map_node_name()) as Node2D
	_player = _play_map.get_node_or_null("Player") if _play_map != null else null
	_refresh_player_labels()
	if _camera_button:
		_camera_button.pressed.connect(_on_camera_button_pressed)
	if _profile_button:
		_profile_button.pressed.connect(_on_profile_button_pressed)
	if _profile_menu:
		_profile_menu.profile_updated.connect(_on_profile_updated)
		_profile_menu.emote_requested.connect(_on_emote_requested)
		_configure_profile_menu()
	_setup_top_hud()
	_setup_forest_map_overlay()
	_setup_joystick()
	_setup_door_prompt()
	_hub_ready()
	call_deferred("_update_camera_button_label")
	resized.connect(_layout_scene)
	_layout_scene()
	if size.x <= 0.0 or size.y <= 0.0:
		call_deferred("_layout_scene")


func _process(delta: float) -> void:
	if _door_prompt != null:
		_door_prompt.poll()
	_hub_process(delta)
	_sync_joystick_input()
	if _show_fps_overlay() and _fps_label != null:
		_fps_label.text = "FPS %d" % Engine.get_frames_per_second()


## --- Virtual hooks --------------------------------------------------------------


func _map_node_name() -> String:
	return ""


func _forest_area_id() -> String:
	return "home"


func _background_color() -> Color:
	return ForestTopHud.FOREST_BG


func _show_fps_overlay() -> bool:
	return true


func _configure_profile_menu() -> void:
	pass


func _configure_joystick() -> void:
	pass


func _hub_ready() -> void:
	pass


func _hub_process(_delta: float) -> void:
	pass


func _is_input_blocked() -> bool:
	return false


func _can_open_map() -> bool:
	if _profile_menu != null and _profile_menu.is_open():
		return false
	return true


func _map_overlay_player() -> Node2D:
	return _player


func _on_profile_updated_extra() -> void:
	pass


## --- Shared chrome --------------------------------------------------------------


func _setup_top_hud() -> void:
	var hud := ForestTopHud.setup(
		_top_bar,
		_gold_label,
		[_profile_button, _camera_button],
		{"show_fps": _show_fps_overlay(), "fps_label": _fps_label},
	)
	_fps_label = hud.get("fps_label", null) as Label


func _setup_forest_map_overlay() -> void:
	_forest_map_overlay = MAP_OVERLAY_SCRIPT.new() as ForestAreaMapOverlay
	_forest_map_overlay.name = "ForestAreaMapOverlay"
	add_child(_forest_map_overlay)


func _setup_door_prompt() -> void:
	_door_prompt = DoorPromptController.new() as DoorPromptController
	add_child(_door_prompt)
	_door_prompt.setup(
		self,
		func() -> Node2D: return _play_map,
		Callable(self, "_door_prompt_blocked"),
	)


func _door_prompt_blocked() -> bool:
	if _is_input_blocked():
		return true
	if _profile_menu != null and _profile_menu.is_open():
		return true
	if _forest_map_overlay != null and _forest_map_overlay.is_open():
		return true
	return false


func _setup_joystick() -> void:
	_joystick = JOYSTICK_SCRIPT.new() as CanvasLayer
	_joystick.name = "VirtualJoystick"
	add_child(_joystick)
	if _player != null and _joystick.has_method("bind_player"):
		_joystick.call("bind_player", _player)
	_configure_joystick()


func _sync_joystick_input() -> void:
	if _joystick == null:
		return
	var blocked := _busy or _is_input_blocked()
	if _forest_map_overlay != null and _forest_map_overlay.is_open():
		blocked = true
	if _profile_menu != null and _profile_menu.is_open():
		blocked = true
	if _joystick.has_method("set_input_enabled"):
		_joystick.call("set_input_enabled", not blocked)


func await_initial_load() -> void:
	if _play_map != null and _play_map.has_method("await_initial_load"):
		await _play_map.await_initial_load()


func _refresh_player_labels() -> void:
	if _gold_label != null:
		ForestTopHud.format_gold_amount(_gold_label)


func _on_profile_updated() -> void:
	_refresh_player_labels()
	if _player != null and _player.has_method("refresh_appearance"):
		_player.refresh_appearance()
	var wand_hud := get_node_or_null("WandModeHud")
	if wand_hud != null and wand_hud.has_method("refresh_adventure_icon"):
		wand_hud.call("refresh_adventure_icon")
	_on_profile_updated_extra()


func _on_emote_requested(emote_id: String) -> void:
	if _player != null and _player.has_method("show_emote"):
		_player.call("show_emote", emote_id, 5.0)


func _on_profile_button_pressed() -> void:
	if _forest_map_overlay != null and _forest_map_overlay.is_open():
		_forest_map_overlay.close()
	if _profile_menu:
		_profile_menu.toggle()


func open_forest_map() -> void:
	if _forest_map_overlay == null:
		return
	if not _can_open_map():
		return
	_forest_map_overlay.toggle(_forest_area_id(), _map_overlay_player())


func _on_camera_button_pressed() -> void:
	if _player != null and _player.has_method("cycle_camera_zoom"):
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
	if _play_map != null and _play_map.has_method("fit_to_viewport"):
		_play_map.fit_to_viewport()


func get_bottom_bar() -> MarginContainer:
	return _bottom_bar
