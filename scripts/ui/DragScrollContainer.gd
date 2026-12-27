class_name DragScrollContainer
extends ScrollContainer
## A ScrollContainer that a finger (or mouse) drag scrolls even when the drag
## starts on a button or text box inside it; the plain one only scrolls when the
## press lands on empty space. Past TAP_SLOP_PX the press turns into a scroll,
## and the control under it is sent a release far off-screen so it doesn't fire.

const TAP_SLOP_PX := 10.0
const CANCEL_META := &"drag_scroll_cancel"

var _pressing := false
var _dragging := false
## Stays true after a drag until the next press, so a click that arrives on
## release can tell it was a swipe and not a tap.
var _drag_latched := false
## Eat mouse events (real or emulated from the touch) until the next left release.
var _eat_mouse := false
var _press_pos := Vector2.ZERO
var _press_scroll := 0
var _touch_index := -1
var _touch_seen := false


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED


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
			_end()
		return
	var drag := event as InputEventScreenDrag
	if drag != null:
		if drag.index == _touch_index:
			_move(drag.position)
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
			_end()
	elif motion != null and _pressing:
		_move(motion.position)


func _hits(screen_pos: Vector2) -> bool:
	return is_visible_in_tree() and get_global_rect().has_point(screen_pos)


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


## The control that took the press is dragged off-screen and let go there,
## which doesn't count as a click (buttons judge by the last motion, not the
## release). The real release is eaten later.
func _cancel_press() -> void:
	var away := InputEventMouseMotion.new()
	away.position = Vector2(-10000.0, -10000.0)
	away.global_position = away.position
	away.button_mask = MOUSE_BUTTON_MASK_LEFT
	away.set_meta(CANCEL_META, true)
	get_viewport().push_input(away)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = Vector2(-10000.0, -10000.0)
	up.global_position = up.position
	up.set_meta(CANCEL_META, true)
	get_viewport().push_input(up)
	_eat_mouse = true
