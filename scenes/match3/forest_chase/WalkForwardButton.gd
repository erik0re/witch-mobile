class_name WalkForwardButton
extends Control
## Coin-flip action control: walk arrow sign ↔ punch spike oval.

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
var _arrow_tex: Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(220, 56)
	_arrow_tex = WoodlandUi.arrow_sign_texture()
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
	if _mode == Mode.WALK:
		_draw_walk_arrow()
		return
	var poly := _spike_oval_polygon()
	if poly.size() < 3:
		return
	draw_colored_polygon(poly, _fill_for_state())
	draw_polyline(poly + PackedVector2Array([poly[0]]), border_color, 2.0, true)
	_draw_punch_label()


func _draw_walk_arrow() -> void:
	if _arrow_tex == null:
		## Fallback procedural arrow if asset missing.
		var poly := _arrow_polygon()
		draw_colored_polygon(poly, _fill_for_state())
		draw_polyline(poly + PackedVector2Array([poly[0]]), border_color, 2.0, true)
		_draw_walk_label()
		return
	var tex_size := _arrow_tex.get_size()
	var pad := 6.0
	var avail := size - Vector2(pad * 2.0, pad * 2.0)
	## Leave room for the cream label under/over the arrow art.
	var label_band := 18.0
	avail.y = maxf(8.0, avail.y - label_band)
	var scale := minf(avail.x / tex_size.x, avail.y / tex_size.y)
	var draw_size := tex_size * scale
	var dest := Rect2(
		Vector2((size.x - draw_size.x) * 0.5, pad + (avail.y - draw_size.y) * 0.35),
		draw_size
	)
	var modulate := Color.WHITE
	if disabled:
		modulate = Color(1.0, 1.0, 1.0, 0.45)
	elif _pressing:
		modulate = Color(0.88, 0.88, 0.86, 1.0)
	elif _hover:
		modulate = Color(1.06, 1.06, 1.04, 1.0)
	draw_texture_rect(_arrow_tex, dest, false, modulate)
	_draw_walk_label()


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


func _draw_punch_label() -> void:
	var font := get_theme_default_font()
	if font == null:
		return
	var label := "Punch"
	var font_size := 16
	var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var text_pos := Vector2(
		(size.x - text_size.x) * 0.5,
		(size.y + font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	)
	var tc := Color(0.98, 0.94, 0.9, 1.0) if not disabled else Color(0.98, 0.94, 0.9, 0.5)
	draw_string(font, text_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tc)


func _draw_walk_label() -> void:
	var font := get_theme_default_font()
	if font == null:
		return
	var label := "Walk forward"
	var font_size := 15
	var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var text_pos := Vector2(
		(size.x - text_size.x) * 0.5,
		size.y - 6.0 - font.get_descent(font_size)
	)
	var cream := MiniGameTheme.CREAM_TEXT
	var tc := cream if not disabled else Color(cream, 0.55)
	draw_string(font, text_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tc)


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
	if _mode == Mode.WALK:
		return Rect2(Vector2.ZERO, size).has_point(local_pos)
	return Geometry2D.is_point_in_polygon(local_pos, _spike_oval_polygon())
