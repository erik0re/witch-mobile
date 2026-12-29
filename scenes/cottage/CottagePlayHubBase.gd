class_name CottagePlayHubBase
extends Control
## Shared forest play HUD for outdoor + indoor hubs. Chrome is mounted from
## ForestTopHud (the visual source of truth). Subclasses supply the map.

const JOYSTICK_SCRIPT: GDScript = preload("res://scripts/ui/TouchJoystick.gd")
## Above the joystick pad (5) so the card's dismiss pad gets taps first.
const PET_CARD_LAYER := 9

var _gold_label: Label
var _profile_menu: PlayerProfileMenu
var _top_bar: MarginContainer
var _bottom_bar: MarginContainer
var _hotbar: Hotbar
var _home_menu: HomeMenuOverlay

var _play_map: Node2D
var _player: Node2D = null
var _joystick: CanvasLayer
var _fps_label: Label
var _busy := false
var _shown_gold := -1
var _away_popup: AwayReportPopup
var _catchup_label: Label
var _level_popup: Node
var _pet_card: PetInfoCard
## Pet whose Dress up opened the inventory list (null when not dressing up).
var _dress_up_pet: CottagePet
## Character or Settings was opened from the home menu, so Back returns there.
var _profile_from_menu := false
## Made when a tutorial is running on arrival or starts here; null otherwise.
var _tutorial: TutorialGuide


func _enter_tree() -> void:
	if _top_bar != null:
		return
	var chrome := ForestTopHud.mount(self, _background_color())
	_top_bar = chrome.get("top_bar") as MarginContainer
	_gold_label = chrome.get("gold_label") as Label
	_profile_menu = chrome.get("profile_menu") as PlayerProfileMenu
	_bottom_bar = chrome.get("bottom_bar") as MarginContainer
	_hotbar = chrome.get("hotbar") as Hotbar
	_home_menu = chrome.get("home_menu") as HomeMenuOverlay


func _ready() -> void:
	_play_map = get_node_or_null(_map_node_name()) as Node2D
	_player = _play_map.get_node_or_null("Player") if _play_map != null else null
	_refresh_player_labels()
	if _hotbar:
		_hotbar.button_pressed.connect(_on_hotbar_button_pressed)
	if _home_menu:
		_home_menu.button_pressed.connect(_on_home_button_activated)
	if _profile_menu:
		_profile_menu.profile_updated.connect(_on_profile_updated)
		_profile_menu.emote_requested.connect(_on_emote_requested)
		_profile_menu.home_zoom_changed.connect(_on_home_zoom_changed)
		_profile_menu.back_requested.connect(_on_profile_back_requested)
		_configure_profile_menu()
	_setup_top_hud()
	_setup_joystick()
	_setup_pet_card()
	_hub_ready()
	_setup_tutorial()
	## An unlock tutorial can start here (a renown level-up on this screen).
	GameState.tutorial_changed.connect(_setup_tutorial)
	if SceneManager.take_adventure_menu_request() and _home_menu != null:
		_home_menu.open_list(HomeButtonCatalog.ADVENTURE)
	resized.connect(_layout_scene)
	_layout_scene()
	if size.x <= 0.0 or size.y <= 0.0:
		call_deferred("_layout_scene")


func _process(delta: float) -> void:
	## Idle sales can change gold on any screen.
	if GameState.gold != _shown_gold:
		_on_gold_changed()
	_maybe_show_catchup_message()
	_maybe_show_away_report()
	_maybe_show_level_up()
	_hub_process(delta)
	_sync_joystick_input()
	if _show_fps_overlay() and _fps_label != null:
		var chip := _fps_label.get_parent() as Control
		if chip != null and chip.visible != GameState.show_fps:
			chip.visible = GameState.show_fps
		if GameState.show_fps:
			_fps_label.text = "FPS %d" % Engine.get_frames_per_second()


## --- Virtual hooks --------------------------------------------------------------


func _map_node_name() -> String:
	return ""


func _background_color() -> Color:
	return ForestTopHud.FOREST_BG


func _show_fps_overlay() -> bool:
	return true


func _configure_profile_menu() -> void:
	pass


func _configure_joystick() -> void:
	pass


