extends MiniGameLevelSelect


func _ready() -> void:
	hub_location_id = "wolf_chase_hub"
	title_text = "Wolf Chase"
	subtitle_text = "Outrun the wolf through the forest."
	background_color = Color(0.1, 0.16, 0.11, 1)
	empty_message = "No wolf chase levels found."
	super._ready()


func _row_subtitle(challenge: LevelDefinition) -> String:
	var config := challenge.wolf_chase_config
	if config == null:
		return "Forest signs"
	if config.gem_type_count >= 5:
		return "Includes spirit orbs"
	return "Forest signs only"
