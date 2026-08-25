extends Control

const _UI := preload("res://scripts/ui/MiniGameUi.gd")
const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")
const ACCENTS: Array[Color] = [
	Color(0.62, 0.48, 0.88),
	Color(0.38, 0.62, 0.92),
	Color(0.92, 0.48, 0.28),
	Color(0.42, 0.72, 0.48),
]

@onready var _challenge_panel: VBoxContainer = %ChallengeList
@onready var _back_button: Button = %BackButton

const MINI_GAMES_LOCATION_ID := "mini_games"


func _ready() -> void:
	_UI.decorate_world_map(self, _THEME.map_palette())
	_back_button.pressed.connect(func() -> void: SceneManager.go_to_cottage())
	call_deferred("_build_challenge_panel")


func _build_challenge_panel() -> void:
	for child in _challenge_panel.get_children():
		child.queue_free()

	var location := LevelRegistry.get_location(MINI_GAMES_LOCATION_ID)
	if location == null:
		var fallback := Label.new()
		fallback.text = "No mini games found."
		fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_challenge_panel.add_child(fallback)
		return

	GameState.current_location = location
	var challenges := location.challenges.duplicate()
	challenges.sort_custom(func(a: LevelDefinition, b: LevelDefinition) -> bool:
		return a.challenge_index < b.challenge_index
	)

	var palette := _THEME.map_palette()
	for i in challenges.size():
		var accent := ACCENTS[i % ACCENTS.size()]
		_challenge_panel.add_child(
			_UI.make_world_map_card(challenges[i], palette, accent, _start_challenge)
		)


func _start_challenge(challenge: LevelDefinition) -> void:
	if challenge.id == "spell_seeker":
		var hub := LevelRegistry.get_location("spell_seeker_hub")
		if hub != null:
			GameState.current_location = hub
		SceneManager.go_to_spell_seeker_select()
		return
	if challenge.id == "broom_flight":
		SceneManager.go_to_broom_setup()
		return
	if challenge.id == "witchy_wings":
		SceneManager.go_to_witchy_wings_setup()
		return
	if challenge.id == "forest_wolf_chase":
		SceneManager.go_to_wolf_chase_setup()
		return
	if challenge.id == "whispering_woods_01":
		SceneManager.go_to_lava_setup()
		return
	if challenge.id == "potion_pipes":
		SceneManager.go_to_potion_pipes_setup()
		return
	SceneManager.go_to_level(challenge)
