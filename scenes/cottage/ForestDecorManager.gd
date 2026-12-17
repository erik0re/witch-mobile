class_name ForestDecorManager
extends Node2D
## Spawns / edits / decorates outdoor hangout stumps in the home forest.
## Also plants the free starter trees the first time the home forest loads.

## Starter trees stay this many tiles in from the map border.
const STARTER_EDGE_TILES := 3
## Room between a starter tree and any other trunk at scale 0.5 (grows with size).
const STARTER_GAP_PX := 40.0
const STARTER_MAX_TRIES := 600
## Same ground the forest's own trees keep off (paths, buildings, props).
const STARTER_AVOID_LAYERS: Array[String] = ["Paths", "Buildings", "Props", "Foliage 2"]
## How many tiles out from the player a new piece may move to find open ground.
const NUDGE_MAX_RINGS := 6

signal placement_started
signal placement_finished
signal decorate_mode_changed(on: bool)
signal decorate_requested(stump_uid: String)
signal inventory_should_open(filter_tag: String)
signal gold_or_bag_changed

var _forest: Node2D
var _stumps: Dictionary = {} ## uid -> ForestDecorStump (and the house's ForestHousePiece)
var _edit_stump: ForestDecorStump = null
## Where the piece being moved stood, for Cancel.
var _edit_origin := Vector2.ZERO
var _placing_new := false
## Pieces only answer taps (Pick up / Move / Decorate) in decorate mode.
var _decorate_mode := false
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
	_move_decor_off_house.call_deferred()
	if not GameState.starter_trees_placed:
		_plant_starter_trees.call_deferred()


func reload_from_save() -> void:
	_clear_all()
	for entry in GameState.get_placed_decor():
		_spawn_from_entry(entry)
	_add_house_piece()


func is_busy() -> bool:
	return _edit_stump != null or not _decorate_uid.is_empty()


func is_decorate_mode() -> bool:
	return _decorate_mode


func set_decorate_mode(on: bool) -> void:
	if _decorate_mode == on:
		return
	_decorate_mode = on
	if not on:
		_hide_actions()
	decorate_mode_changed.emit(on)


func is_decorating() -> bool:
	return not _decorate_uid.is_empty()


func get_stumps() -> Array:
	return _stumps.values()


## The piece being placed or moved, or null.
func get_edit_stump() -> ForestDecorStump:
	return _edit_stump


## `action`'s button ("finish", "move", ...) while the action menu shows it.
func get_action_button(action: String) -> Button:
	if _action_panel == null or not _action_panel.visible:
		return null
	var button := _action_buttons.get_node_or_null("Action_%s" % action) as Button
	return button if button != null and not button.is_queued_for_deletion() else null


## In decorate mode every tap lands here (a piece's menu, or nothing), so the
## player doesn't walk or open pet cards.
func try_tap_at_screen(screen_pos: Vector2) -> bool:
	## Preferred: screen-space hit (correct under forest fit-scale + camera).
	if _edit_stump != null or not _decorate_mode:
		return false
	var stump := get_stump_at_screen(screen_pos)
	if stump != null:
		_on_stump_tapped(stump)
	return true


## The piece under `screen_pos`; the house only when nothing in front of it is.
func get_stump_at_screen(screen_pos: Vector2) -> ForestDecorStump:
	var best: ForestDecorStump = null
	var best_d := INF
	var house: ForestDecorStump = null
	for stump_v in _stumps.values():
		var stump := stump_v as ForestDecorStump
		if stump == null or not is_instance_valid(stump) or stump.is_edit_mode():
			continue
		if not stump.contains_screen_point(screen_pos):
			continue
		if stump is ForestHousePiece:
			house = stump
			continue
		var screen_center := stump.get_global_transform_with_canvas() * Vector2.ZERO
		var d := screen_pos.distance_squared_to(screen_center)
		if d < best_d:
			best_d = d
			best = stump
	return best if best != null else house


