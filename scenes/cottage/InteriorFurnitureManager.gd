class_name InteriorFurnitureManager
extends Node2D
## Move / inventory for interior beds (stump-style edit UX, no decorate).

signal placement_started
signal placement_finished
signal gold_or_bag_changed

const BED_SCRIPT := preload("res://scenes/cottage/HomeInteriorBed.gd")

var _map: Node2D
var _scene_id: String = ""
var _default_bed_pos := Vector2.ZERO
var _bed: HomeInteriorBed = null
var _edit_bed: HomeInteriorBed = null
var _placing_new := false
var _action_layer: CanvasLayer
var _action_panel: PanelContainer
var _action_buttons: VBoxContainer
var _action_target: HomeInteriorBed = null
var _edit_pad: Control
var _edit_dragging := false
var _edit_pressing := false
var _edit_moved := false
var _edit_grab_offset := Vector2.ZERO
var _edit_press_screen := Vector2.ZERO


func setup(map_root: Node2D, scene_id: String, default_bed_world: Vector2) -> void:
	_map = map_root
	_scene_id = scene_id
	_default_bed_pos = default_bed_world
	name = "FurnitureManager"
	z_index = 5
	if _action_layer == null:
		_build_action_ui()
	## Covers already-running sessions that loaded before the migrate ran.
	GameState.migrate_interior_beds_right_wall_once()
	_bootstrap_bed()


func get_bed() -> HomeInteriorBed:
	return _bed


func is_busy() -> bool:
	return _edit_bed != null


func try_tap_at_screen(screen_pos: Vector2) -> bool:
	if _edit_bed != null:
		return false
	if _bed == null or not is_instance_valid(_bed) or _bed.is_edit_mode():
		return false
	if not _bed.contains_screen_point(screen_pos):
		return false
	_on_bed_tapped(_bed)
	return true


func begin_place_from_inventory(item_id: String) -> bool:
	if item_id != DecorCatalog.ITEM_BED:
		return false
	if GameState.count_item(item_id) <= 0:
		return false
	if _edit_bed != null:
		return false
	if _bed != null and is_instance_valid(_bed):
		return false
	var spawn_pos := _default_place_position()
	var uid := _make_uid()
	_bed = _create_bed(uid, spawn_pos)
	_placing_new = true
	_enter_edit(_bed)
	placement_started.emit()
	return true


func begin_move(bed: HomeInteriorBed) -> void:
	if bed == null:
		return
	_placing_new = false
	_enter_edit(bed)
	placement_started.emit()


func cancel_edit(return_to_inventory_if_new: bool = true) -> void:
	if _edit_bed == null:
		return
	var bed := _edit_bed
	_hide_actions()
	_exit_edit_input()
	if _placing_new and return_to_inventory_if_new:
		if _bed == bed:
			_bed = null
		bed.queue_free()
	else:
		var saved := _find_saved(bed.decor_uid)
		if not saved.is_empty():
			bed.position = Vector2(float(saved.get("x", 0.0)), float(saved.get("y", 0.0)))
		bed.set_edit_mode(false)
	_edit_bed = null
	_placing_new = false
	placement_finished.emit()


func finish_edit() -> bool:
	if _edit_bed == null:
		return false
	_edit_bed.refresh_collision_state(_map)
	if not _edit_bed.is_placement_valid():
		return false
	var bed := _edit_bed
	if _placing_new:
		if GameState.remove_item(DecorCatalog.ITEM_BED, 1) < 1:
			cancel_edit(true)
			return false
	bed.set_edit_mode(false)
	GameState.upsert_placed_decor(bed.to_save_dict())
	GameState.mark_interior_furniture_ready(_scene_id)
	_bed = bed
	_edit_bed = null
	_placing_new = false
	_hide_actions()
	_exit_edit_input()
	placement_finished.emit()
	gold_or_bag_changed.emit()
	return true


func put_in_inventory(bed: HomeInteriorBed) -> bool:
	if bed == null or bed.is_edit_mode():
		return false
	GameState.remove_placed_decor(bed.decor_uid)
	GameState.mark_interior_furniture_ready(_scene_id)
	GameState.add_item(DecorCatalog.ITEM_BED, 1)
	if _bed == bed:
		_bed = null
	bed.queue_free()
	_hide_actions()
	gold_or_bag_changed.emit()
	return true


