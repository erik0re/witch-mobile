class_name Match3Hud
extends PanelContainer

signal time_expired
signal restart_pressed

@export var duration_seconds: float = 60.0

var score: int = 0
var _time_left: float = 0.0
var _running := false

@onready var _timer_label: Label = %TimerLabel
@onready var _score_label: Label = %ScoreLabel
@onready var _restart_button: Button = %RestartButton


func _ready() -> void:
	_restart_button.pressed.connect(_on_restart_pressed)


func _process(delta: float) -> void:
	if not _running:
		return
	_time_left -= delta
	if _time_left <= 0.0:
		_time_left = 0.0
		_running = false
		_update_timer_label()
		time_expired.emit()
		return
	_update_timer_label()


func start_round() -> void:
	_time_left = duration_seconds
	score = 0
	_running = true
	_update_timer_label()
	_update_score_label()


func stop_timer() -> void:
	_running = false


func is_running() -> bool:
	return _running


func add_score(points: int) -> void:
	score += points
	_update_score_label()


func _on_restart_pressed() -> void:
	restart_pressed.emit()


func _update_timer_label() -> void:
	if _timer_label == null:
		return
	var total_seconds: int = maxi(0, int(ceili(_time_left)))
	var minutes: int = total_seconds / 60
	var secs: int = total_seconds % 60
	_timer_label.text = "%d:%02d" % [minutes, secs]
	if _time_left <= 10.0 and _running:
		_timer_label.modulate = Color(1.0, 0.45, 0.35)
	else:
		_timer_label.modulate = Color.WHITE


func _update_score_label() -> void:
	if _score_label == null:
		return
	_score_label.text = "Score: %d" % score