func get_nearby_sit_stump(forest_pos: Vector2, radius: float = 48.0) -> ForestDecorStump:
	## `forest_pos` is forest-local (same space as stump feet).
	var best: ForestDecorStump = null
	var best_d := radius
	for stump_v in _stumps.values():
		var stump := stump_v as ForestDecorStump
		if stump == null or not is_instance_valid(stump) or stump.is_edit_mode():
			continue
		if not stump.can_seat_pet():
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
	var stump := _create_stump(uid, spawn_pos, {}, item_id)
	_nudge_to_free_spot(stump, spawn_pos)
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
		stump.set_feet_world(_edit_origin)
		stump.set_edit_mode(false)
	_edit_stump = null
	_placing_new = false
	placement_finished.emit()


func finish_edit() -> bool:
	if _edit_stump == null:
		return false
	_edit_stump.refresh_collision_state(_forest)
	if not _edit_stump.is_placement_valid():
		return false
	var stump := _edit_stump
	if _placing_new:
		if GameState.remove_item(stump.item_id, 1) < 1:
			cancel_edit(true)
			return false
	stump.set_edit_mode(false)
	if stump is ForestHousePiece:
		GameState.set_home_house_feet(stump.get_feet_world())
		if _forest.has_method("house_moved"):
			_forest.call("house_moved")
	else:
		GameState.upsert_placed_decor(stump.to_save_dict())
	_edit_stump = null
	_placing_new = false
	_hide_actions()
	_exit_edit_input()
	placement_finished.emit()
	gold_or_bag_changed.emit()
	return true


func pick_up(stump: ForestDecorStump) -> bool:
	if stump == null or stump.is_edit_mode() or stump is ForestHousePiece:
		return false
	var entry := stump.to_save_dict()
	GameState.remove_placed_decor(stump.decor_uid)
	GameState.add_item(stump.item_id, 1)
	if stump.item_id == DecorCatalog.ITEM_STUMP:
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
	_edit_origin = stump.get_feet_world()
	stump.set_edit_mode(true)
	stump.refresh_collision_state(_forest)
	if not stump.tapped.is_connected(_on_stump_tapped):
		stump.tapped.connect(_on_stump_tapped)
	_set_edit_pad_active(true)
	_focus_camera(stump.get_feet_world())


func _exit_edit_input() -> void:
	_edit_dragging = false
	_edit_pressing = false
	_edit_moved = false
	_set_edit_pad_active(false)
	_focus_camera(Vector2.INF)


## Keeps the piece being moved in view. Only between drags: moving the camera
## under a held finger would drag the piece along with it.
func _focus_camera(world: Vector2) -> void:
	var player := _forest.get_node_or_null("Player") if _forest != null else null
	if player != null and player.has_method("set_camera_focus"):
		player.call("set_camera_focus", world)


func _on_stump_tapped(stump: ForestDecorStump) -> void:
	if stump == null:
		return
	if stump.is_edit_mode():
		_show_actions(stump, ["finish", "cancel"])
	elif not _decorate_mode:
		return
	elif stump is ForestHousePiece:
		_show_actions(stump, ["move"])
	elif stump.item_id == DecorCatalog.ITEM_STUMP:
		_show_actions(stump, ["pick_up", "move", "decorate"])
	else:
		_show_actions(stump, ["pick_up", "move"])


func _show_actions(stump: ForestDecorStump, actions: PackedStringArray) -> void:
	_action_target = stump
	for child in _action_buttons.get_children():
		_action_buttons.remove_child(child)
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
		btn.name = "Action_%s" % action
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
	## Hub is still in `_ready` when the forest sets up — defer reparent to hub.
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
	## Tapping another piece switches straight to its menu.
	if screen != Vector2.INF:
		try_tap_at_screen(screen)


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
	_edit_pressing = false
	_edit_dragging = false
	_edit_moved = false
	## Finish / Cancel come back as soon as the finger lifts.
	if _edit_stump != null:
		_focus_camera(_edit_stump.get_feet_world())
		_on_stump_tapped(_edit_stump)


