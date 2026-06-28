extends Control

@onready var _title_label: Label = %TitleLabel
@onready var _challenge_list: VBoxContainer = %ChallengeList
@onready var _bonus_button: Button = %BonusButton
@onready var _back_button: Button = %BackButton
@onready var _gold_label: Label = %GoldLabel


func _ready() -> void:
	_back_button.pressed.connect(func() -> void: SceneManager.go_to_world_map())
	_bonus_button.pressed.connect(_on_bonus_pressed)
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
		button.text = "%s — %d gold" % [challenge.display_name, challenge.gold_reward]
		if completed:
			button.text += " ✓"
			button.disabled = true
		else:
			button.pressed.connect(_start_challenge.bind(challenge))
		row.add_child(button)
		_challenge_list.add_child(row)

	var bonus_ready := GameState.can_claim_location_bonus(location)
	var bonus_claimed := location.id in GameState.bonus_claimed_location_ids
	if bonus_claimed:
		_bonus_button.text = "Bonus claimed!"
		_bonus_button.disabled = true
	elif bonus_ready:
		_bonus_button.text = "Claim bonus (%d gold)!" % location.completion_bonus_gold
		_bonus_button.disabled = false
	else:
		_bonus_button.text = "Complete all 3 for bonus (%d gold)" % location.completion_bonus_gold
		_bonus_button.disabled = true


func _start_challenge(challenge: LevelDefinition) -> void:
	SceneManager.go_to_level(challenge)


func _on_bonus_pressed() -> void:
	var location := GameState.current_location
	if location == null:
		return
	var awarded := GameState.claim_location_bonus(location)
	if awarded > 0:
		_refresh()