func _hub_ready() -> void:
	pass


func _hub_process(_delta: float) -> void:
	pass


func _is_input_blocked() -> bool:
	return false


func _on_profile_updated_extra() -> void:
	pass


## Home-menu place this hub is, for the tutorial (Tutorial.PLACES).
func _tutorial_place() -> StringName:
	return &""


## Hand the tutorial guide this screen's own parts before it starts.
func _configure_tutorial(_guide: TutorialGuide) -> void:
	pass


## What the tutorial should point at for `step` while the player is in this
## hub's place (see TutorialGuide._wanted_targets for the entry format).
func _tutorial_targets(_step: String) -> Array:
	return []


## Each frame while no tutorial popup is up: move `step` on when its job is
## done here. `step` is "" once the tutorial is over.
func _tutorial_poll(_step: String) -> void:
	pass


## Owned pet nodes that can be tapped for their card. Default: the map's
## CottagePets plus any pets sitting on décor stumps.
func _owned_pet_nodes() -> Array[CottagePet]:
	var out: Array[CottagePet] = []
	if _play_map == null:
		return out
	var roots: Array[Node] = []
	var pets_root := _play_map.get_node_or_null("CottagePets")
	if pets_root != null:
		roots.append(pets_root)
	var manager := _play_map.get_node_or_null("DecorManager")
	if manager != null and manager.has_method("get_stumps"):
		for stump_v in manager.call("get_stumps"):
			var stump := stump_v as Node
			if stump != null and stump.has_method("get_pet_slot"):
				var slot := stump.call("get_pet_slot") as Node
				if slot != null:
					roots.append(slot)
	for root in roots:
		for child in root.get_children():
			var pet := child as CottagePet
			if pet != null and _is_owned_pet(pet):
				out.append(pet)
	return out


## Job screens show a Swap button on the card.
func _pet_card_allows_swap() -> bool:
	return false


func _on_pet_swap_requested(_pet: CottagePet) -> void:
	pass


## --- Shared chrome --------------------------------------------------------------


func _setup_top_hud() -> void:
	var hud := ForestTopHud.setup(
		_top_bar,
		_gold_label,
		[],
		{"show_fps": _show_fps_overlay(), "fps_label": _fps_label},
	)
	_fps_label = hud.get("fps_label", null) as Label


func _setup_tutorial() -> void:
	if Tutorial.current().is_empty() or _tutorial != null:
		return
	_tutorial = TutorialGuide.new()
	var guide := _tutorial
	guide.name = "TutorialGuide"
	guide.hub = self
	guide.place = _tutorial_place()
	guide.hotbar = _hotbar
	guide.home_menu = _home_menu
	guide.top_bar = _top_bar
	guide.blocked = func() -> bool: return _away_popup != null or _level_popup != null
	_configure_tutorial(guide)
	add_child(guide)


func _setup_joystick() -> void:
	_joystick = JOYSTICK_SCRIPT.new() as CanvasLayer
	_joystick.name = "VirtualJoystick"
	add_child(_joystick)
	if _player != null and _joystick.has_method("bind_player"):
		_joystick.call("bind_player", _player)
	_configure_joystick()


## --- Pet card ---------------------------------------------------------------------


func _setup_pet_card() -> void:
	var layer := CanvasLayer.new()
	layer.name = "PetCardLayer"
	layer.layer = PET_CARD_LAYER
	add_child(layer)
	_pet_card = PetInfoCard.new()
	_pet_card.name = "PetInfoCard"
	_pet_card.pixel_scale = ForestTopHud.HOTBAR_SCALE
	_pet_card.allow_swap = _pet_card_allows_swap()
	_pet_card.find_pet = Callable(self, "_owned_pet_at_screen")
	_pet_card.top_limit = func() -> float:
		return _top_bar.get_global_rect().end.y if _top_bar != null else 0.0
	layer.add_child(_pet_card)
	_pet_card.dress_up_requested.connect(_on_pet_dress_up_requested)
	_pet_card.take_off_requested.connect(_on_pet_take_off_requested)
	_pet_card.swap_requested.connect(_on_pet_swap_requested)
	if _home_menu != null:
		_home_menu.list_cell_tapped.connect(_on_home_list_cell_tapped)
		_home_menu.closed.connect(_on_dress_up_menu_closed)


