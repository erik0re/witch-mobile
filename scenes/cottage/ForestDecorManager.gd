class_name ForestDecorManager
extends Node2D
## Spawns / edits / decorates outdoor hangout stumps in Forest Two.

signal placement_started
signal placement_finished
signal decorate_requested(stump_uid: String)
signal inventory_should_open(filter_tag: String)
signal gold_or_bag_changed

var _forest: Node2D
var _stumps: Dictionary = {} ## uid -> ForestDecorStump
var _edit_stump: ForestDecorStump = null
var _placing_new := false
var _decorate_uid := ""
var _action_layer: CanvasLayer
var _action_panel: PanelContainer
var _action_buttons: VBoxContainer
var _action_target: ForestDecorStump = null
var _edit_pad: Control
var _menu_dismiss_pad: Control
var _edit_dragging := false
var _edit_pressing := false
var _edit_moved := false
var _edit_grab_offset := Vector2.ZERO
var _edit_press_screen := Vector2.ZERO


func setup(forest: Node2D) -> void:
	_forest = forest
	name = "DecorManager"
	z_index = 5
	if _action_layer == null:
		_build_action_ui()
	reload_from_save()


func reload_from_save() -> void:
	_clear_all()
	for entry in GameState.get_placed_decor():
		_spawn_from_entry(entry)


func is_busy() -> bool:
	return _edit_stump != null or not _decorate_uid.is_empty()


func is_decorating() -> bool:
	return not _decorate_uid.is_empty()


func get_decorate_uid() -> String:
	return _decorate_uid


func get_stumps() -> Array:
	return _stumps.values()


func try_tap_at_screen(screen_pos: Vector2) -> bool:
	## Preferred: screen-space hit (correct under ForestTwo fit-scale + camera).
	if _edit_stump != null:
		return false
	var stump := get_stump_at_screen(screen_pos)
	if stump == null:
		return false
	_on_stump_tapped(stump)
	return true


func try_tap_at_world(world_pos: Vector2) -> bool:
	if _edit_stump != null:
		return false
	var stump := get_stump_at_world(world_pos)
	if stump == null:
		return false
	_on_stump_tapped(stump)
	return true


func get_stump_at_screen(screen_pos: Vector2) -> ForestDecorStump:
	var best: ForestDecorStump = null
	var best_d := INF
	for stump_v in _stumps.values():
		var stump := stump_v as ForestDecorStump
		if stump == null or not is_instance_valid(stump) or stump.is_edit_mode():
			continue
		if not stump.contains_screen_point(screen_pos):
			continue
		var screen_center := stump.get_global_transform_with_canvas() * Vector2.ZERO
		var d := screen_pos.distance_squared_to(screen_center)
		if d < best_d:
			best_d = d
			best = stump
	return best


func get_stump_at_world(world_pos: Vector2) -> ForestDecorStump:
	var best: ForestDecorStump = null
	var best_d := INF
	for stump_v in _stumps.values():
		var stump := stump_v as ForestDecorStump
		if stump == null or not is_instance_valid(stump) or stump.is_edit_mode():
			continue
		if not stump.contains_world_point(world_pos):
			continue
		var d := world_pos.distance_squared_to(stump.global_position)
		if d < best_d:
			best_d = d
			best = stump
	return best


func get_nearby_sit_stump(forest_pos: Vector2, radius: float = 48.0) -> ForestDecorStump:
	## `forest_pos` is ForestTwo-local (same space as stump feet).
	var best: ForestDecorStump = null
	var best_d := radius
	for stump_v in _stumps.values():
		var stump := stump_v as ForestDecorStump
		if stump == null or not is_instance_valid(stump) or stump.is_edit_mode():
			continue
		if _stump_busy_with_pet(stump):
			continue
		var d := forest_pos.distance_to(stump.get_feet_world())
		if d <= best_d:
			best_d = d
			best = stump
	return best


func _stump_busy_with_pet(stump: ForestDecorStump) -> bool:
	if stump == null:
		return true
	var slot := stump.get_pet_slot()
	if slot != null:
		for child in slot.get_children():
			if child is CottagePet:
				return true
	## Climbing / walking-toward also reserves the seat so a second pet doesn't
	## jitter on the approach until the sitter leaves.
	if _forest == null:
		return false
	for root_name in ["CottagePets", "AmbientPets"]:
		var root := _forest.get_node_or_null(root_name)
		if root == null:
			continue
		for child in root.get_children():
			if not (child is CottagePet):
				continue
			var pet := child as CottagePet
			if pet.get_climb_stump() == stump:
				return true
			if pet.get_seek_target_stump() == stump:
				return true
	return false


