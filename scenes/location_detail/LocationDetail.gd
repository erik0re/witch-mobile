extends Control

@onready var _title_label: Label = %TitleLabel
@onready var _challenge_list: VBoxContainer = %ChallengeList
@onready var _back_button: Button = %BackButton
@onready var _gold_label: Label = %GoldLabel


func _ready() -> void:
	_back_button.pressed.connect(func() -> void: SceneManager.go_to_world_map())
	_refresh()


func _refresh() -> void:
	var location := GameState.current_location
	if location == null:
		_title_label.text = "Unknown location"
		return

	_title_label.text = location.display_name
	_gold_label.text = "Gold: %d" % GameState.gold

	for child in _challenge_list.get_children():
		child.queue_free()

	for challenge in location.challenges:
		var row := HBoxContainer.new()
		var button := Button.new()
		var completed := GameState.is_level_completed(challenge.id)
		button.text = challenge.display_name
		if completed:
			button.text += " ✓"
		button.pressed.connect(_start_challenge.bind(challenge))
		row.add_child(button)
		_challenge_list.add_child(row)


func _start_challenge(challenge: LevelDefinition) -> void:
	SceneManager.go_to_level(challenge)
