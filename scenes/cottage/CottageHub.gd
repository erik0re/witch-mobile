extends ForestHubBase
## Hub chrome for Forest Home (the cottage clearing). Map-specific systems live
## on ForestHome itself; this hub names the map and wires taps and the
## Inventory list to pet cards and outdoor stumps (place, move, decorate).


func _map_node_name() -> String:
	return "ForestHome"


func _configure_joystick() -> void:
	if _joystick != null and _joystick.has_method("set_press_filter"):
		_joystick.call("set_press_filter", Callable(self, "try_tap_at_screen"))


func _hub_ready() -> void:
	var decor := _decor_manager()
	if decor == null:
		return
	decor.inventory_should_open.connect(_on_decor_inventory_open)
	decor.gold_or_bag_changed.connect(_refresh_player_labels)
	decor.placement_started.connect(_on_decor_placement_started)
	decor.placement_finished.connect(_on_decor_placement_finished)
	if _home_menu != null:
		_home_menu.closed.connect(_on_home_menu_closed)
		_home_menu.enable_inventory_place()
		_home_menu.inventory_place_requested.connect(_on_inventory_place)


func _is_input_blocked() -> bool:
	var decor := _decor_manager()
	return decor != null and decor.is_busy()


func _decor_manager() -> ForestDecorManager:
	if _play_map != null and _play_map.has_method("get_decor_manager"):
		return _play_map.get_decor_manager() as ForestDecorManager
	return null


## Joystick press filter: a stump's action menu, then a pet's card.
func try_tap_at_screen(screen_pos: Vector2) -> bool:
	if _home_menu != null and _home_menu.is_open():
		return false
	if _profile_menu != null and _profile_menu.is_open():
		return false
	var decor := _decor_manager()
	if decor != null and decor.try_tap_at_screen(screen_pos):
		return true
	return try_show_pet_card_at(screen_pos)


## Tapping a stump in the Inventory list starts placing it; while decorating a
## stump, tapping a decoration puts it on.
func _on_inventory_item_tapped(item_id: String) -> void:
	var decor := _decor_manager()
	if decor == null:
		return
	if decor.is_decorating():
		if decor.try_apply_decoration(item_id):
			_home_menu.close()
		return
	if DecorCatalog.is_outdoor_placeable(item_id):
		_home_menu.close()
		decor.begin_place_from_inventory(item_id)


func _on_inventory_place(item_id: String) -> void:
	var decor := _decor_manager()
	if decor == null or _home_menu == null:
		return
	if not DecorCatalog.is_outdoor_placeable(item_id):
		return
	_home_menu.close()
	decor.begin_place_from_inventory(item_id)


func _on_decor_inventory_open(_filter_tag: String) -> void:
	if _home_menu != null:
		_home_menu.open_list(HomeButtonCatalog.INVENTORY, true)


func _on_home_menu_closed() -> void:
	var decor := _decor_manager()
	if decor != null:
		decor.cancel_decorate()


func _on_decor_placement_started() -> void:
	_busy = true
	_set_player_locked(true)
	_sync_joystick_input()


func _on_decor_placement_finished() -> void:
	_busy = false
	_set_player_locked(false)
	_refresh_player_labels()
	_sync_joystick_input()


func _set_player_locked(locked: bool) -> void:
	if _player != null and _player.has_method("set_movement_enabled"):
		_player.set_movement_enabled(not locked)
	if _bottom_bar != null:
		_bottom_bar.visible = not locked