func _process(_delta: float) -> void:
	if _edit_bed != null and is_instance_valid(_edit_bed):
		_edit_bed.refresh_collision_state(_map)
	if _action_target != null and is_instance_valid(_action_target) and _action_panel != null and _action_panel.visible:
		_position_action_panel(_action_target)


func _bootstrap_bed() -> void:
	## Drop any layout-spawned bed; manager owns lifecycle from save / defaults.
	var existing := _map.get_node_or_null("HomeBed") as HomeInteriorBed if _map != null else null
	var saved := _find_saved_for_scene()
	if not saved.is_empty():
		var pos := Vector2(float(saved.get("x", 0.0)), float(saved.get("y", 0.0)))
		var uid := str(saved.get("uid", _stable_uid()))
		if existing != null:
			existing.configure(uid, pos, _scene_id)
			_adopt_bed(existing)
		else:
			_bed = _create_bed(uid, pos)
		return
	if GameState.is_interior_furniture_ready(_scene_id):
		## Previously picked up — leave room empty.
		if existing != null:
			existing.queue_free()
		_bed = null
		return
	## First visit: keep / spawn default and persist so pick-up can clear it.
	var default_pos := _default_bed_pos
	if existing != null:
		default_pos = existing.position
		existing.configure(_stable_uid(), default_pos, _scene_id)
		_adopt_bed(existing)
	else:
		_bed = _create_bed(_stable_uid(), default_pos)
	GameState.upsert_placed_decor(_bed.to_save_dict())
	GameState.mark_interior_furniture_ready(_scene_id)


func _adopt_bed(bed: HomeInteriorBed) -> void:
	_bed = bed
	if not bed.tapped.is_connected(_on_bed_tapped):
		bed.tapped.connect(_on_bed_tapped)


func _enter_edit(bed: HomeInteriorBed) -> void:
	_hide_actions()
	_edit_bed = bed
	bed.set_edit_mode(true)
	bed.refresh_collision_state(_map)
	if not bed.tapped.is_connected(_on_bed_tapped):
		bed.tapped.connect(_on_bed_tapped)
	_set_edit_pad_active(true)


func _exit_edit_input() -> void:
	_edit_dragging = false
	_edit_pressing = false
	_edit_moved = false
	_set_edit_pad_active(false)


func _on_bed_tapped(bed: HomeInteriorBed) -> void:
	if bed == null:
		return
	if bed.is_edit_mode():
		_show_actions(bed, ["finish", "cancel"])
	else:
		_show_actions(bed, ["put_in_inventory", "move"])


func _show_actions(bed: HomeInteriorBed, actions: PackedStringArray) -> void:
	_action_target = bed
	for child in _action_buttons.get_children():
		child.queue_free()
	var labels := {
		"finish": "Finish",
		"cancel": "Cancel",
		"put_in_inventory": "Put in inventory",
		"move": "Move",
	}
	for action in actions:
		var btn := Button.new()
		btn.text = str(labels.get(action, action.capitalize()))
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(140, 40)
		MiniGameTheme.style_wood_button(btn, MiniGameTheme.map_palette())
		btn.pressed.connect(_on_action_pressed.bind(action))
		_action_buttons.add_child(btn)
	_action_panel.visible = true
	_action_panel.reset_size()
	call_deferred("_position_action_panel", bed)


func _hide_actions() -> void:
	_action_target = null
	if _action_panel != null:
		_action_panel.visible = false


func _on_action_pressed(action: String) -> void:
	var bed := _action_target
	_hide_actions()
	if bed == null or not is_instance_valid(bed):
		return
	match action:
		"finish":
			finish_edit()
		"cancel":
			cancel_edit(true)
		"put_in_inventory":
			put_in_inventory(bed)
		"move":
			begin_move(bed)


