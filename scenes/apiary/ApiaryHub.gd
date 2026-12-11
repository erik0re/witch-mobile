class_name ApiaryHub
extends PetJobHubBase
## Apiary: a screen of the home forest with two beehives. Picking a pet makes
## it the beekeeper (GameState.start_apiary). Tapping the pet reopens the list
## to swap.

const BG_COLOR := Color(0.47, 0.62, 0.38, 1.0)
const FIELD_MARGIN_TOP := 120.0
const FIELD_GAP_ABOVE_HOTBAR := 24.0

var _field: ApiaryField


func _background_color() -> Color:
	return BG_COLOR


func _backdrop_focus_tile() -> Vector2:
	return Vector2(44.0, 30.0)


func _job_active() -> bool:
	return GameState.is_apiary_active()


func _job_pet_uid() -> String:
	return str(GameState.get_apiary_pet().get("uid", ""))


func _job_pet_node() -> CottagePet:
	return _field.get_pet() if _field != null else null


func _assign_job_pet(uid: String) -> bool:
	return GameState.start_apiary(uid)


func _build_job_ui() -> void:
	_field = ApiaryField.new()
	_field.name = "ApiaryField"
	_field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_field)
	_field.pet_tapped.connect(show_pet_card)
	if _job_active():
		_field.set_pet(GameState.get_apiary_pet())
	_layout_job_ui.call_deferred()


func _on_job_pet_assigned(_uid: String, _previous_uid: String) -> void:
	_field.set_pet(GameState.get_apiary_pet())


func _layout_scene() -> void:
	super._layout_scene()
	_layout_job_ui()


func _layout_job_ui() -> void:
	if _field == null or size.x <= 0.0:
		return
	_field.play_rect = Rect2(
		0.0,
		FIELD_MARGIN_TOP,
		size.x,
		maxf(0.0, size.y - FIELD_MARGIN_TOP - MenuPanelLayout.hotbar_reserve() - FIELD_GAP_ABOVE_HOTBAR)
	)
	_field.layout_hives()