## Forest-local, like piece feet (the forest is fit-scaled under the camera).
func _screen_to_world(screen_pos: Vector2) -> Vector2:
	if _forest != null:
		return _forest.get_global_transform_with_canvas().affine_inverse() * screen_pos
	return screen_pos


func _default_place_position() -> Vector2:
	if _forest == null:
		return Vector2.ZERO
	var player := _forest.get_node_or_null("Player") as Node2D
	if player != null:
		return player.position
	return Vector2(200, 200)


## Moves a new piece off whatever it landed on (the house, when the player is at
## the door) to the nearest open spot, rings of tiles out from `origin`.
func _nudge_to_free_spot(stump: ForestDecorStump, origin: Vector2) -> void:
	stump.refresh_collision_state(_forest)
	if stump.is_placement_valid():
		return
	var tile := TileMath.TILE_PX_F
	for ring in range(1, NUDGE_MAX_RINGS + 1):
		for dir in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2(-1, 1), Vector2(1, 1), Vector2.UP]:
			stump.set_feet_world(origin + dir * tile * ring)
			stump.refresh_collision_state(_forest)
			if stump.is_placement_valid():
				return
	stump.set_feet_world(origin)
	stump.refresh_collision_state(_forest)


func _make_uid() -> String:
	return "stump_%d_%d" % [Time.get_unix_time_from_system(), randi() % 100000]


## Free décor trees scattered over the home clearing the first time it loads.
## Waits for the edge bushes so the trees don't land on one.
func _plant_starter_trees() -> void:
	if _forest == null or GameState.starter_trees_placed:
		return
	if _forest.has_method("await_initial_load"):
		await _forest.call("await_initial_load")
	if not is_instance_valid(_forest) or GameState.starter_trees_placed:
		return
	var planted: Array[Vector2] = []
	var entries: Array[Dictionary] = []
	for i in DecorCatalog.STARTER_TREES:
		var item_id := DecorCatalog.tree_id(
			DecorCatalog.TREE_COLORS.pick_random(), DecorCatalog.TREE_SIZES.pick_random()
		)
		var feet := _random_free_spot(item_id, planted)
		if feet == Vector2.INF:
			continue
		var uid := "tree_%d_%d" % [Time.get_unix_time_from_system(), i]
		var tree := _create_stump(uid, feet, {}, item_id)
		planted.append(feet)
		entries.append(tree.to_save_dict())
	GameState.place_starter_trees(entries)
	if _forest.has_method("notify_nav_obstacles_changed"):
		_forest.call("notify_nav_obstacles_changed")


## Décor saved where the stump house now stands (it moved to the middle of the
## clearing) goes to a free spot instead.
## Once the player has moved the house themselves, décor near it is theirs to keep.
func _move_decor_off_house() -> void:
	if _forest == null or not _forest.has_method("house_covers_cell"):
		return
	if GameState.home_house_feet != Vector2.INF:
		return
	var others: Array[Vector2] = []
	var covered: Array[ForestDecorStump] = []
	for stump_v in _stumps.values():
		var stump := stump_v as ForestDecorStump
		if stump is ForestHousePiece:
			continue
		var cell := Vector2i((stump.get_feet_world() / TileMath.TILE_PX_F).floor())
		if bool(_forest.call("house_covers_cell", cell)):
			covered.append(stump)
		else:
			others.append(stump.get_feet_world())
	for stump in covered:
		var feet := _random_free_spot(stump.item_id, others)
		if feet == Vector2.INF:
			continue
		stump.set_feet_world(feet)
		others.append(feet)
		GameState.upsert_placed_decor(stump.to_save_dict())


