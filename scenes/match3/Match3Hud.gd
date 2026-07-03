class_name Match3Hud
extends PanelContainer

signal restart_pressed

var score: int = 0
var moves: int = 0
var _elapsed_seconds: float = 0.0
var _running := false

@onready var _timer_label: Label = %TimerLabel
@onready var _moves_label: Label = %MovesLabel
@onready var _score_label: Label = %ScoreLabel
@onready var _restart_button: Button = %RestartButton


func _ready() -> void:
	_restart_button.pressed.connect(_on_restart_pressed)


func _process(delta: float) -> void:
	if not _running:
		return
	_elapsed_seconds += delta
	_update_timer_label()


func start_round() -> void:
	_elapsed_seconds = 0.0
	score = 0
	moves = 0
	_running = true
	_update_timer_label()
	_update_moves_label()
	_update_score_label()


func add_move() -> void:
	moves += 1
	_update_moves_label()


func stop_timer() -> void:
	_running = false
	_update_timer_label()


func is_running() -> bool:
	return _running


func get_elapsed_seconds() -> float:
	return _elapsed_seconds


func get_elapsed_display() -> String:
	return _format_elapsed(_elapsed_seconds)


func add_score(points: int) -> void:
	score += points
	_update_score_label()


func _on_restart_pressed() -> void:
	restart_pressed.emit()


func _update_timer_label() -> void:
	if _timer_label == null:
		return
	_timer_label.text = _format_elapsed(_elapsed_seconds)
	_timer_label.modulate = Color.WHITE


func _format_elapsed(seconds: float) -> String:
	var total_seconds: int = maxi(0, int(floor(seconds)))
	var minutes: int = total_seconds / 60
	var secs: int = total_seconds % 60
	return "%d:%02d" % [minutes, secs]


func _update_moves_label() -> void:
	if _moves_label == null:
		return
	_moves_label.text = "Moves: %d" % moves


func _update_score_label() -> void:
	if _score_label == null:
		return
	_score_label.text = "Score: %d" % score
