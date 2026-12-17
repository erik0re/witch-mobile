class_name RanchHub
extends PetJobHubBase
## Ranch: home-forest grass with the ranch animals on a farm-sized grid. The up
## arrow buys more beehives and chickens. Picking a pet makes it the rancher.

const BG_COLOR := Color(0.47, 0.62, 0.38, 1.0)

var _field: RanchField


func _background_color() -> Color:
	return BG_COLOR


func _backdrop_focus_tile() -> Vector2:
	return Vector2(44.0, 30.0)


func _tutorial_place() -> StringName:
	return HomeButtonCatalog.APIARY


func _tutorial_targets(step: String) -> Array:
	if step == Tutorial.RANCH_UPGRADES:
		return [_upgrade_button] if not _home_menu.is_open() else []
	return super(step)


func _tutorial_poll(step: String) -> void:
	if step == Tutorial.RANCH_UPGRADES:
		if _upgrades.is_open():
			Tutorial.finish(step)
		return
	super(step)


func _job_active() -> bool:
	return GameState.is_apiary_active()


func _job_pet_uid() -> String:
	return str(GameState.get_apiary_pet().get("uid", ""))


func _job_pet_node() -> CottagePet:
	return _field.get_pet() if _field != null else null


func _assign_job_pet(uid: String) -> bool:
	return GameState.start_apiary(uid)


func _build_job_ui() -> void:
	_field = RanchField.new()
	_field.name = "RanchField"
	_field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_field)
	_field.pet_tapped.connect(show_pet_card)

	add_upgrades(RanchUpgradesPanel.new())
	_upgrades.upgraded.connect(_field.layout_pens)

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
	_field.play_rect = job_play_rect()
	_field.layout_pens()
	place_upgrade_button()
