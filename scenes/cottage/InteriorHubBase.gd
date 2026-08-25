class_name InteriorHubBase
extends CottagePlayHubBase
## Indoor hubs (home + shops). Same HUD as outdoors; this layer adds furniture.

func _map_node_name() -> String:
	return "HomeInterior"


func _background_color() -> Color:
	return ForestTopHud.INTERIOR_BG


func _map_overlay_player() -> Node2D:
	return null


func _configure_profile_menu() -> void:
	if _profile_menu == null:
		return
	_profile_menu.place_item_requested.connect(_on_place_item_requested)


func _configure_joystick() -> void:
	if _joystick != null and _joystick.has_method("set_press_filter"):
		_joystick.call("set_press_filter", Callable(self, "try_tap_at_screen"))


func _hub_ready() -> void:
	call_deferred("_connect_furniture_manager")


func _is_input_blocked() -> bool:
	var furniture := _get_furniture_manager()
	return furniture != null and furniture.is_busy()


func _can_open_map() -> bool:
	if not super._can_open_map():
		return false
	if _busy:
		return false
	var furniture := _get_furniture_manager()
	if furniture != null and furniture.is_busy():
		return false
	return true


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
	if _play_map == null:
		return null
	if _play_map.has_method("get_furniture_manager"):
		return _play_map.call("get_furniture_manager") as InteriorFurnitureManager
	return _play_map.get_node_or_null("FurnitureManager") as InteriorFurnitureManager


func try_tap_at_screen(screen_pos: Vector2) -> bool:
	if _busy or (_profile_menu != null and _profile_menu.is_open()):
		return false
	if _forest_map_overlay != null and _forest_map_overlay.is_open():
		return true
	var furniture := _get_furniture_manager()
	if furniture != null and furniture.try_tap_at_screen(screen_pos):
		return true
	return false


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
	if _forest_map_overlay != null and _forest_map_overlay.is_open():
		_forest_map_overlay.close()
	if _joystick != null and _joystick.has_method("set_input_enabled"):
		_joystick.call("set_input_enabled", false)


func _on_furniture_placement_finished() -> void:
	_busy = false
	_set_player_locked(false)


func _set_player_locked(locked: bool) -> void:
	if _player != null and _player.has_method("set_movement_enabled"):
		_player.call("set_movement_enabled", not locked)
