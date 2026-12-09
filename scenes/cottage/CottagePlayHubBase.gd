class_name CottagePlayHubBase
extends Control
## Shared forest play HUD for outdoor + indoor hubs. Chrome is mounted from
## ForestTopHud (the visual source of truth). Subclasses supply the map.

const MAP_OVERLAY_SCRIPT := preload("res://scenes/ui/ForestAreaMapOverlay.gd")
const JOYSTICK_SCRIPT: GDScript = preload("res://scripts/ui/TouchJoystick.gd")

var _gold_label: Label
var _profile_menu: PlayerProfileMenu
var _top_bar: MarginContainer
var _bottom_bar: MarginContainer
var _hotbar: Hotbar
var _home_menu: HomeMenuOverlay

var _play_map: Node2D
var _player: Node2D = null
var _joystick: CanvasLayer
var _forest_map_overlay: ForestAreaMapOverlay
var _fps_label: Label
var _busy := false
var _door_prompt: DoorPromptController
var _shown_gold := -1
var _away_popup: AwayReportPopup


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
		_configure_profile_menu()
	_setup_top_hud()
	_setup_forest_map_overlay()
	_setup_joystick()
	_setup_door_prompt()
	_hub_ready()
	resized.connect(_layout_scene)
	_layout_scene()
	if size.x <= 0.0 or size.y <= 0.0:
		call_deferred("_layout_scene")


func _process(delta: float) -> void:
	if _door_prompt != null:
		_door_prompt.poll()
	## Idle sales can change gold on any screen.
	if GameState.gold != _shown_gold:
		_refresh_player_labels()
	_maybe_show_away_report()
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


func _forest_area_id() -> String:
	return "home"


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


func _can_open_map() -> bool:
	if _profile_menu != null and _profile_menu.is_open():
		return false
	return true


func _map_overlay_player() -> Node2D:
	return _player


func _on_profile_updated_extra() -> void:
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


func _setup_forest_map_overlay() -> void:
	_forest_map_overlay = MAP_OVERLAY_SCRIPT.new() as ForestAreaMapOverlay
	_forest_map_overlay.name = "ForestAreaMapOverlay"
	add_child(_forest_map_overlay)


func _setup_door_prompt() -> void:
	_door_prompt = DoorPromptController.new() as DoorPromptController
	add_child(_door_prompt)
	_door_prompt.setup(
		self,
		func() -> Node2D: return _play_map,
		Callable(self, "_door_prompt_blocked"),
	)


func _door_prompt_blocked() -> bool:
	if _is_input_blocked():
		return true
	if _profile_menu != null and _profile_menu.is_open():
		return true
	if _forest_map_overlay != null and _forest_map_overlay.is_open():
		return true
	if _home_menu != null and _home_menu.is_open():
		return true
	return false


func _setup_joystick() -> void:
	_joystick = JOYSTICK_SCRIPT.new() as CanvasLayer
	_joystick.name = "VirtualJoystick"
	add_child(_joystick)
	if _player != null and _joystick.has_method("bind_player"):
		_joystick.call("bind_player", _player)
	_configure_joystick()


func _sync_joystick_input() -> void:
	if _joystick == null:
		return
	var blocked := _busy or _is_input_blocked()
	if _forest_map_overlay != null and _forest_map_overlay.is_open():
		blocked = true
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


func _maybe_show_away_report() -> void:
	if _away_popup != null or not GameState.has_away_report():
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


func _on_profile_updated() -> void:
	_refresh_player_labels()
	if _player != null and _player.has_method("refresh_appearance"):
		_player.refresh_appearance()
	_on_profile_updated_extra()


func _on_emote_requested(emote_id: String) -> void:
	if _player != null and _player.has_method("show_emote"):
		_player.call("show_emote", emote_id, 5.0)


func open_forest_map() -> void:
	if _forest_map_overlay == null:
		return
	if not _can_open_map():
		return
	_forest_map_overlay.toggle(_forest_area_id(), _map_overlay_player())


func _on_hotbar_button_pressed(id: StringName) -> void:
	if _home_menu == null:
		return
	if id == Hotbar.HOME_ID:
		_home_menu.toggle()
	elif _home_menu.has_list(id):
		if _home_menu.is_showing_list(id):
			_home_menu.close()
		else:
			_home_menu.open_list(id)
	else:
		_on_home_button_activated(id)


## A home menu / hotbar button that leads somewhere (not home or a list page).
func _on_home_button_activated(id: StringName) -> void:
	if id in [HomeButtonCatalog.CHARACTER, HomeButtonCatalog.SETTINGS, HomeButtonCatalog.EMOTES]:
		_home_menu.close()
		if _profile_menu == null:
			return
		match id:
			HomeButtonCatalog.CHARACTER:
				_profile_menu.open_character()
			HomeButtonCatalog.SETTINGS:
				_profile_menu.open_settings()
			HomeButtonCatalog.EMOTES:
				_profile_menu.open_emotes()
		return
	if id == HomeButtonCatalog.ADVENTURE:
		_home_menu.close()
		SceneManager.go_to_world_map()
		return
	var scene := ""
	match id:
		HomeButtonCatalog.FORAGING:
			scene = SceneManager.FORAGING_HUB
		HomeButtonCatalog.FARM:
			scene = SceneManager.FARM_HUB
		HomeButtonCatalog.PET_ADOPTION:
			scene = SceneManager.PET_SHOP_HUB
		HomeButtonCatalog.SHOP:
			scene = SceneManager.ITEM_SHOP_HUB
		HomeButtonCatalog.GO_HOME:
			scene = SceneManager.COTTAGE_HUB
	if scene.is_empty():
		return
	_home_menu.close()
	if scene != scene_file_path:
		SceneManager.go_to(scene)


func _on_home_zoom_changed(index: int) -> void:
	if _player != null and _player.has_method("set_camera_zoom_index"):
		_player.set_camera_zoom_index(index)


func _layout_scene() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	if _play_map != null and _play_map.has_method("fit_to_viewport"):
		_play_map.fit_to_viewport()


func get_bottom_bar() -> MarginContainer:
	return _bottom_bar
