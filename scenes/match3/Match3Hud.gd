class_name Match3Hud
extends CanvasLayer

signal restart_pressed

const HUD_BAR_HEIGHT := 52.0

var score: int = 0
var moves: int = 0
var distance_meters: int = 0
var floor_index: int = 1
var _elapsed_seconds: float = 0.0
var _running := false
var _show_distance := false
var _show_floor := false

@onready var _hud_root: Control = $HudRoot
@onready var _stats_label: Label = %StatsLabel
@onready var _restart_button: Button = %RestartButton
@onready var _skip_button: Button = find_child("SkipButton", true, false) as Button
@onready var _hint_control: MiniGameHintControl = (
	find_child("MiniGameHintControl", true, false) as MiniGameHintControl
)

var _score_counter: SlotCounter
var _distance_counter: SlotCounter


func get_skip_button() -> Button:
	return _skip_button


func get_hint_control() -> MiniGameHintControl:
	return _hint_control


func _ready() -> void:
	layer = 94
	_ensure_slot_counters()
	_restart_button.pressed.connect(_on_restart_pressed)
	if _skip_button != null:
		_skip_button.visible = false
	get_viewport().size_changed.connect(_on_viewport_resized)
	call_deferred("_apply_layout")


func _ensure_slot_counters() -> void:
	if _stats_label == null:
		return
	var row := _stats_label.get_parent() as HBoxContainer
	if row == null:
		return
	if _score_counter == null:
		_score_counter = WoodlandUi.make_slot_counter(2.4)
		_score_counter.name = "ScoreCounter"
		row.add_child(_score_counter)
		row.move_child(_score_counter, _stats_label.get_index() + 1)
	if _distance_counter == null:
		_distance_counter = WoodlandUi.make_slot_counter(2.4)
		_distance_counter.name = "DistanceCounter"
		row.add_child(_distance_counter)
		row.move_child(_distance_counter, _score_counter.get_index() + 1)
	_distance_counter.visible = true
	_score_counter.set_value(score)
	_distance_counter.set_value(distance_meters)


func _on_viewport_resized() -> void:
	_apply_layout()


func _apply_layout() -> void:
	var ui := preload("res://scripts/ui/MiniGameUi.gd")
	ui.apply_play_hud_layout(self)


func _process(delta: float) -> void:
	if not _running:
		return
	_elapsed_seconds += delta
	_update_stats_label()


func start_round(show_distance: bool = false, show_floor: bool = false) -> void:
	_elapsed_seconds = 0.0
	score = 0
	moves = 0
	distance_meters = 0
	floor_index = 1
	_show_distance = show_distance
	_show_floor = show_floor
	_running = true
	if _skip_button != null:
		_skip_button.visible = false
	_ensure_slot_counters()
	_update_stats_label()


func set_floor_index(index: int) -> void:
	floor_index = maxi(1, index)
	_update_stats_label()


func set_distance_meters(meters: int) -> void:
	distance_meters = maxi(0, meters)
	if _distance_counter != null:
		_distance_counter.set_value(distance_meters)
	_update_stats_label()


func add_move() -> void:
	moves += 1
	_update_stats_label()


func stop_timer() -> void:
	_running = false
	_update_stats_label()


func is_running() -> bool:
	return _running


func get_elapsed_seconds() -> float:
	return _elapsed_seconds


func get_elapsed_display() -> String:
	return _format_elapsed(_elapsed_seconds)


func add_score(points: int) -> void:
	score += points
	if _score_counter != null:
		_score_counter.set_value(score)
	_update_stats_label()


func apply_theme(palette: MiniGameTheme.Palette) -> void:
	var panel := $HudRoot/HudPanel as PanelContainer
	if panel != null:
		panel.add_theme_stylebox_override("panel", MiniGameTheme.hud_style(palette))
	_stats_label.add_theme_color_override("font_color", palette.text)
	_stats_label.add_theme_font_size_override("font_size", 14)
	for button in [_restart_button, _skip_button]:
		if button == null:
			continue
		button.custom_minimum_size = Vector2(64, 34)
		MiniGameTheme.style_wood_button(button, palette)
	var hint := _hint_control
	if hint == null:
		hint = find_child("MiniGameHintControl", true, false) as MiniGameHintControl
	if hint != null:
		hint.apply_palette(palette)


func _on_restart_pressed() -> void:
	restart_pressed.emit()


func _update_stats_label() -> void:
	if _stats_label == null:
		return
	var parts: Array[String] = [_format_elapsed(_elapsed_seconds), "%d moves" % moves]
	if _show_floor:
		parts.append("Floor %d" % floor_index)
	_stats_label.text = " · ".join(parts)
	if _score_counter != null:
		_score_counter.set_value(score)
		_score_counter.visible = true
	if _distance_counter != null:
		_distance_counter.visible = true
		_distance_counter.set_value(distance_meters)


func _format_elapsed(seconds: float) -> String:
	var total_seconds: int = maxi(0, int(floor(seconds)))
	var minutes: int = int(float(total_seconds) / 60.0)
	var secs: int = total_seconds % 60
	return "%d:%02d" % [minutes, secs]