func _is_owned_pet(pet: CottagePet) -> bool:
	return pet != null and not pet.pet_uid.is_empty() and not GameState.get_pet_by_uid(pet.pet_uid).is_empty()


func _owned_pet_at_screen(screen_pos: Vector2) -> CottagePet:
	var best: CottagePet = null
	var best_d := INF
	for pet in _owned_pet_nodes():
		if not pet.is_visible_in_tree() or not pet.contains_screen_point(screen_pos):
			continue
		var feet := pet.get_global_transform_with_canvas() * Vector2.ZERO
		var d := feet.distance_squared_to(screen_pos)
		if d < best_d:
			best_d = d
			best = pet
	return best


func show_pet_card(pet: CottagePet) -> void:
	if _pet_card != null and _is_owned_pet(pet):
		_pet_card.show_for(pet)


## Joystick press filter: a tapped pet shows the heart-eyes emote.
func try_show_pet_card_at(screen_pos: Vector2) -> bool:
	if _home_menu != null and _home_menu.is_open():
		return false
	if _profile_menu != null and _profile_menu.is_open():
		return false
	var pet := _owned_pet_at_screen(screen_pos)
	if pet == null:
		return false
	pet.show_emote(EmoteCatalog.EMOTE_HEART)
	return true


func _on_pet_dress_up_requested(pet: CottagePet) -> void:
	if _home_menu == null:
		return
	_pet_card.close()
	_dress_up_pet = pet
	_home_menu.open_list(HomeButtonCatalog.INVENTORY, true)


func _on_home_list_cell_tapped(list_id: StringName, key: String) -> void:
	if list_id != HomeButtonCatalog.INVENTORY:
		return
	if _dress_up_pet != null:
		_dress_up_with(key)
	else:
		_on_inventory_item_tapped(key)


## An Inventory list item was tapped while not dressing up a pet.
func _on_inventory_item_tapped(_item_id: String) -> void:
	pass


func _dress_up_with(item_id: String) -> void:
	var pet := _dress_up_pet
	_dress_up_pet = null
	if is_instance_valid(pet) and GameState.try_equip_pet_hat(pet.pet_uid, item_id):
		pet.set_hat(GameState.get_pet_hat(pet.pet_uid))
	_home_menu.close()
	_reopen_pet_card(pet)


## Closing the inventory without choosing goes back to the card.
func _on_dress_up_menu_closed() -> void:
	if _dress_up_pet == null:
		return
	var pet := _dress_up_pet
	_dress_up_pet = null
	_reopen_pet_card(pet)


func _reopen_pet_card(pet: CottagePet) -> void:
	if is_instance_valid(pet):
		show_pet_card(pet)


func _on_pet_take_off_requested(pet: CottagePet) -> void:
	if GameState.try_unequip_pet_hat(pet.pet_uid):
		pet.set_hat("")
	_pet_card.refresh()


func _sync_joystick_input() -> void:
	if _joystick == null:
		return
	var blocked := _busy or _is_input_blocked()
	if _profile_menu != null and _profile_menu.is_open():
		blocked = true
	if _home_menu != null and _home_menu.is_open():
		blocked = true
	if _joystick.has_method("set_input_enabled"):
		_joystick.call("set_input_enabled", not blocked)


func await_initial_load() -> void:
	if _play_map != null and _play_map.has_method("await_initial_load"):
		await _play_map.await_initial_load()


func _refresh_player_labels() -> void:
	_shown_gold = GameState.gold
	if _gold_label != null:
		ForestTopHud.format_gold_amount(_gold_label)


## Spending ticks the counter down with a "-amount" popup; earning just jumps.
func _on_gold_changed() -> void:
	var before := _shown_gold
	_shown_gold = GameState.gold
	if before < 0 or _shown_gold > before:
		ForestTopHud.format_gold_amount(_gold_label)
	else:
		ForestTopHud.show_gold_spent(_gold_label, before, _shown_gold)