func begin_place_from_inventory(item_id: String) -> bool:
	if not DecorCatalog.is_outdoor_placeable(item_id):
		return false
	if GameState.count_item(item_id) <= 0:
		return false
	if _edit_stump != null:
		return false
	var spawn_pos := _default_place_position()
	var uid := _make_uid()
	var stump := _create_stump(uid, spawn_pos, {})
	_placing_new = true
	_enter_edit(stump)
	placement_started.emit()
	return true


func begin_move(stump: ForestDecorStump) -> void:
	if stump == null:
		return
	_placing_new = false
	_enter_edit(stump)
	placement_started.emit()


func cancel_edit(return_to_inventory_if_new: bool = true) -> void:
	if _edit_stump == null:
		return
	var stump := _edit_stump
	_hide_actions()
	_exit_edit_input()
	if _placing_new and return_to_inventory_if_new:
		_stumps.erase(stump.decor_uid)
		stump.queue_free()
	else:
		## Restore last saved position if move cancelled — reload entry.
		var saved := _find_saved(stump.decor_uid)
		if not saved.is_empty():
			stump.set_feet_world(Vector2(float(saved.get("x", 0.0)), float(saved.get("y", 0.0))))
		stump.set_edit_mode(false)
	_edit_stump = null
	_placing_new = false
	placement_finished.emit()
	if _forest != null and _forest.has_method("notify_nav_obstacles_changed"):
		_forest.call("notify_nav_obstacles_changed")


func finish_edit() -> bool:
	if _edit_stump == null:
		return false
	_edit_stump.refresh_collision_state(_forest)
	if not _edit_stump.is_placement_valid():
		return false
	var stump := _edit_stump
	if _placing_new:
		if GameState.remove_item(DecorCatalog.ITEM_STUMP, 1) < 1:
			cancel_edit(true)
			return false
	stump.set_edit_mode(false)
	GameState.upsert_placed_decor(stump.to_save_dict())
	_edit_stump = null
	_placing_new = false
	_hide_actions()
	_exit_edit_input()
	placement_finished.emit()
	gold_or_bag_changed.emit()
	if _forest != null and _forest.has_method("notify_nav_obstacles_changed"):
		_forest.call("notify_nav_obstacles_changed")
	return true


func pick_up(stump: ForestDecorStump) -> bool:
	if stump == null or stump.is_edit_mode():
		return false
	var entry := stump.to_save_dict()
	## Ensure inventory room for stump + each attached decoration.
	var needed := 1
	for slot_key in entry.get("decorations", {}).keys():
		if not str(entry["decorations"][slot_key]).is_empty():
			needed += 1
	if GameState.remaining_bag_slots() < needed and not _can_stack_returns(entry):
		## Still try — add_item stacks when possible.
		pass
	GameState.remove_placed_decor(stump.decor_uid)
	GameState.add_item(DecorCatalog.ITEM_STUMP, 1)
	var decor: Dictionary = entry.get("decorations", {})
	for slot_key in decor.keys():
		var decor_id := str(decor[slot_key])
		if not decor_id.is_empty():
			GameState.add_item(decor_id, 1)
	_release_pets_from(stump)
	_stumps.erase(stump.decor_uid)
	stump.queue_free()
	_hide_actions()
	gold_or_bag_changed.emit()
	if _forest != null and _forest.has_method("notify_nav_obstacles_changed"):
		_forest.call("notify_nav_obstacles_changed")
	return true


func begin_decorate(stump: ForestDecorStump) -> void:
	if stump == null:
		return
	_decorate_uid = stump.decor_uid
	_hide_actions()
	decorate_requested.emit(_decorate_uid)
	inventory_should_open.emit(DecorCatalog.TAG_STUMP)


func cancel_decorate() -> void:
	_decorate_uid = ""


