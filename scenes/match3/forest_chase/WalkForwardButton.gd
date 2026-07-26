class_name WalkForwardButton
extends Control
## Coin-flip action control: walk arrow ↔ punch spike oval.

signal pressed

enum Mode { WALK, PUNCH }

@export var walk_fill := Color(0.42, 0.72, 0.48, 1.0)
@export var walk_fill_pressed := Color(0.34, 0.6, 0.4, 1.0)
@export var punch_fill := Color(0.82, 0.42, 0.32, 1.0)
@export var punch_fill_pressed := Color(0.7, 0.32, 0.24, 1.0)
@export var fill_disabled := Color(0.22, 0.26, 0.22, 0.55)
@export var border_color := Color(0.85, 0.95, 0.86, 0.95)
@export var text_color := Color(0.07, 0.16, 0.1, 1.0)

var disabled := false
var _mode: Mode = Mode.WALK
var _hover := false
var _pressing := false
var _flip_tween: Tween = null
var _flip_busy := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(220, 56)
	resized.connect(_on_resized)
	_on_resized()


func _on_resized() -> void:
	pivot_offset = size * 0.5
	queue_redraw()


func get_mode() -> Mode:
	return _mode


func set_disabled(value: bool) -> void:
	if disabled == value:
		return
	disabled = value
	mouse_default_cursor_shape = (
		Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	)
	queue_redraw()


func set_mode(mode: Mode, animate: bool = true) -> void:
	if mode == _mode and not _flip_busy:
		return
	if not animate or not is_inside_tree() or not is_visible_in_tree():
		_kill_flip()
		_mode = mode
		scale = Vector2.ONE
		queue_redraw()
		return
	if _flip_busy and mode == _mode:
		return
	_kill_flip()
	_flip_busy = true
	_flip_tween = create_tween()
	_flip_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_flip_tween.tween_property(self, "scale:x", 0.02, 0.13).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_flip_tween.tween_callback(func() -> void:
		_mode = mode
		queue_redraw()
	)
	_flip_tween.tween_property(self, "scale:x", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_flip_tween.tween_callback(func() -> void:
		_flip_busy = false
		_flip_tween = null
		scale = Vector2.ONE
		queue_redraw()
	)


func _kill_flip() -> void:
	if _flip_tween != null and is_instance_valid(_flip_tween):
		_flip_tween.kill()
	_flip_tween = null
	_flip_busy = false
	scale = Vector2.ONE


func _gui_input(event: InputEvent) -> void:
	if disabled or _flip_busy:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _point_in_shape(event.position):
				_pressing = true
				queue_redraw()
				accept_event()
		elif _pressing:
			_pressing = false
			queue_redraw()
			if _point_in_shape(event.position):
				pressed.emit()
			accept_event()
	elif event is InputEventMouseMotion:
		var inside := _point_in_shape(event.position)
		if inside != _hover:
			_hover = inside
			queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover = false
		_pressing = false
		queue_redraw()


func _draw() -> void:
	var poly := _current_polygon()
	if poly.size() < 3:
		return
	var fill := _fill_for_state()
	draw_colored_polygon(poly, fill)
	draw_polyline(poly + PackedVector2Array([poly[0]]), border_color, 2.0, true)
	_draw_label()


func _fill_for_state() -> Color:
	if disabled:
		return fill_disabled
	var base := punch_fill if _mode == Mode.PUNCH else walk_fill
	var pressed_c := punch_fill_pressed if _mode == Mode.PUNCH else walk_fill_pressed
	if _pressing:
		return pressed_c
	if _hover:
		return base.lightened(0.08)
	return base


func _draw_label() -> void:
	var font := get_theme_default_font()
	if font == null:
		return
	var label := "Punch" if _mode == Mode.PUNCH else "Walk forward"
	var font_size := 16
	var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var text_pos := Vector2(
		(size.x - text_size.x) * 0.5,
		(size.y + font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	)
	## Arrow shaft is left-biased; nudge walk text slightly left of the tip.
	if _mode == Mode.WALK:
		var tip_w := size.y * 0.52
		text_pos.x = maxf(12.0, (size.x - tip_w - text_size.x) * 0.5)
	var tc := text_color if not disabled else Color(text_color, 0.55)
	if _mode == Mode.PUNCH:
		tc = Color(0.98, 0.94, 0.9, 1.0) if not disabled else Color(0.98, 0.94, 0.9, 0.5)
	draw_string(font, text_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tc)


func _current_polygon() -> PackedVector2Array:
	if _mode == Mode.PUNCH:
		return _spike_oval_polygon()
	return _arrow_polygon()


func _arrow_polygon() -> PackedVector2Array:
	var w := size.x
	var h := size.y
	var tip_w := h * 0.52
	var shaft_h := h * 0.62
	var top := (h - shaft_h) * 0.5
	var bottom := top + shaft_h
	var tip_base_x := w - tip_w
	return PackedVector2Array([
		Vector2(0.0, top),
		Vector2(tip_base_x, top),
		Vector2(tip_base_x, 0.0),
		Vector2(w, h * 0.5),
		Vector2(tip_base_x, h),
		Vector2(tip_base_x, bottom),
		Vector2(0.0, bottom),
	])


func _spike_oval_polygon() -> PackedVector2Array:
	var cx := size.x * 0.5
	var cy := size.y * 0.5
	var rx := size.x * 0.44
	var ry := size.y * 0.4
	var pts := PackedVector2Array()
	var spikes := 14
	var steps := spikes * 2
	for i in range(steps):
		var ang := TAU * float(i) / float(steps) - PI * 0.5
		var r_scale := 1.0 if i % 2 == 0 else 0.68
		pts.append(Vector2(cx + cos(ang) * rx * r_scale, cy + sin(ang) * ry * r_scale))
	return pts


func _point_in_shape(local_pos: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(local_pos, _current_polygon())