func _position_action_panel(bed: HomeInteriorBed = null) -> void:
	if _action_panel == null or not _action_panel.visible:
		return
	if bed == null:
		bed = _action_target
	if bed == null or not is_instance_valid(bed):
		return
	_action_panel.reset_size()
	var panel_size := _action_panel.get_combined_minimum_size()
	if panel_size.x < 8.0 or panel_size.y < 8.0:
		panel_size = Vector2(150, 100)
	_action_panel.size = panel_size
	var screen := bed.get_global_transform_with_canvas() * Vector2(0.0, -40.0)
	var viewport_size := bed.get_viewport().get_visible_rect().size
	var pos := screen + Vector2(-panel_size.x * 0.5, -(panel_size.y + 12.0))
	pos.x = clampf(pos.x, 8.0, viewport_size.x - panel_size.x - 8.0)
	pos.y = clampf(pos.y, 8.0, viewport_size.y - panel_size.y - 8.0)
	_action_panel.global_position = pos


func _build_action_ui() -> void:
	_action_layer = CanvasLayer.new()
	_action_layer.name = "FurnitureActionUI"
	_action_layer.layer = 40
	_edit_pad = Control.new()
	_edit_pad.name = "EditDragPad"
	_edit_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edit_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edit_pad.gui_input.connect(_on_edit_pad_gui_input)
	_action_layer.add_child(_edit_pad)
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
	call_deferred("_host_action_ui")


func _host_action_ui() -> void:
	if _action_layer == null or not is_instance_valid(_action_layer):
		return
	var host: Node = _map.get_parent() if _map != null else null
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


func _on_edit_pad_gui_input(event: InputEvent) -> void:
	if _edit_bed == null or not is_instance_valid(_edit_bed):
		return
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
	if _edit_bed == null:
		return
	_hide_actions()
	_edit_pressing = true
	_edit_dragging = true
	_edit_moved = false
	_edit_press_screen = screen_pos
	var world := _screen_to_world(screen_pos)
	_edit_grab_offset = _edit_bed.position - world


func _move_edit_drag(screen_pos: Vector2) -> void:
	if _edit_bed == null or not _edit_dragging:
		return
	if screen_pos.distance_to(_edit_press_screen) > 4.0:
		_edit_moved = true
	_edit_bed.position = _screen_to_world(screen_pos) + _edit_grab_offset


func _end_edit_drag(screen_pos: Vector2) -> void:
	if not _edit_pressing:
		return
	if _edit_dragging and _edit_moved:
		_move_edit_drag(screen_pos)
	var was_tap := not _edit_moved
	_edit_pressing = false
	_edit_dragging = false
	_edit_moved = false
	if was_tap and _edit_bed != null:
		_on_bed_tapped(_edit_bed)


func _screen_to_world(screen_pos: Vector2) -> Vector2:
	if _edit_bed != null and is_instance_valid(_edit_bed):
		return _edit_bed.get_canvas_transform().affine_inverse() * screen_pos
	if _map != null:
		return _map.get_canvas_transform().affine_inverse() * screen_pos
	return screen_pos


func _default_place_position() -> Vector2:
	if _map == null:
		return _default_bed_pos
	var player := _map.get_node_or_null("Player") as Node2D
	if player != null:
		return player.position + Vector2(0.0, 24.0)
	return _default_bed_pos


func _stable_uid() -> String:
	return "bed_%s" % _scene_id


func _make_uid() -> String:
	return "bed_%s_%d_%d" % [_scene_id, Time.get_unix_time_from_system(), randi() % 100000]


func _create_bed(uid: String, world_pos: Vector2) -> HomeInteriorBed:
	var bed: HomeInteriorBed = BED_SCRIPT.new() as HomeInteriorBed
	bed.name = "HomeBed"
	_map.add_child(bed)
	bed.configure(uid, world_pos, _scene_id)
	bed.tapped.connect(_on_bed_tapped)
	return bed


func _find_saved(uid: String) -> Dictionary:
	for entry in GameState.get_placed_decor():
		if str(entry.get("uid", "")) == uid:
			return entry
	return {}


func _find_saved_for_scene() -> Dictionary:
	for entry in GameState.get_placed_decor():
		if str(entry.get("item_id", "")) != DecorCatalog.ITEM_BED:
			continue
		if str(entry.get("scene", "")) == _scene_id:
			return entry
	## Stable uid from older saves without scene field.
	var legacy := _find_saved(_stable_uid())
	if not legacy.is_empty() and str(legacy.get("item_id", DecorCatalog.ITEM_BED)) == DecorCatalog.ITEM_BED:
		return legacy
	return {}