func try_apply_decoration(item_id: String) -> bool:
	if _decorate_uid.is_empty():
		return false
	if not DecorCatalog.is_stump_decoration(item_id):
		return false
	var stump := _stumps.get(_decorate_uid, null) as ForestDecorStump
	if stump == null:
		_decorate_uid = ""
		return false
	var slot := DecorCatalog.decoration_slot(item_id)
	if slot.is_empty():
		return false
	if GameState.remove_item(item_id, 1) < 1:
		return false
	## Return previous decoration in that slot, if any.
	var previous := str(stump.decorations.get(slot, ""))
	if not previous.is_empty():
		GameState.add_item(previous, 1)
	stump.set_decoration(slot, item_id)
	GameState.upsert_placed_decor(stump.to_save_dict())
	_decorate_uid = ""
	gold_or_bag_changed.emit()
	return true


func _process(_delta: float) -> void:
	if _edit_stump != null and is_instance_valid(_edit_stump):
		_edit_stump.refresh_collision_state(_forest)
	if _action_target != null and is_instance_valid(_action_target) and _action_panel != null and _action_panel.visible:
		_position_action_panel(_action_target)


func _enter_edit(stump: ForestDecorStump) -> void:
	_hide_actions()
	_edit_stump = stump
	stump.set_edit_mode(true)
	stump.refresh_collision_state(_forest)
	if not stump.tapped.is_connected(_on_stump_tapped):
		stump.tapped.connect(_on_stump_tapped)
	_set_edit_pad_active(true)


func _exit_edit_input() -> void:
	_edit_dragging = false
	_edit_pressing = false
	_edit_moved = false
	_set_edit_pad_active(false)


func _on_stump_tapped(stump: ForestDecorStump) -> void:
	if stump == null:
		return
	if stump.is_edit_mode():
		_show_actions(stump, ["finish", "cancel"])
	else:
		_show_actions(stump, ["pick_up", "move", "decorate"])


func _show_actions(stump: ForestDecorStump, actions: PackedStringArray) -> void:
	_action_target = stump
	for child in _action_buttons.get_children():
		child.queue_free()
	var labels := {
		"finish": "Finish",
		"cancel": "Cancel",
		"pick_up": "Pick up",
		"move": "Move",
		"decorate": "Decorate",
	}
	for action in actions:
		var btn := Button.new()
		btn.text = str(labels.get(action, action.capitalize()))
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(120, 40)
		MiniGameTheme.style_wood_button(btn, MiniGameTheme.map_palette())
		btn.pressed.connect(_on_action_pressed.bind(action))
		_action_buttons.add_child(btn)
	_action_panel.visible = true
	_action_panel.reset_size()
	_sync_menu_dismiss_pad()
	## Defer so min size is valid before positioning.
	call_deferred("_position_action_panel", stump)


func _hide_actions() -> void:
	_action_target = null
	if _action_panel != null:
		_action_panel.visible = false
	_sync_menu_dismiss_pad()


func _on_action_pressed(action: String) -> void:
	var stump := _action_target
	_hide_actions()
	if stump == null or not is_instance_valid(stump):
		return
	match action:
		"finish":
			finish_edit()
		"cancel":
			cancel_edit(true)
		"pick_up":
			pick_up(stump)
		"move":
			begin_move(stump)
		"decorate":
			begin_decorate(stump)


func _position_action_panel(stump: ForestDecorStump = null) -> void:
	if _action_panel == null or not _action_panel.visible:
		return
	if stump == null:
		stump = _action_target
	if stump == null or not is_instance_valid(stump):
		return
	_action_panel.reset_size()
	var panel_size := _action_panel.get_combined_minimum_size()
	if panel_size.x < 8.0 or panel_size.y < 8.0:
		panel_size = Vector2(130, 140)
	_action_panel.size = panel_size
	var screen := stump.get_global_transform_with_canvas() * Vector2(0.0, -40.0)
	var viewport_size := stump.get_viewport().get_visible_rect().size
	var pos := screen + Vector2(-panel_size.x * 0.5, -(panel_size.y + 12.0))
	pos.x = clampf(pos.x, 8.0, viewport_size.x - panel_size.x - 8.0)
	pos.y = clampf(pos.y, 8.0, viewport_size.y - panel_size.y - 8.0)
	_action_panel.global_position = pos


