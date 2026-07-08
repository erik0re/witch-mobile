extends MiniGameLevelSelect

const _UI := preload("res://scripts/ui/MiniGameUi.gd")
const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")

const LEVEL_ACCENTS: Dictionary = {
	"spell_seeker_xo": Color(0.9, 0.42, 0.44),
	"spell_seeker_1234": Color(0.45, 0.68, 0.95),
	"spell_seeker_prime": Color(0.92, 0.5, 0.32),
	"spell_seeker_pi": Color(0.36, 0.58, 0.92),
	"spell_seeker_alphabet": Color(0.7, 0.52, 0.9),
}


func _ready() -> void:
	hub_location_id = "spell_seeker_hub"
	title_text = "Spell Seeker"
	subtitle_text = "Pick a spell pattern to practice."
	background_color = Color(0.06, 0.11, 0.07, 1)
	panel_border_color = Color(0.12, 0.36, 0.16, 1)
	panel_fill_color = Color(0.62, 0.8, 0.56, 1)
	panel_corner_radius = 44
	panel_max_width = 328
	empty_message = "No Spell Seeker levels found."
	_UI.decorate_level_select_exports(self, _THEME.spell_palette())
	super._ready()


func _level_accent_color(challenge: LevelDefinition, list_index: int) -> Color:
	if LEVEL_ACCENTS.has(challenge.id):
		return LEVEL_ACCENTS[challenge.id]
	return super._level_accent_color(challenge, list_index)


func _row_details_collapsible() -> bool:
	return true


func _row_subtitle(challenge: LevelDefinition) -> String:
	var config := challenge.spell_seeker_config
	var subtitle := "Endless — survive until the curse wins"
	var best := GameState.get_spell_seeker_best_score(challenge.id)
	if best > 0:
		subtitle += " · best %d" % best
	if config != null and config.step_mode == SpellSeekerConfig.StepMode.SEQUENCE_STEP:
		if not config.sequence_label.is_empty():
			subtitle += " · %s" % config.sequence_label
		elif not config.sequence_symbols.is_empty():
			subtitle += " · %s" % _short_symbol_preview(config.sequence_symbols)
		elif not config.tile_symbols.is_empty():
			subtitle += " · %s" % "·".join(config.tile_symbols)
		else:
			var seq := config.sequence_values if not config.sequence_values.is_empty() else config.tile_values
			if seq.is_empty():
				subtitle += " · sequence steps"
			else:
				subtitle += " · %s" % "·".join(seq.map(func(v: int) -> String: return str(v)))
	if config != null and config.curses_enabled:
		subtitle += " · cursed"
	if config != null and config.gold_tiles_enabled:
		subtitle += " · gold tiles"
	return subtitle


func _short_symbol_preview(symbols: Array[String]) -> String:
	if symbols.size() <= 7:
		return "·".join(symbols)
	return "%s…%s" % [symbols[0], symbols[symbols.size() - 1]]
