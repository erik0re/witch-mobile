extends Label
## Top-bar clock label. Connects to GameClock and disconnects on exit
## so scene changes don't leave dangling signal lambdas.


func _ready() -> void:
	_refresh()
	if not GameClock.minute_changed.is_connected(_on_minute_changed):
		GameClock.minute_changed.connect(_on_minute_changed)
	if not GameClock.period_changed.is_connected(_on_period_changed):
		GameClock.period_changed.connect(_on_period_changed)


func _exit_tree() -> void:
	if GameClock.minute_changed.is_connected(_on_minute_changed):
		GameClock.minute_changed.disconnect(_on_minute_changed)
	if GameClock.period_changed.is_connected(_on_period_changed):
		GameClock.period_changed.disconnect(_on_period_changed)


func _on_minute_changed(_hour: int, _minute: int, _minute_of_day: int) -> void:
	_refresh()


func _on_period_changed(_period: StringName) -> void:
	_refresh()


func _refresh() -> void:
	text = GameClock.format_hud()
