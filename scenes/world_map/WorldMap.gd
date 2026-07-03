extends Control

@onready var _challenge_panel: VBoxContainer = %ChallengeList
@onready var _back_button: Button = %BackButton
@onready var _bonus_label: Label = %BonusLabel

const MINI_GAMES_LOCATION_ID := "mini_games"


func _ready() -> void:
	_back_button.pressed.connect(func() -> void: SceneManager.go_to_cottage())
	call_deferred("_build_challenge_panel")


func _build_challenge_panel() -> void:
	for child in _challenge_panel.get_children():
		child.queue_free()

	var location := LevelRegistry.get_location(MINI_GAMES_LOCATION_ID)
	if location == null:
		var fallback := Label.new()
		fallback.text = "No mini games found."
		_challenge_panel.add_child(fallback)
		return

	GameState.current_location = location
	var challenges := location.challenges.duplicate()
	challenges.sort_custom(func(a: LevelDefinition, b: LevelDefinition) -> bool:
		return a.challenge_index < b.challenge_index
	)

	for challenge in challenges:
		_challenge_panel.add_child(_make_challenge_row(challenge))

	_refresh_bonus_label(location)


func _make_challenge_row(challenge: LevelDefinition) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var name_label := Label.new()
	name_label.text = challenge.display_name
	name_label.custom_minimum_size = Vector2(72, 0)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 20)
	row.add_child(name_label)

	var play_button := Button.new()
	play_button.text = "Play"
	play_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_button.pressed.connect(_start_challenge.bind(challenge))
	row.add_child(play_button)

	var reward_label := Label.new()
	reward_label.text = "%d gold" % challenge.gold_reward
	reward_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(reward_label)

	return row


func _start_challenge(challenge: LevelDefinition) -> void:
	if challenge.id == "spell_seeker":
		var hub := LevelRegistry.get_location("spell_seeker_hub")
		if hub != null:
			GameState.current_location = hub
		SceneManager.go_to_spell_seeker_select()
		return
	if challenge.id == "broom_flight":
		var hub := LevelRegistry.get_location("broom_flight_hub")
		if hub != null:
			GameState.current_location = hub
		SceneManager.go_to_broom_select()
		return
	if challenge.id == "forest_wolf_chase":
		var hub := LevelRegistry.get_location("wolf_chase_hub")
		if hub != null:
			GameState.current_location = hub
		SceneManager.go_to_wolf_chase_select()
		return
	SceneManager.go_to_level(challenge)


func _refresh_bonus_label(location: LocationDefinition) -> void:
	if GameState.can_claim_location_bonus(location):
		_bonus_label.text = "All cleared! Bonus: %d gold (claim in cottage)" % location.completion_bonus_gold
	elif location.id in GameState.bonus_claimed_location_ids:
		_bonus_label.text = "Location bonus claimed."
	elif GameState.is_location_fully_cleared(location):
		_bonus_label.text = "All mini games complete!"
	else:
		_bonus_label.text = "Clear all 4 for a %d gold bonus." % location.completion_bonus_gold
