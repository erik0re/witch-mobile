class_name MiniGameHintControl
extends Control

signal hint_toggled(is_open: bool)

const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")
const FADE_DURATION := 0.16

@onready var _hint_button: Button = %HintButton
@onready var _overlay_layer: CanvasLayer = %HintOverlayLayer
@onready var _dimmer: ColorRect = %Dimmer
@onready var _hint_panel: PanelContainer = %HintPanel
@onready var _hint_label: Label = %HintLabel

var _fade_tween: Tween


func _ready() -> void:
	_overlay_layer.visible = false
	_dimmer.modulate = Color(1, 1, 1, 0)
	_hint_button.pressed.connect(_toggle_hint)
	_dimmer.gui_input.connect(_on_dimmer_gui_input)
	size_flags_horizontal = Control.SIZE_SHRINK_END
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	custom_minimum_size = Vector2(36, 36)


func set_hint_text(text: String) -> void:
	_hint_label.text = text


func close_hint() -> void:
	if not _overlay_layer.visible:
		return
	_set_overlay_open(false)


func is_open() -> bool:
	return _overlay_layer.visible


func apply_palette(palette: MiniGameTheme.Palette) -> void:
	_hint_panel.add_theme_stylebox_override("panel", _THEME.panel_style(palette))
	_THEME.style_button(_hint_button, palette, palette.panel_border.lightened(0.08))
	_hint_button.add_theme_font_size_override("font_size", 18)
	_hint_label.add_theme_color_override("font_color", palette.subtitle)
	_hint_label.add_theme_font_size_override("font_size", 13)


func _toggle_hint() -> void:
	_set_overlay_open(not _overlay_layer.visible)


func _set_overlay_open(open: bool) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()

	if open:
		_overlay_layer.visible = true
		_dimmer.modulate = Color(1, 1, 1, 0)
		_fade_tween = create_tween()
		_fade_tween.tween_property(_dimmer, "modulate", Color.WHITE, FADE_DURATION)
		hint_toggled.emit(true)
		return

	_fade_tween = create_tween()
	_fade_tween.tween_property(_dimmer, "modulate", Color(1, 1, 1, 0), FADE_DURATION)
	_fade_tween.tween_callback(_hide_overlay)
	hint_toggled.emit(false)


func _hide_overlay() -> void:
	_overlay_layer.visible = false


func _on_dimmer_gui_input(event: InputEvent) -> void:
	if not _overlay_layer.visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close_hint()
	elif event is InputEventScreenTouch and event.pressed:
		close_hint()
