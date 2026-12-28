class_name DragScrollContainer
extends ScrollContainer
## A ScrollContainer that a finger (or mouse) drag scrolls even when the drag
## starts on a button or text box inside it; the plain one only scrolls when the
## press lands on empty space. Past TAP_SLOP_PX the press turns into a scroll,
## and the control under it is sent a release far off-screen so it doesn't fire.
## Callers set horizontal_scroll_mode themselves. Challenges and Boons use
## SHOW_NEVER so a wide line cannot grow the panel.

const TAP_SLOP_PX := 10.0
const CANCEL_META := &"drag_scroll_cancel"

var _pressing := false
var _dragging := false
## Stays true after a drag until the next press, so a click that arrives on
## release can tell it was a swipe and not a tap.
var _drag_latched := false
## Eat mouse events (real or emulated from the touch) until the next left release.
var _eat_mouse := false
## Eat the real touch release after a drag canceled the press.
var _eat_touch := false
var _press_pos := Vector2.ZERO
var _press_scroll := 0
var _touch_index := -1
var _touch_seen := false


## True when `node` sits inside a scroll whose last press became a drag.
static func blocks_click(node: Node) -> bool:
	var walk := node
	while walk != null:
		var drag := walk as DragScrollContainer
		if drag != null and drag.took_drag():
			return true
		var cells := walk as CellList
		if cells != null and cells.took_drag():
			return true
		walk = walk.get_parent()
	return false


## Lets go of the control that took the press, off-screen, so the release is
## not a click. Touch presses need their own canceled release; a mouse-up alone
## does not end a finger press.
static func cancel_press(viewport: Viewport, touch_index: int) -> void:
	if viewport == null:
		return
	var away := InputEventMouseMotion.new()
	away.position = Vector2(-10000.0, -10000.0)
	away.global_position = away.position
	away.button_mask = MOUSE_BUTTON_MASK_LEFT
	away.set_meta(CANCEL_META, true)
	viewport.push_input(away)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = Vector2(-10000.0, -10000.0)
	up.global_position = up.position
	up.set_meta(CANCEL_META, true)
	viewport.push_input(up)
	if touch_index >= 0:
		var cancel := InputEventScreenTouch.new()
		cancel.index = touch_index
		cancel.pressed = false
		cancel.canceled = true
		cancel.position = Vector2(-10000.0, -10000.0)
		cancel.set_meta(CANCEL_META, true)
		viewport.push_input(cancel)


func _input(event: InputEvent) -> void:
	if event.has_meta(CANCEL_META):
		return
	var touch := event as InputEventScreenTouch
	if touch != null:
		_touch_seen = true
		if touch.pressed:
			if _touch_index < 0 and _hits(touch.position):
				_touch_index = touch.index
				_begin(touch.position)
		elif touch.index == _touch_index:
			_touch_index = -1
			var dragged := _drag_latched or _eat_touch
			_eat_touch = false
			_end()
			if dragged:
				get_viewport().set_input_as_handled()
		return
	var drag := event as InputEventScreenDrag
	if drag != null:
		if drag.index == _touch_index:
			_move(drag.position)
			if _dragging:
				get_viewport().set_input_as_handled()
		return
	var button := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	if button == null and motion == null:
		return
	if _eat_mouse:
		if button != null and button.button_index == MOUSE_BUTTON_LEFT and not button.pressed:
			_eat_mouse = false
			if _touch_index < 0:
				_end()
		elif motion != null and _touch_index < 0:
			_move(motion.position)
		get_viewport().set_input_as_handled()
		return
	if _touch_seen and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed and _hits(button.position):
			_begin(button.position)
		elif not button.pressed:
			var dragged := _drag_latched
			_end()
			if dragged:
				get_viewport().set_input_as_handled()
	elif motion != null and _pressing:
		_move(motion.position)
		if _dragging:
			get_viewport().set_input_as_handled()


func _hits(screen_pos: Vector2) -> bool:
	if not is_visible_in_tree() or not get_global_rect().has_point(screen_pos):
		return false
	## A nested list owns the drag that starts inside it.
	return not _nested_scroll_hits(self, screen_pos)


func _nested_scroll_hits(node: Node, screen_pos: Vector2) -> bool:
	for child in node.get_children():
		var control := child as Control
		if control != null and control.is_visible_in_tree() and control.get_global_rect().has_point(screen_pos):
			if control is DragScrollContainer or control is CellList:
				return true
		if _nested_scroll_hits(child, screen_pos):
			return true
	return false


func took_drag() -> bool:
	return _drag_latched


func _begin(pos: Vector2) -> void:
	_pressing = true
	_dragging = false
	_drag_latched = false
	_press_pos = pos
	_press_scroll = scroll_vertical


func _move(pos: Vector2) -> void:
	if not _pressing:
		return
	if not _dragging and pos.distance_to(_press_pos) > TAP_SLOP_PX:
		_dragging = true
		_drag_latched = true
		_cancel_press()
	if _dragging:
		scroll_vertical = _press_scroll - roundi(pos.y - _press_pos.y)


func _end() -> void:
	_pressing = false
	_dragging = false


func _cancel_press() -> void:
	cancel_press(get_viewport(), _touch_index)
	_eat_mouse = true
	if _touch_index >= 0:
		_eat_touch = true