## A random spot (feet, forest-local) where `item_id` fits, or Vector2.INF.
func _random_free_spot(item_id: String, planted: Array[Vector2]) -> Vector2:
	var map_tiles: Vector2i = _forest.call("get_map_size_tiles") if _forest.has_method("get_map_size_tiles") else Vector2i.ZERO
	if map_tiles.x <= STARTER_EDGE_TILES * 2 or map_tiles.y <= STARTER_EDGE_TILES * 2:
		return Vector2.INF
	var tile := TileMath.TILE_PX_F
	for _try in STARTER_MAX_TRIES:
		var cell := Vector2i(
			randi_range(STARTER_EDGE_TILES, map_tiles.x - STARTER_EDGE_TILES - 1),
			randi_range(STARTER_EDGE_TILES, map_tiles.y - STARTER_EDGE_TILES - 1),
		)
		var feet := Vector2((float(cell.x) + randf()) * tile, (float(cell.y) + randf()) * tile)
		if _starter_spot_ok(cell, feet, item_id, planted):
			return feet
	return Vector2.INF


func _starter_spot_ok(cell: Vector2i, feet: Vector2, item_id: String, planted: Array[Vector2]) -> bool:
	if _forest.has_method("blocks_tree_at_cell") and bool(_forest.call("blocks_tree_at_cell", cell)):
		return false
	for layer_name in STARTER_AVOID_LAYERS:
		var layer := _forest.get_node_or_null(layer_name) as TileMapLayer
		if layer == null:
			continue
		for oy in range(-1, 2):
			for ox in range(-1, 2):
				if layer.get_cell_source_id(cell + Vector2i(ox, oy)) >= 0:
					return false
	var gap := STARTER_GAP_PX * (DecorCatalog.tree_scale(item_id) / 0.5)
	for other in planted:
		if feet.distance_to(other) < gap:
			return false
	for trunk in get_tree().get_nodes_in_group(String(ForestDecorStump.TRUNK_GROUP)):
		if trunk is Node2D and _forest.is_ancestor_of(trunk):
			if feet.distance_to(_forest.to_local((trunk as Node2D).global_position)) < gap:
				return false
	var half := ForestDecorStump.TREE_TRUNK_SIZE_AT_HALF * (DecorCatalog.tree_scale(item_id) / 0.5) * 0.5
	return not ForestTileCollision.footprint_blocked(_forest, feet, half, Vector2(0.0, -half.y))


func _create_stump(uid: String, world_pos: Vector2, decor: Dictionary, item_id: String = DecorCatalog.ITEM_STUMP) -> ForestDecorStump:
	var stump := ForestDecorStump.new()
	stump.item_id = item_id
	stump.name = "DecorStump_%s" % uid
	## Must be a direct forest child so trunk collision sees it.
	_forest.add_child(stump)
	stump.configure(uid, world_pos, decor)
	stump.tapped.connect(_on_stump_tapped)
	_stumps[uid] = stump
	return stump


## The stump house's move handle, over the house ForestHome spawned.
func _add_house_piece() -> void:
	var house := _forest.get_node_or_null("House_home") as Node2D if _forest != null else null
	if house == null or house.is_queued_for_deletion():
		return
	var piece := ForestHousePiece.new()
	_forest.add_child(piece)
	piece.configure_house(house)
	piece.tapped.connect(_on_stump_tapped)
	_stumps[ForestHousePiece.UID] = piece


func _spawn_from_entry(entry: Dictionary) -> void:
	var uid := str(entry.get("uid", ""))
	if uid.is_empty():
		return
	var item_id := str(entry.get("item_id", DecorCatalog.ITEM_STUMP))
	if item_id != DecorCatalog.ITEM_STUMP and not DecorCatalog.is_outdoor_placeable(item_id):
		return
	if str(entry.get("scene", "")) != GameState.HOME_DECOR_SCENE:
		return
	var pos := Vector2(float(entry.get("x", 0.0)), float(entry.get("y", 0.0)))
	var decor: Dictionary = entry.get("decorations", {}) as Dictionary
	_create_stump(uid, pos, decor, item_id)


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
