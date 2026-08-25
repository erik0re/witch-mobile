extends CanvasLayer
## Touch-and-hold stick: base + knob circles under the finger.
## Knob stays in a small radius; fades out over 1s on release.

const BASE_RADIUS := 52.0
const KNOB_RADIUS := 28.0
const MAX_OFFSET := 40.0
const DEADZONE := 0.12
const FADE_OUT_SEC := 1.0

var _player: Node2D
var _pad: Control
var _active := false
var _fading := false
var _pointer_id := -1
var _using_mouse := false
var _origin := Vector2.ZERO
var _knob_offset := Vector2.ZERO
var _fade_left := 0.0
var _draw_alpha := 0.0
var _input_enabled := true
## Optional (screen_pos: Vector2) -> bool. If it returns true, the press is consumed
## (e.g. talking to an NPC) and the stick does not start.
var _press_filter: Callable = Callable()


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pad = Control.new()
	_pad.name = "Pad"
	_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pad.mouse_filter = Control.MOUSE_FILTER_STOP
	_pad.gui_input.connect(_on_pad_gui_input)
	_pad.draw.connect(_on_pad_draw)
	add_child(_pad)
	set_process(true)


func bind_player(player: Node2D) -> void:
	_player = player


func set_press_filter(filter: Callable) -> void:
	_press_filter = filter


func get_press_filter() -> Callable:
	return _press_filter


## Prepend a filter; if it returns true the press is consumed before older filters / stick.
func chain_press_filter(filter: Callable) -> void:
	var prev := _press_filter
	_press_filter = func(screen_pos: Vector2) -> bool:
		if filter.is_valid() and bool(filter.call(screen_pos)):
			return true
		if prev.is_valid():
			return bool(prev.call(screen_pos))
		return false


func set_input_enabled(enabled: bool) -> void:
	_input_enabled = enabled
	## Full-screen STOP pad eats clicks even when we early-return — ignore so
	## placement / UI underneath can receive drag & tap events.
	if _pad != null:
		_pad.mouse_filter = (
			Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
		)
	if not enabled:
		_release_stick(false)


func get_direction() -> Vector2:
	if not _active:
		return Vector2.ZERO
	var knob_len := _knob_offset.length()
	if knob_len < MAX_OFFSET * DEADZONE:
		return Vector2.ZERO
	var dir := _knob_offset / MAX_OFFSET
	if dir.length() > 1.0:
		return dir.normalized()
	return dir


func _process(delta: float) -> void:
	if _fading:
		_fade_left -= delta
		_draw_alpha = maxf(0.0, _fade_left / FADE_OUT_SEC)
		if _pad != null:
			_pad.queue_redraw()
		if _fade_left <= 0.0:
			_fading = false
			_draw_alpha = 0.0
			_knob_offset = Vector2.ZERO
			if _pad != null:
				_pad.queue_redraw()
	_push_direction_to_player()


func _on_pad_gui_input(event: InputEvent) -> void:
	if not _input_enabled:
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _active:
				return
			## Wand / NPC filters must still run while movement is locked
			## (e.g. mid wand-hoe swing sets movement_enabled = false).
			if _try_press_filter(touch.position):
				_pad.accept_event()
				return
			if not _can_start_stick():
				return
			_begin_stick(touch.position, touch.index, false)
			_pad.accept_event()
		elif _active and not _using_mouse and touch.index == _pointer_id:
			_release_stick(true)
			_pad.accept_event()
		return

	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _active and not _using_mouse and drag.index == _pointer_id:
			_update_knob(drag.position)
			_pad.accept_event()
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mouse := event as InputEventMouseButton
		if mouse.pressed:
			if _active:
				return
			if _try_press_filter(mouse.position):
				_pad.accept_event()
				return
			if not _can_start_stick():
				return
			_begin_stick(mouse.position, -1, true)
			_pad.accept_event()
		elif _active and _using_mouse:
			_release_stick(true)
			_pad.accept_event()
		return

	if event is InputEventMouseMotion and _active and _using_mouse:
		_update_knob((event as InputEventMouseMotion).position)
		_pad.accept_event()


func _can_start_stick() -> bool:
	if _player != null and _player.get("movement_enabled") == false:
		return false
	return true


func _try_press_filter(screen_pos: Vector2) -> bool:
	## Wand target taps must win over the stick even if HUD filter chaining was lost.
	if _player != null and _player.has_method("try_wand_target_tap"):
		if bool(_player.call("try_wand_target_tap", screen_pos)):
			return true
	if not _press_filter.is_valid():
		return false
	return bool(_press_filter.call(screen_pos))


func _begin_stick(pos: Vector2, pointer_id: int, use_mouse: bool) -> void:
	_active = true
	_fading = false
	_fade_left = 0.0
	_draw_alpha = 1.0
	_pointer_id = pointer_id
	_using_mouse = use_mouse
	_origin = pos
	_knob_offset = Vector2.ZERO
	if _pad != null:
		_pad.queue_redraw()
	_push_direction_to_player()


func _update_knob(pos: Vector2) -> void:
	var delta := pos - _origin
	if delta.length() > MAX_OFFSET:
		delta = delta.normalized() * MAX_OFFSET
	_knob_offset = delta
	if _pad != null:
		_pad.queue_redraw()
	_push_direction_to_player()


func _release_stick(fade: bool) -> void:
	_active = false
	_pointer_id = -1
	_using_mouse = false
	_knob_offset = Vector2.ZERO
	_push_direction_to_player()
	if fade and _draw_alpha > 0.0:
		_fading = true
		_fade_left = FADE_OUT_SEC * _draw_alpha
	else:
		_fading = false
		_fade_left = 0.0
		_draw_alpha = 0.0
	if _pad != null:
		_pad.queue_redraw()


func _push_direction_to_player() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if _player.has_method("set_external_move_direction"):
		_player.call("set_external_move_direction", get_direction())


func _on_pad_draw() -> void:
	if _draw_alpha <= 0.001 or _pad == null:
		return
	var a := _draw_alpha
	var base_c := Color(1.0, 1.0, 1.0, 0.22 * a)
	var base_r := Color(1.0, 1.0, 1.0, 0.38 * a)
	var knob_c := Color(1.0, 1.0, 1.0, 0.42 * a)
	var knob_r := Color(1.0, 1.0, 1.0, 0.55 * a)
	var knob_pos := _origin + _knob_offset
	_pad.draw_circle(_origin, BASE_RADIUS, base_c)
	_pad.draw_arc(_origin, BASE_RADIUS, 0.0, TAU, 48, base_r, 2.0, true)
	_pad.draw_circle(knob_pos, KNOB_RADIUS, knob_c)
	_pad.draw_arc(knob_pos, KNOB_RADIUS, 0.0, TAU, 36, knob_r, 2.0, true)