func _build_action_ui() -> void:
	_action_layer = CanvasLayer.new()
	_action_layer.name = "DecorActionUI"
	_action_layer.layer = 40
	## Full-screen pad captures drag during edit (joystick otherwise eats events).
	_edit_pad = Control.new()
	_edit_pad.name = "EditDragPad"
	_edit_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edit_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edit_pad.gui_input.connect(_on_edit_pad_gui_input)
	_action_layer.add_child(_edit_pad)
	## Catches taps outside the stump action menu (pick up / move / decorate).
	_menu_dismiss_pad = Control.new()
	_menu_dismiss_pad.name = "MenuDismissPad"
	_menu_dismiss_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu_dismiss_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_dismiss_pad.gui_input.connect(_on_menu_dismiss_pad_gui_input)
	_action_layer.add_child(_menu_dismiss_pad)
	_action_panel = PanelContainer.new()
	_action_panel.visible = false
	_action_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.16, 0.12, 0.1, 0.92)
	panel_style.border_color = Color(0.72, 0.58, 0.38, 1.0)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(8)
	panel_style.set_content_margin_all(4)
	_action_panel.add_theme_stylebox_override("panel", panel_style)
	_action_layer.add_child(_action_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	_action_panel.add_child(margin)
	_action_buttons = VBoxContainer.new()
	_action_buttons.add_theme_constant_override("separation", 6)
	margin.add_child(_action_buttons)
	## Hub is still in `_ready` when ForestTwo sets up — defer reparent to hub.
	call_deferred("_host_action_ui")


func _host_action_ui() -> void:
	if _action_layer == null or not is_instance_valid(_action_layer):
		return
	var host: Node = _forest.get_parent() if _forest != null else null
	if host == null or not is_instance_valid(host):
		host = self
	if _action_layer.get_parent() == host:
		return
	if _action_layer.get_parent() != null:
		_action_layer.get_parent().remove_child(_action_layer)
	host.add_child(_action_layer)


func _set_edit_pad_active(active: bool) -> void:
	if _edit_pad == null:
		return
	_edit_pad.mouse_filter = (
		Control.MOUSE_FILTER_STOP if active else Control.MOUSE_FILTER_IGNORE
	)
	if not active:
		_edit_dragging = false
		_edit_pressing = false
		_edit_moved = false
	_sync_menu_dismiss_pad()


func _sync_menu_dismiss_pad() -> void:
	if _menu_dismiss_pad == null:
		return
	## While moving, the edit pad already closes the menu on outside press.
	var menu_open := _action_panel != null and _action_panel.visible
	var editing := _edit_stump != null
	_menu_dismiss_pad.mouse_filter = (
		Control.MOUSE_FILTER_STOP if menu_open and not editing else Control.MOUSE_FILTER_IGNORE
	)


func _on_menu_dismiss_pad_gui_input(event: InputEvent) -> void:
	if _action_panel == null or not _action_panel.visible:
		return
	var pressed := false
	if event is InputEventScreenTouch:
		pressed = (event as InputEventScreenTouch).pressed
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		pressed = mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT
	if not pressed:
		return
	var screen := _event_screen_pos(event)
	if screen != Vector2.INF and _action_panel.get_global_rect().has_point(screen):
		return
	_hide_actions()
	_menu_dismiss_pad.accept_event()


func _on_edit_pad_gui_input(event: InputEvent) -> void:
	if _edit_stump == null or not is_instance_valid(_edit_stump):
		return
	## Let Finish/Cancel buttons on the action panel receive clicks.
	if _action_panel != null and _action_panel.visible:
		if event is InputEventMouseButton or event is InputEventScreenTouch:
			var screen := _event_screen_pos(event)
			if screen != Vector2.INF and _action_panel.get_global_rect().has_point(screen):
				return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_begin_edit_drag(touch.position)
			_edit_pad.accept_event()
		elif _edit_pressing:
			_end_edit_drag(touch.position)
			_edit_pad.accept_event()
		return

	if event is InputEventScreenDrag:
		if _edit_dragging:
			_move_edit_drag((event as InputEventScreenDrag).position)
			_edit_pad.accept_event()
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mouse := event as InputEventMouseButton
		if mouse.pressed:
			_begin_edit_drag(mouse.position)
			_edit_pad.accept_event()
		elif _edit_pressing:
			_end_edit_drag(mouse.position)
			_edit_pad.accept_event()
		return

	if event is InputEventMouseMotion and _edit_dragging:
		var motion := event as InputEventMouseMotion
		if motion.button_mask & MOUSE_BUTTON_MASK_LEFT != 0:
			_move_edit_drag(motion.position)
			_edit_pad.accept_event()


func _event_screen_pos(event: InputEvent) -> Vector2:
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).position
	if event is InputEventScreenDrag:
		return (event as InputEventScreenDrag).position
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).position
	if event is InputEventMouseMotion:
		return (event as InputEventMouseMotion).position
	return Vector2.INF


