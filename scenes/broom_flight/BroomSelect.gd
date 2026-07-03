extends MiniGameLevelSelect

const DEFAULT_FORWARD_SPEED := 247.5


func _ready() -> void:
	hub_location_id = "broom_flight_hub"
	title_text = "Choose your broom"
	subtitle_text = "Each broom handles differently in the air."
	background_color = Color(0.32, 0.48, 0.62, 1)
	empty_message = "No brooms found."
	super._ready()


func _row_subtitle(challenge: LevelDefinition) -> String:
	return _broom_feel_summary(challenge.broom_config)


func _broom_feel_summary(config: BroomConfig) -> String:
	if config == null:
		return "Classic flight"
	var parts: Array[String] = []
	if is_equal_approx(config.gravity, 880.0):
		parts.append("Floaty · strong lift, soft falls")
	elif is_equal_approx(config.gravity, 1045.0):
		parts.append("Softer · a little more glide")
	else:
		parts.append("Balanced flight")
	var speed_mult := config.forward_speed / DEFAULT_FORWARD_SPEED
	if speed_mult > 1.05:
		if is_equal_approx(speed_mult, 2.0):
			parts.append("2× speed")
		else:
			parts.append("%.1f× speed" % speed_mult)
	return " · ".join(parts)
