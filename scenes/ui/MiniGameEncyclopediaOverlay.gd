extends CanvasLayer

signal closed

const _UI := preload("res://scripts/ui/MiniGameUi.gd")
const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")
const _DATA := preload("res://scripts/ui/MiniGameEncyclopediaData.gd")
const FADE_DURATION := 0.16

@export var theme_id: String = "map"

@onready var _overlay_root: Control = %OverlayRoot
@onready var _dimmer: ColorRect = %Dimmer
@onready var _entries_box: VBoxContainer = %EntriesBox

var _fade_tween: Tween


func _ready() -> void:
	_UI.make_process_always(self)
	_overlay_root.visible = false
	_dimmer.modulate = Color(1, 1, 1, 0)
	_dimmer.gui_input.connect(_on_dimmer_gui_input)
	call_deferred("_apply_theme")


func open() -> void:
	if _overlay_root.visible:
		return
	_reload_entries()
	_set_overlay_open(true)


func close() -> void:
	if not _overlay_root.visible:
		return
	_set_overlay_open(false)


func is_open() -> bool:
	return _overlay_root.visible


func _apply_theme() -> void:
	_UI.decorate_encyclopedia_overlay(self, _THEME.palette_for_id(theme_id))
	_reload_entries()


func _reload_entries() -> void:
	for child in _entries_box.get_children():
		child.queue_free()
	var palette := _THEME.palette_for_id(theme_id)
	for entry in _DATA.entries_for_theme(theme_id):
		_entries_box.add_child(_make_entry_card(entry, palette))


func _make_entry_card(entry: Dictionary, palette: MiniGameTheme.Palette) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_THEME.apply_menu_frame(card, _THEME.MenuFrameKind.CARD)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 10)
	card.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	margin.add_child(box)
	var title := Label.new()
	title.text = String(entry.get("title", ""))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", palette.title)
	box.add_child(title)
	var body := Label.new()
	body.text = String(entry.get("body", ""))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 13)
	body.add_theme_color_override("font_color", palette.subtitle)
	box.add_child(body)
	return card


func _set_overlay_open(should_open: bool) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if should_open:
		_overlay_root.visible = true
		_dimmer.modulate = Color(1, 1, 1, 0)
		_fade_tween = create_tween()
		_fade_tween.tween_property(_dimmer, "modulate", Color.WHITE, FADE_DURATION)
		return
	_fade_tween = create_tween()
	_fade_tween.tween_property(_dimmer, "modulate", Color(1, 1, 1, 0), FADE_DURATION)
	_fade_tween.tween_callback(_hide_overlay)


func _hide_overlay() -> void:
	_overlay_root.visible = false
	closed.emit()


func _on_dimmer_gui_input(event: InputEvent) -> void:
	if not _overlay_root.visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close()
	elif event is InputEventScreenTouch and event.pressed:
		close()
