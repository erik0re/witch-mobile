class_name MiniGameLoadingOverlay
extends Control

const FADE_IN_DURATION := 0.22
const FADE_OUT_DURATION := 0.30
const MIN_DISPLAY_TIME := 0.2

var _dim: ColorRect
var _label: Label
var _fade_tween: Tween
var _show_started_ms := 0
var _session := 0
var _pending_palette: MiniGameTheme.Palette


func _ready() -> void:
	name = "LoadingOverlay"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	modulate = Color(1.0, 1.0, 1.0, 0.0)

	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_dim.grow_vertical = Control.GROW_DIRECTION_BOTH
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.color = Color(0.08, 0.09, 0.11, 0.88)
	add_child(_dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.grow_horizontal = Control.GROW_DIRECTION_BOTH
	center.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(center)

	var panel := PanelContainer.new()
	panel.name = "MessagePanel"
	center.add_child(panel)

	_label = Label.new()
	_label.text = "Loading..."
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_color", ProfileMenuTheme.palette().text)
	panel.add_child(_label)
	MiniGameTheme.style_paper_outline(panel, 8.0)

	_apply_palette_if_ready()


func apply_palette(palette: MiniGameTheme.Palette) -> void:
	_pending_palette = palette
	_apply_palette_if_ready()


func begin_loading(message: String = "Loading...") -> void:
	_session += 1
	if _label != null:
		_label.text = message
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	modulate.a = 0.0
	_show_started_ms = Time.get_ticks_msec()
	_kill_fade_tween()
	_fade_tween = create_tween()
	_fade_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_fade_tween.tween_property(self, "modulate:a", 1.0, FADE_IN_DURATION)


func finish_loading() -> void:
	var session := _session
	if not visible:
		return
	if _fade_tween != null and _fade_tween.is_running():
		await _fade_tween.finished
		if session != _session:
			return
	var elapsed_ms := Time.get_ticks_msec() - _show_started_ms
	var remaining_ms := int(MIN_DISPLAY_TIME * 1000.0) - elapsed_ms
	if remaining_ms > 0:
		await get_tree().create_timer(float(remaining_ms) / 1000.0).timeout
		if session != _session:
			return
	_kill_fade_tween()
	_fade_tween = create_tween()
	_fade_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_fade_tween.tween_property(self, "modulate:a", 0.0, FADE_OUT_DURATION)
	await _fade_tween.finished
	if session != _session:
		return
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _apply_palette_if_ready() -> void:
	if _pending_palette == null or _dim == null or _label == null:
		return
	var dim_color := _pending_palette.background.darkened(0.72)
	dim_color.a = 0.88
	_dim.color = dim_color
	## Paper fill stays cream, so the label stays dark ink.
	_label.add_theme_color_override("font_color", ProfileMenuTheme.palette().text)


func _kill_fade_tween() -> void:
	if _fade_tween != null:
		_fade_tween.kill()
		_fade_tween = null
