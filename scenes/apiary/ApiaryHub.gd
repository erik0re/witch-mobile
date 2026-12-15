class_name ApiaryHub
extends PetJobHubBase
## Apiary: home-forest grass, beehives, and one flower plot beside each hive
## that has one. The up arrow buys more hives and plots. Picking a pet makes
## it the beekeeper. Tapping a plot opens the seed list.

const BG_COLOR := Color(0.47, 0.62, 0.38, 1.0)

var _field: ApiaryField
var _seed_menu: SeedMenu
var _assign_plot := -1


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
	_field.assignment_requested.connect(_open_seed_list)
	_field.focus_changed.connect(_on_plot_focus)

	_seed_menu = SeedMenu.new()
	_seed_menu.name = "SeedMenu"
	add_drop_up(_seed_menu, _on_seed_picked, _on_plot_cleared)

	add_upgrades(ApiaryUpgradesPanel.new())
	_upgrades.upgraded.connect(_field.layout_hives)

	if _job_active():
		_field.set_pet(GameState.get_apiary_pet())
	_layout_job_ui.call_deferred()


func _on_job_pet_assigned(_uid: String, _previous_uid: String) -> void:
	_field.set_pet(GameState.get_apiary_pet())


func _on_plot_focus(index: int) -> void:
	if index == _assign_plot:
		return
	_assign_plot = index
	_close_seed_list()


func _open_seed_list(index: int) -> void:
	_assign_plot = index
	_seed_menu.visible = true
	_layout_job_ui()
	_seed_menu.set_open(true)


func _on_seed_picked(seed_id: String) -> void:
	if _assign_plot >= 0:
		if not GameState.plant_apiary_plot(_assign_plot, seed_id):
			PickupPopup.spawn_text(self, "Need a seed", size * 0.5)
		_field.layout_hives()
		_field.refresh_assignment_chip()
	_close_seed_list()


func _on_plot_cleared() -> void:
	if _assign_plot >= 0:
		GameState.clear_apiary_plot(_assign_plot)
		_field.layout_hives()
		_field.refresh_assignment_chip()
	_close_seed_list()


func _before_upgrades_open() -> void:
	_close_seed_list()
	_field.dismiss_chip()


func _close_seed_list() -> void:
	if _seed_menu != null and _seed_menu.is_open():
		_seed_menu.set_open(false)


func _layout_scene() -> void:
	super._layout_scene()
	_layout_job_ui()


func _layout_job_ui() -> void:
	if _field == null or size.x <= 0.0:
		return
	_field.play_rect = job_play_rect()
	_field.layout_hives()
	place_upgrade_button()
	place_drop_up(_seed_menu)