func _begin_edit_drag(screen_pos: Vector2) -> void:
	if _edit_stump == null:
		return
	_hide_actions()
	_edit_pressing = true
	_edit_dragging = true
	_edit_moved = false
	_edit_press_screen = screen_pos
	var world := _screen_to_world(screen_pos)
	_edit_grab_offset = _edit_stump.get_feet_world() - world


func _move_edit_drag(screen_pos: Vector2) -> void:
	if _edit_stump == null or not _edit_dragging:
		return
	if screen_pos.distance_to(_edit_press_screen) > 4.0:
		_edit_moved = true
	_edit_stump.set_feet_world(_screen_to_world(screen_pos) + _edit_grab_offset)


func _end_edit_drag(screen_pos: Vector2) -> void:
	if not _edit_pressing:
		return
	if _edit_dragging and _edit_moved:
		_move_edit_drag(screen_pos)
	var was_tap := not _edit_moved
	_edit_pressing = false
	_edit_dragging = false
	_edit_moved = false
	if was_tap and _edit_stump != null:
		_on_stump_tapped(_edit_stump)


func _screen_to_world(screen_pos: Vector2) -> Vector2:
	if _edit_stump != null and is_instance_valid(_edit_stump):
		return _edit_stump.get_canvas_transform().affine_inverse() * screen_pos
	if _forest != null:
		return _forest.get_canvas_transform().affine_inverse() * screen_pos
	return screen_pos


func _default_place_position() -> Vector2:
	if _forest == null:
		return Vector2.ZERO
	var player := _forest.get_node_or_null("Player") as Node2D
	if player != null:
		return player.position + Vector2(0.0, 24.0)
	return Vector2(200, 200)


func _make_uid() -> String:
	return "stump_%d_%d" % [Time.get_unix_time_from_system(), randi() % 100000]


func _create_stump(uid: String, world_pos: Vector2, decor: Dictionary) -> ForestDecorStump:
	var stump := ForestDecorStump.new()
	stump.name = "DecorStump_%s" % uid
	## Must be a direct ForestTwo child so trunk collision / nav see it.
	_forest.add_child(stump)
	stump.configure(uid, world_pos, decor)
	stump.tapped.connect(_on_stump_tapped)
	_stumps[uid] = stump
	return stump


func _spawn_from_entry(entry: Dictionary) -> void:
	var uid := str(entry.get("uid", ""))
	if uid.is_empty():
		return
	var item_id := str(entry.get("item_id", DecorCatalog.ITEM_STUMP))
	if item_id != DecorCatalog.ITEM_STUMP and not DecorCatalog.is_outdoor_placeable(item_id):
		return
	if not str(entry.get("scene", "")).is_empty():
		## Interior furniture — handled by InteriorFurnitureManager.
		return
	var pos := Vector2(float(entry.get("x", 0.0)), float(entry.get("y", 0.0)))
	var decor: Dictionary = entry.get("decorations", {}) as Dictionary
	_create_stump(uid, pos, decor)


func _find_saved(uid: String) -> Dictionary:
	for entry in GameState.get_placed_decor():
		if str(entry.get("uid", "")) == uid:
			return entry
	return {}


func _clear_all() -> void:
	for stump_v in _stumps.values():
		var stump := stump_v as ForestDecorStump
		if stump != null and is_instance_valid(stump):
			_release_pets_from(stump)
			stump.queue_free()
	_stumps.clear()
	_edit_stump = null
	_placing_new = false
	_decorate_uid = ""
	_hide_actions()
	_exit_edit_input()


func _release_pets_from(stump: ForestDecorStump) -> void:
	if stump == null:
		return
	var slot := stump.get_pet_slot()
	if slot == null:
		return
	var pet_root := _forest.get_node_or_null("CottagePets") if _forest != null else null
	for child in slot.get_children():
		if child is CottagePet and pet_root != null:
			var pet := child as CottagePet
			var keep_pos := pet.global_position
			slot.remove_child(pet)
			pet_root.add_child(pet)
			pet.global_position = keep_pos
			if pet.has_method("leave_hangout"):
				pet.call("leave_hangout")


func _can_stack_returns(_entry: Dictionary) -> bool:
	## Best-effort: if every return item already has a stack, room isn't needed.
	if GameState.count_item(DecorCatalog.ITEM_STUMP) > 0:
		pass
	return GameState.remaining_bag_slots() > 0
