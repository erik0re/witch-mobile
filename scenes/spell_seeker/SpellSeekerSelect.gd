extends MiniGameLevelSelect


func _ready() -> void:
	hub_location_id = "spell_seeker_hub"
	title_text = "Spell Seeker"
	subtitle_text = "Choose a level."
	background_color = Color(0.12, 0.1, 0.18, 1)
	empty_message = "No Spell Seeker levels found."
	super._ready()


func _row_subtitle(challenge: LevelDefinition) -> String:
	var config := challenge.spell_seeker_config
	var goal := config.score_goal if config != null else challenge.score_goal
	var subtitle := "%d pts to win" % goal
	if config != null and config.curses_enabled:
		subtitle += " · cursed"
	if config != null and config.gold_tiles_enabled:
		subtitle += " · gold tiles"
	return subtitle