func _maybe_show_catchup_message() -> void:
	var show := GameState.catchup_show_message()
	if not show:
		if _catchup_label != null:
			_catchup_label.visible = false
		return
	if _catchup_label == null:
		_catchup_label = Label.new()
		_catchup_label.name = "CatchupMessage"
		_catchup_label.text = "Catching up..."
		_catchup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_catchup_label.add_theme_font_size_override("font_size", 22)
		_catchup_label.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
		_catchup_label.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.05, 1.0))
		_catchup_label.add_theme_constant_override("outline_size", 6)
		_catchup_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_catchup_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_catchup_label.offset_top = 96.0
		_catchup_label.offset_bottom = 132.0
		_catchup_label.offset_left = -140.0
		_catchup_label.offset_right = 140.0
		add_child(_catchup_label)
	_catchup_label.visible = true


func _maybe_show_away_report() -> void:
	if _away_popup != null or not GameState.has_away_report():
		return
	## A mini game keeps playing; the popup waits until that scene is left.
	if get_tree().root.find_child("MiniGamePlayHud", true, false) != null:
		return
	_away_popup = AwayReportPopup.new()
	_away_popup.setup(GameState.away_report)
	_away_popup.closed.connect(_on_away_report_closed)
	add_child(_away_popup)


func _on_away_report_closed() -> void:
	_away_popup = null
	GameState.clear_away_report()
	GameState.save()
	_refresh_player_labels()


func _maybe_show_level_up() -> void:
	if _level_popup != null or _away_popup != null or GameState.has_away_report():
		return
	var next := GameState.pending_level_up()
	if next.is_empty():
		return
	if str(next.get("kind", "")) == "pet":
		var pet_popup := PetLevelUpPopup.new()
		pet_popup.setup(next)
		_level_popup = pet_popup
	else:
		var renown_popup := RenownLevelUpPopup.new()
		renown_popup.setup(int(next.get("level", 1)))
		_level_popup = renown_popup
	_level_popup.connect("closed", _on_level_up_closed)
	add_child(_level_popup)


func _on_level_up_closed() -> void:
	_level_popup = null
	GameState.dismiss_level_up()


func _on_profile_updated() -> void:
	_refresh_player_labels()
	if _player != null and _player.has_method("refresh_appearance"):
		_player.refresh_appearance()
	_on_profile_updated_extra()


func _on_emote_requested(emote_id: String) -> void:
	if _player != null and _player.has_method("show_emote"):
		_player.call("show_emote", emote_id, 5.0)


func _on_hotbar_button_pressed(id: StringName) -> void:
	if _home_menu == null:
		return
	if id == Hotbar.HOME_ID:
		_home_menu.toggle()
	elif _home_menu.has_list(id):
		if RenownUnlocks.place_level(id) > GameState.get_renown_level():
			return
		if _home_menu.is_showing_list(id):
			_home_menu.close()
		else:
			_home_menu.open_list(id, true)
	else:
		_on_home_button_activated(id)


## A home menu / hotbar button that leads somewhere (not home or a list page).
func _on_home_button_activated(id: StringName) -> void:
	if id in [HomeButtonCatalog.CHARACTER, HomeButtonCatalog.SETTINGS]:
		_profile_from_menu = _home_menu.is_showing_menu()
		_home_menu.close()
		if _profile_menu == null:
			return
		match id:
			HomeButtonCatalog.CHARACTER:
				_profile_menu.open_character()
			HomeButtonCatalog.SETTINGS:
				_profile_menu.open_settings()
		return
	var scene := HomeButtonCatalog.scene_for(id)
	if scene.is_empty():
		return
	var need := RenownUnlocks.place_level(id)
	if need > GameState.get_renown_level():
		return
	_home_menu.close()
	if scene != scene_file_path:
		SceneManager.go_to(scene)


func _on_profile_back_requested() -> void:
	if _profile_menu.logs_open():
		_profile_menu.open_settings()
		return
	_profile_menu.close_menu()
	if _profile_from_menu and _home_menu != null:
		_home_menu.open()
	_profile_from_menu = false


func _on_home_zoom_changed(index: int) -> void:
	if _player != null and _player.has_method("set_camera_zoom_index"):
		_player.set_camera_zoom_index(index)


func _layout_scene() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	if _play_map != null and _play_map.has_method("fit_to_viewport"):
		_play_map.fit_to_viewport()


