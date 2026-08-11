extends Control

const JOYSTICK_SCRIPT: GDScript = preload("res://scripts/ui/TouchJoystick.gd")

@onready var _gold_label: Label = %GoldLabel
@onready var _welcome_label: Label = %WelcomeLabel
@onready var _camera_button: Button = %CameraButton
@onready var _profile_button: Button = %ProfileButton
@onready var _profile_menu: PlayerProfileMenu = %PlayerProfileMenu
@onready var _interior_map: Node2D = $ShopInterior

var _player: Node2D = null
var _joystick: CanvasLayer
var _busy := false


func _ready() -> void:
	_player = _interior_map.get_node_or_null("Player")
	_refresh_player_labels()
	var wood := MiniGameTheme.map_palette()
	if _camera_button:
		MiniGameTheme.style_wood_button(_camera_button, wood)
		_camera_button.pressed.connect(_on_camera_button_pressed)
	if _profile_button:
		MiniGameTheme.style_wood_button(_profile_button, wood)
		_profile_button.pressed.connect(_on_profile_button_pressed)
	if _profile_menu:
		_profile_menu.profile_updated.connect(_on_profile_updated)
		_profile_menu.emote_requested.connect(_on_emote_requested)
		_profile_menu.place_item_requested.connect(_on_place_item_requested)
	_setup_joystick()
	call_deferred("_connect_furniture_manager")
	call_deferred("_update_camera_button_label")
	resized.connect(_layout_scene)
	_layout_scene()
	if size.x <= 0.0 or size.y <= 0.0:
		call_deferred("_layout_scene")


func _connect_furniture_manager() -> void:
	var manager := _get_furniture_manager()
	if manager == null:
		return
	if not manager.gold_or_bag_changed.is_connected(_refresh_player_labels):
		manager.gold_or_bag_changed.connect(_refresh_player_labels)
	if not manager.placement_started.is_connected(_on_furniture_placement_started):
		manager.placement_started.connect(_on_furniture_placement_started)
	if not manager.placement_finished.is_connected(_on_furniture_placement_finished):
		manager.placement_finished.connect(_on_furniture_placement_finished)


func _get_furniture_manager() -> InteriorFurnitureManager:
	if _interior_map != null and _interior_map.has_method("get_furniture_manager"):
		return _interior_map.call("get_furniture_manager") as InteriorFurnitureManager
	return (
		_interior_map.get_node_or_null("FurnitureManager") as InteriorFurnitureManager
		if _interior_map != null
		else null
	)


func _setup_joystick() -> void:
	_joystick = JOYSTICK_SCRIPT.new() as CanvasLayer
	_joystick.name = "VirtualJoystick"
	add_child(_joystick)
	if _player != null and _joystick.has_method("bind_player"):
		_joystick.call("bind_player", _player)
	if _joystick.has_method("set_press_filter"):
		_joystick.call("set_press_filter", Callable(self, "try_tap_at_screen"))


func _process(_delta: float) -> void:
	if _joystick == null:
		return
	var blocked := _busy or (_profile_menu != null and _profile_menu.is_open())
	var furniture := _get_furniture_manager()
	if furniture != null and furniture.is_busy():
		blocked = true
	if _joystick.has_method("set_input_enabled"):
		_joystick.call("set_input_enabled", not blocked)


func try_tap_at_screen(screen_pos: Vector2) -> bool:
	if _busy or (_profile_menu != null and _profile_menu.is_open()):
		return false
	var furniture := _get_furniture_manager()
	if furniture != null and furniture.try_tap_at_screen(screen_pos):
		return true
	return false


func _refresh_player_labels() -> void:
	## Generated shop interiors share the One room home layout variant.
	var title := "One room home"
	if _interior_map != null and _interior_map.has_method("get_shop_title"):
		var shop_name := str(_interior_map.call("get_shop_title")).strip_edges()
		if not shop_name.is_empty() and shop_name != "Shop":
			title = "One room home — %s" % shop_name
	_welcome_label.text = title
	_gold_label.text = "Gold: %d" % GameState.gold


func _on_emote_requested(emote_id: String) -> void:
	if _player != null and _player.has_method("show_emote"):
		_player.call("show_emote", emote_id, 5.0)


func _on_profile_updated() -> void:
	_refresh_player_labels()
	if _player and _player.has_method("refresh_appearance"):
		_player.refresh_appearance()


func _on_place_item_requested(item_id: String) -> void:
	var manager := _get_furniture_manager()
	if manager == null:
		return
	if not DecorCatalog.is_interior_placeable(item_id):
		return
	manager.begin_place_from_inventory(item_id)


func _on_furniture_placement_started() -> void:
	_busy = true
	_set_player_locked(true)
	if _joystick != null and _joystick.has_method("set_input_enabled"):
		_joystick.call("set_input_enabled", false)


func _on_furniture_placement_finished() -> void:
	_busy = false
	_set_player_locked(false)


func _set_player_locked(locked: bool) -> void:
	if _player != null and _player.has_method("set_movement_enabled"):
		_player.call("set_movement_enabled", not locked)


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
		_camera_button.text = _player.get_camera_zoom_label()


func _layout_scene() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	if _interior_map.has_method("fit_to_viewport"):
		_interior_map.fit_to_viewport()
