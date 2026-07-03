class_name MiniGameLevelSelect
extends Control

@export var hub_location_id: String = ""
@export var title_text: String = "Choose a level"
@export var subtitle_text: String = ""
@export var background_color: Color = Color(0.32, 0.48, 0.62, 1)
@export var empty_message: String = "No levels found."

@onready var _level_list: VBoxContainer = %LevelList
@onready var _back_button: Button = %BackButton
@onready var _gold_label: Label = %GoldLabel
@onready var _title_label: Label = %TitleLabel
@onready var _subtitle_label: Label = %SubtitleLabel
@onready var _background: ColorRect = %Background


func _ready() -> void:
	_apply_header()
	_back_button.pressed.connect(func() -> void: SceneManager.go_to_world_map())
	_refresh()


func _apply_header() -> void:
	_title_label.text = title_text
	_subtitle_label.text = subtitle_text
	_background.color = background_color


func _refresh() -> void:
	_gold_label.text = "Gold: %d" % GameState.gold
	for child in _level_list.get_children():
		child.queue_free()

	var location := LevelRegistry.get_location(hub_location_id)
	if location == null:
		var missing := Label.new()
		missing.text = empty_message
		missing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_level_list.add_child(missing)
		return

	GameState.current_location = location
	var challenges := location.challenges.duplicate()
	challenges.sort_custom(func(a: LevelDefinition, b: LevelDefinition) -> bool:
		return a.challenge_index < b.challenge_index
	)

	for challenge in challenges:
		_level_list.add_child(_make_level_row(challenge))


func _make_level_row(challenge: LevelDefinition) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_CENTER

	var subtitle := _row_subtitle(challenge)
	var label_text := challenge.display_name
	if not subtitle.is_empty():
		label_text = "%s\n%s" % [challenge.display_name, subtitle]

	var name_label := Label.new()
	name_label.text = label_text
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_stretch_ratio = 1.0
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 18)
	row.add_child(name_label)

	var play_button := Button.new()
	play_button.text = "Play"
	play_button.custom_minimum_size = Vector2(72, 44)
	play_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	play_button.pressed.connect(_start_level.bind(challenge))
	row.add_child(play_button)

	var reward_label := Label.new()
	reward_label.text = "%d gold" % challenge.gold_reward
	reward_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	reward_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(reward_label)

	return row


func _row_subtitle(_challenge: LevelDefinition) -> String:
	return ""


func _start_level(challenge: LevelDefinition) -> void:
	SceneManager.go_to_level(challenge)
