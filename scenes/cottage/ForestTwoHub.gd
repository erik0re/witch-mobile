extends Control

const DIALOGUE_OVERLAY_SCRIPT := preload("res://scenes/ui/CottageDialogueOverlay.gd")
const MAP_OVERLAY_SCRIPT := preload("res://scenes/ui/ForestAreaMapOverlay.gd")
const JOYSTICK_SCRIPT: GDScript = preload("res://scripts/ui/TouchJoystick.gd")
## Flip to false (or delete the FPS block) when done performance-testing chunk streaming.
const SHOW_FPS_OVERLAY := true

@onready var _adventure_button: Button = %AdventureButton
@onready var _gold_label: Label = %GoldLabel
@onready var _welcome_label: Label = %WelcomeLabel
@onready var _camera_button: Button = %CameraButton
@onready var _profile_button: Button = %ProfileButton
@onready var _map_button: Button = %MapButton
@onready var _profile_menu: PlayerProfileMenu = %PlayerProfileMenu
@onready var _forest_map: Node2D = $ForestTwo
@onready var _bottom_bar: MarginContainer = $UICanvas/BottomBar

var _player: CottagePlayer = null
var _dialogue: CanvasLayer
var _talk_button: Button
var _busy := false
var _flow_step := ""
var _pending_pet_type := ""
var _pending_trade_uid := ""
var _mode := "" ## "adopt" | "trade"
var _fps_label: Label
var _forest_map_overlay: ForestAreaMapOverlay
var _joystick: CanvasLayer
var _pending_decor_item := ""
var _ash_npc: Node2D = null


func _ready() -> void:
	_refresh_player_labels()
	MiniGameTheme.style_wood_button(_adventure_button, MiniGameTheme.map_palette())
	_adventure_button.pressed.connect(func() -> void: SceneManager.go_to_world_map())
	_player = _forest_map.get_node_or_null("Player") as CottagePlayer
	var wood := MiniGameTheme.map_palette()
	if _camera_button:
		MiniGameTheme.style_wood_button(_camera_button, wood)
		_camera_button.pressed.connect(_on_camera_button_pressed)
	if _profile_button:
		MiniGameTheme.style_wood_button(_profile_button, wood)
		_profile_button.pressed.connect(_on_profile_button_pressed)
	if _map_button:
		MiniGameTheme.style_wood_button(_map_button, wood)
		_map_button.pressed.connect(_on_map_button_pressed)
	if _profile_menu:
		_profile_menu.profile_updated.connect(_on_profile_updated)
		_profile_menu.place_item_requested.connect(_on_place_item_requested)
		_profile_menu.decorate_item_requested.connect(_on_decorate_item_requested)
		_profile_menu.decorate_mode_closed.connect(_on_decorate_mode_closed)
		_profile_menu.emote_requested.connect(_on_emote_requested)
	_setup_dialogue()
	_setup_talk_button()
	_setup_fps_overlay()
	_setup_clock_label()
	_setup_forest_map_overlay()
	_setup_joystick()
	call_deferred("_connect_decor_manager")
	call_deferred("_update_camera_button_label")
	resized.connect(_layout_scene)
	_layout_scene()
	if size.x <= 0.0 or size.y <= 0.0:
		call_deferred("_layout_scene")


func _connect_decor_manager() -> void:
	var manager := _get_decor_manager()
	if manager == null:
		return
	if not manager.inventory_should_open.is_connected(_on_decor_inventory_open):
		manager.inventory_should_open.connect(_on_decor_inventory_open)
	if not manager.gold_or_bag_changed.is_connected(_refresh_player_labels):
		manager.gold_or_bag_changed.connect(_refresh_player_labels)
	if not manager.placement_started.is_connected(_on_decor_placement_started):
		manager.placement_started.connect(_on_decor_placement_started)
	if not manager.placement_finished.is_connected(_on_decor_placement_finished):
		manager.placement_finished.connect(_on_decor_placement_finished)


func _get_decor_manager() -> ForestDecorManager:
	if _forest_map != null and _forest_map.has_method("get_decor_manager"):
		return _forest_map.get_decor_manager() as ForestDecorManager
	return _forest_map.get_node_or_null("DecorManager") as ForestDecorManager if _forest_map != null else null


func _setup_joystick() -> void:
	_joystick = JOYSTICK_SCRIPT.new() as CanvasLayer
	_joystick.name = "VirtualJoystick"
	add_child(_joystick)
	if _player != null and _joystick.has_method("bind_player"):
		_joystick.call("bind_player", _player)
	if _joystick.has_method("set_press_filter"):
		_joystick.call("set_press_filter", Callable(self, "try_talk_at_screen"))


func _setup_clock_label() -> void:
	var top_bar := get_node_or_null("TopControlsCanvas/TopBar/TopBarRow") as HBoxContainer
	## Sit after the FPS label when that overlay is enabled.
	var insert_at := 1 if SHOW_FPS_OVERLAY and _fps_label != null else 0
	ForestHudClock.attach(top_bar, insert_at)


func _setup_forest_map_overlay() -> void:
	_forest_map_overlay = MAP_OVERLAY_SCRIPT.new() as ForestAreaMapOverlay
	_forest_map_overlay.name = "ForestAreaMapOverlay"
	add_child(_forest_map_overlay)


func _on_map_button_pressed() -> void:
	if _forest_map_overlay == null:
		return
	if _dialogue != null and _dialogue.has_method("is_open") and _dialogue.is_open():
		return
	_forest_map_overlay.toggle("two", _player)


func await_initial_load() -> void:
	if _forest_map != null and _forest_map.has_method("await_initial_load"):
		await _forest_map.await_initial_load()


func _process(_delta: float) -> void:
	_update_talk_button()
	_update_npc_talk_prompts()
	_sync_joystick_input()
	if SHOW_FPS_OVERLAY and _fps_label != null:
		_fps_label.text = "FPS %d" % Engine.get_frames_per_second()


func _sync_joystick_input() -> void:
	if _joystick == null:
		return
	var blocked := _busy
	if _dialogue != null and _dialogue.has_method("is_open") and _dialogue.is_open():
		blocked = true
	if _forest_map_overlay != null and _forest_map_overlay.is_open():
		blocked = true
	if _profile_menu != null and _profile_menu.is_open():
		blocked = true
	var decor := _get_decor_manager()
	if decor != null and decor.is_busy():
		blocked = true
	if _joystick.has_method("set_input_enabled"):
		_joystick.call("set_input_enabled", not blocked)


func _setup_fps_overlay() -> void:
	if not SHOW_FPS_OVERLAY:
		return
	var top_bar := get_node_or_null("TopControlsCanvas/TopBar/TopBarRow") as HBoxContainer
	if top_bar == null:
		return
	_fps_label = Label.new()
	_fps_label.name = "FpsLabel"
	_fps_label.text = "FPS --"
	_fps_label.add_theme_font_size_override("font_size", 16)
	_fps_label.add_theme_color_override("font_color", Color(0.92, 0.96, 0.88, 1.0))
	_fps_label.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.05, 0.85))
	_fps_label.add_theme_constant_override("outline_size", 3)
	_fps_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_bar.add_child(_fps_label)
	top_bar.move_child(_fps_label, 0)


func _unhandled_input(event: InputEvent) -> void:
	if _busy or (_dialogue != null and _dialogue.is_open()):
		return
	if event.is_action_pressed("ui_accept"):
		if _try_interact():
			get_viewport().set_input_as_handled()


func _refresh_player_labels() -> void:
	_welcome_label.text = "Welcome home, %s!" % GameState.player_name
	_gold_label.text = "Gold: %d" % GameState.gold


func _on_profile_updated() -> void:
	_refresh_player_labels()
	if _player:
		_player.refresh_appearance()
	if _forest_map.has_method("refresh_pet_from_save"):
		_forest_map.refresh_pet_from_save()


func _on_emote_requested(emote_id: String) -> void:
	if _player != null and _player.has_method("show_emote"):
		_player.call("show_emote", emote_id, 5.0)


func _on_profile_button_pressed() -> void:
	if _forest_map_overlay != null and _forest_map_overlay.is_open():
		_forest_map_overlay.close()
	if _profile_menu:
		_profile_menu.toggle()


func _on_camera_button_pressed() -> void:
	if _player:
		_player.cycle_camera_zoom()
	_update_camera_button_label()


func _update_camera_button_label() -> void:
	if _camera_button == null or _player == null:
		return
	_camera_button.text = _player.get_camera_zoom_label()


func _layout_scene() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	if _forest_map.has_method("fit_to_viewport"):
		_forest_map.fit_to_viewport()


func _setup_dialogue() -> void:
	_dialogue = DIALOGUE_OVERLAY_SCRIPT.new()
	_dialogue.name = "CottageDialogueOverlay"
	add_child(_dialogue)
	_dialogue.choice_made.connect(_on_dialogue_choice)
	_dialogue.closed.connect(_on_dialogue_closed)


func _setup_talk_button() -> void:
	var palette := ProfileMenuTheme.palette()
	_talk_button = Button.new()
	_talk_button.name = "TalkButton"
	_talk_button.text = "Talk"
	_talk_button.custom_minimum_size = Vector2(120, 48)
	_talk_button.visible = false
	MiniGameTheme.style_button(_talk_button, palette, palette.gold.darkened(0.05))
	_talk_button.pressed.connect(_on_talk_pressed)
	_bottom_bar.get_child(0).add_child(_talk_button)
	_bottom_bar.get_child(0).move_child(_talk_button, 0)


func _update_talk_button() -> void:
	## People use speech-bubble taps; keep the bar button for signs / pets only.
	if _talk_button == null or _busy or (_dialogue != null and _dialogue.is_open()):
		if _talk_button:
			_talk_button.visible = false
		return
	if _is_near_plot_sign():
		_talk_button.text = "Read"
		_talk_button.visible = true
	elif _is_near_pet():
		_talk_button.text = "Pet"
		_talk_button.visible = true
	else:
		_talk_button.visible = false


func _update_npc_talk_prompts() -> void:
	var dialogue_open := false
	if _dialogue != null and _dialogue.has_method("is_open"):
		dialogue_open = bool(_dialogue.is_open())
	var prompts_on: bool = not _busy and not dialogue_open
	if _forest_map_overlay != null and _forest_map_overlay.is_open():
		prompts_on = false
	if _profile_menu != null and _profile_menu.is_open():
		prompts_on = false
	var npcs := _talkable_npcs()
	for npc in npcs:
		if npc == null or not is_instance_valid(npc):
			continue
		var show_prompt: bool = prompts_on and _player != null and _is_npc_in_talk_range(npc)
		if npc.has_method("set_talk_prompt_visible"):
			npc.call("set_talk_prompt_visible", show_prompt)


func _talkable_npcs() -> Array[Node2D]:
	if _forest_map != null and _forest_map.has_method("get_talkable_npcs"):
		return _forest_map.get_talkable_npcs() as Array[Node2D]
	var out: Array[Node2D] = []
	if _forest_map != null and _forest_map.has_method("get_pet_seller"):
		var seller := _forest_map.get_pet_seller() as Node2D
		if seller != null:
			out.append(seller)
	return out


func _is_npc_in_talk_range(npc: Node2D) -> bool:
	if _player == null or npc == null:
		return false
	var radius := 40.0
	if _forest_map != null and "interact_radius_px" in _forest_map:
		radius = float(_forest_map.get("interact_radius_px"))
	return _player.position.distance_to(npc.position) <= radius


func try_talk_at_screen(screen_pos: Vector2) -> bool:
	## Called from the touch joystick pad before a stick press begins.
	if _busy or (_dialogue != null and _dialogue.is_open()):
		return false
	if _forest_map_overlay != null and _forest_map_overlay.is_open():
		return false
	if _profile_menu != null and _profile_menu.is_open():
		return false
	var decor := _get_decor_manager()
	if decor != null and decor.try_tap_at_screen(screen_pos):
		return true
	var world := _screen_to_world(screen_pos)
	var hit := _npc_at_world_point(world)
	if hit == null:
		return false
	_start_talk_with(hit)
	return true


func _screen_to_world(screen_pos: Vector2) -> Vector2:
	var xform := get_viewport().get_canvas_transform()
	return xform.affine_inverse() * screen_pos


func _npc_at_world_point(world: Vector2) -> Node2D:
	## Prefer the topmost / closest matching prompt+body hit among in-range NPCs.
	var best: Node2D = null
	var best_d := INF
	for npc in _talkable_npcs():
		if npc == null or not is_instance_valid(npc):
			continue
		if not _is_npc_in_talk_range(npc):
			continue
		var rect := Rect2()
		if npc.has_method("talk_hit_rect_global"):
			rect = npc.call("talk_hit_rect_global") as Rect2
		else:
			rect = Rect2(npc.global_position + Vector2(-9, -30), Vector2(18, 34))
		if not rect.has_point(world):
			continue
		var d := _player.position.distance_to(npc.position) if _player != null else 0.0
		if d < best_d:
			best_d = d
			best = npc
	return best


func _on_talk_pressed() -> void:
	_try_interact()


func _try_interact() -> bool:
	if _busy or (_dialogue != null and _dialogue.is_open()):
		return false
	var decor := _get_decor_manager()
	if decor != null and decor.is_busy():
		return false
	if _is_near_plot_sign():
		_start_plot_sign_read()
		return true
	if _is_near_seller():
		_start_seller_flow()
		return true
	if _is_near_decor_seller():
		_start_ash_shop_flow(_get_nearest_decor_seller())
		return true
	if _is_near_forest_npc():
		_start_forest_npc_hi()
		return true
	if _is_near_pet():
		_start_pet_meep()
		return true
	return false


func _start_talk_with(npc: Node2D) -> void:
	if npc == null:
		return
	var seller := _get_pet_seller()
	if seller != null and npc == seller:
		_start_seller_flow()
		return
	if _is_decor_seller(npc):
		_start_ash_shop_flow(npc)
		return
	_start_forest_npc_hi(npc)


func _is_near_seller() -> bool:
	return _forest_map.has_method("is_near_seller") and bool(_forest_map.is_near_seller(_player))


func _is_near_forest_npc() -> bool:
	return _forest_map.has_method("is_near_forest_npc") and bool(_forest_map.is_near_forest_npc(_player))


func _is_near_pet() -> bool:
	return _forest_map.has_method("is_near_pet") and bool(_forest_map.is_near_pet(_player))


func _is_near_plot_sign() -> bool:
	return _forest_map.has_method("is_near_plot_sign") and bool(_forest_map.is_near_plot_sign(_player))


func _start_plot_sign_read() -> void:
	_busy = true
	_set_player_locked(true)
	_flow_step = "plot_sign"
	var info: Dictionary = {}
	if _forest_map.has_method("get_near_plot_sign_info"):
		info = _forest_map.get_near_plot_sign_info(_player) as Dictionary
	var title := str(info.get("title", "Home"))
	var body := str(info.get("body", "Nobody lives here."))
	_dialogue.show_line(title, body, null)


func _set_player_locked(locked: bool) -> void:
	if _player:
		_player.set_movement_enabled(not locked)
	if _bottom_bar:
		_bottom_bar.visible = not locked
	if _talk_button:
		_talk_button.visible = false
	if locked:
		_update_npc_talk_prompts()
	if _forest_map != null and _forest_map.has_method("set_npc_wander_enabled"):
		_forest_map.set_npc_wander_enabled(not locked)


func _get_pet_seller() -> Node2D:
	if _forest_map != null and _forest_map.has_method("get_pet_seller"):
		return _forest_map.get_pet_seller() as Node2D
	return null


func _get_forest_npc() -> Node2D:
	if _forest_map != null and _forest_map.has_method("get_nearest_forest_npc"):
		return _forest_map.get_nearest_forest_npc(_player) as Node2D
	if _forest_map != null and _forest_map.has_method("get_forest_npc"):
		return _forest_map.get_forest_npc() as Node2D
	return null


func _seller_portrait() -> Texture2D:
	var seller: Node2D = _get_pet_seller()
	if seller != null and seller.has_method("get_portrait_texture"):
		return seller.get_portrait_texture() as Texture2D
	return null


func _seller_name() -> String:
	var seller: Node2D = _get_pet_seller()
	if seller != null and seller.has_method("get_speaker_name"):
		return str(seller.get_speaker_name())
	return "Pet Keeper"


func _start_seller_flow() -> void:
	_busy = true
	_set_player_locked(true)
	_pending_pet_type = ""
	_pending_trade_uid = ""
	_mode = ""
	_flow_step = "seller_menu"
	var choices: Array[Dictionary] = []
	if GameState.can_adopt_more():
		var price := GameState.next_adopt_price()
		choices.append({
			"id": "adopt",
			"label": "Adopt (%dg)" % price,
		})
	if GameState.has_pet():
		choices.append({
			"id": "trade",
			"label": "Trade (%dg)" % PetCatalog.TRADE_FEE,
		})
	choices.append({"id": "bye", "label": "Never mind"})
	var count := GameState.pet_count()
	var prompt := "Looking for a companion? You have %d/%d pets." % [count, PetCatalog.MAX_OWNED_PETS]
	_dialogue.show_choices(_seller_name(), prompt, choices, _seller_portrait())


func _start_pet_meep() -> void:
	_busy = true
	_set_player_locked(true)
	_flow_step = "pet_meep"
	var pet: Node2D = null
	if _forest_map.has_method("get_nearest_pet"):
		pet = _forest_map.get_nearest_pet(_player) as Node2D
	var shown_name := "Pet"
	var icon: Texture2D = null
	var pet_type := ""
	if pet != null:
		if "pet_name" in pet and str(pet.get("pet_name")).strip_edges() != "":
			shown_name = str(pet.get("pet_name"))
		if "pet_id" in pet:
			pet_type = str(pet.get("pet_id"))
	if PetCatalog.is_valid(pet_type):
		if shown_name == "Pet":
			shown_name = PetCatalog.display_name(pet_type)
		icon = PetCatalog.icon_texture(pet_type, 48)
	_dialogue.show_line(shown_name, "meep!", icon)


func _start_forest_npc_hi(npc: Node2D = null) -> void:
	_busy = true
	_set_player_locked(true)
	_flow_step = "forest_npc_hi"
	if npc == null:
		npc = _get_forest_npc()
	var speaker := "NPC"
	var line := "Hi!"
	var portrait: Texture2D = null
	if npc != null:
		if npc.has_method("get_speaker_name"):
			speaker = str(npc.get_speaker_name())
		if npc.has_method("get_talk_line"):
			line = str(npc.get_talk_line())
		if npc.has_method("get_portrait_texture"):
			portrait = npc.get_portrait_texture() as Texture2D
	_dialogue.show_line(speaker, line, portrait)


func _on_dialogue_choice(choice_id: String) -> void:
	match _flow_step:
		"seller_menu":
			_on_seller_menu(choice_id)
		"ash_menu":
			_on_ash_menu(choice_id)
		"ash_shop":
			_on_ash_shop_pick(choice_id)
		"pick_type":
			_on_pick_type(choice_id)
		"pick_trade_pet":
			_on_pick_trade_pet(choice_id)
		"name_pet":
			if choice_id.begins_with("name:"):
				_finish_with_name(choice_id.substr(5))
			else:
				_end_dialogue()
		"here_you_go", "need_gold", "pet_meep", "forest_npc_hi", "plot_sign", "ash_bought":
			if choice_id == "continue":
				_end_dialogue()
		_:
			_end_dialogue()


func _on_seller_menu(choice_id: String) -> void:
	match choice_id:
		"adopt":
			var price := GameState.next_adopt_price()
			if price < 0:
				_end_dialogue()
				return
			if GameState.gold < price:
				_flow_step = "need_gold"
				_dialogue.show_line(
					_seller_name(),
					"That one's %d gold. You only have %d." % [price, GameState.gold],
					_seller_portrait()
				)
				return
			_mode = "adopt"
			_show_type_picker("Which pet would you like? (%dg)" % price)
		"trade":
			if GameState.gold < PetCatalog.TRADE_FEE:
				_flow_step = "need_gold"
				_dialogue.show_line(
					_seller_name(),
					"Trading costs %d gold. You only have %d." % [PetCatalog.TRADE_FEE, GameState.gold],
					_seller_portrait()
				)
				return
			_mode = "trade"
			_show_owned_pet_picker()
		_:
			_end_dialogue()


func _show_type_picker(prompt: String) -> void:
	_flow_step = "pick_type"
	var choices: Array[Dictionary] = []
	for pet_type in PetCatalog.ALL_PETS:
		choices.append({
			"id": pet_type,
			"label": PetCatalog.display_name(pet_type),
			"icon": PetCatalog.icon_texture(pet_type, 28),
		})
	_dialogue.show_choices(_seller_name(), prompt, choices, _seller_portrait())


func _show_owned_pet_picker() -> void:
	_flow_step = "pick_trade_pet"
	var choices: Array[Dictionary] = []
	for entry in GameState.get_owned_pets():
		var pet_type := str(entry.get("type", ""))
		choices.append({
			"id": str(entry.get("uid", "")),
			"label": str(entry.get("name", PetCatalog.display_name(pet_type))),
			"icon": PetCatalog.icon_texture(pet_type, 28),
		})
	_dialogue.show_choices(
		_seller_name(),
		"Which pet will you trade away? (%dg fee)" % PetCatalog.TRADE_FEE,
		choices,
		_seller_portrait()
	)


func _on_pick_trade_pet(choice_id: String) -> void:
	var pet := GameState.get_pet_by_uid(choice_id)
	if pet.is_empty():
		_end_dialogue()
		return
	_pending_trade_uid = choice_id
	_show_type_picker("Trade for which pet?")


func _on_pick_type(choice_id: String) -> void:
	if not PetCatalog.is_valid(choice_id):
		_end_dialogue()
		return
	_pending_pet_type = choice_id
	_flow_step = "name_pet"
	_dialogue.show_name_prompt(
		_seller_name(),
		"What will you name your %s?" % PetCatalog.display_name(choice_id),
		PetCatalog.display_name(choice_id),
		_seller_portrait()
	)


func _finish_with_name(pet_name: String) -> void:
	var ok := false
	if _mode == "adopt":
		if _forest_map.has_method("adopt_pet"):
			ok = bool(_forest_map.adopt_pet(_pending_pet_type, pet_name))
		else:
			ok = GameState.adopt_pet(_pending_pet_type, pet_name)
	elif _mode == "trade":
		if _forest_map.has_method("trade_pet"):
			ok = bool(_forest_map.trade_pet(_pending_trade_uid, _pending_pet_type, pet_name))
		else:
			ok = GameState.trade_pet(_pending_trade_uid, _pending_pet_type, pet_name)
	_refresh_player_labels()
	_flow_step = "here_you_go"
	if ok:
		_dialogue.show_line(_seller_name(), "Here you go, %s!" % pet_name, _seller_portrait())
	else:
		_dialogue.show_line(_seller_name(), "Hmm… that didn't work out.", _seller_portrait())


func _end_dialogue() -> void:
	_clear_dialogue_state()
	if _dialogue != null and _dialogue.is_open():
		_dialogue.close()


func _on_dialogue_closed() -> void:
	## Backdrop tap / close() — always unlock player even if flow never called _end_dialogue.
	_clear_dialogue_state()


func _clear_dialogue_state() -> void:
	_flow_step = ""
	_mode = ""
	_pending_pet_type = ""
	_pending_trade_uid = ""
	_pending_decor_item = ""
	_ash_npc = null
	_busy = false
	_update_npc_talk_prompts()
	_set_player_locked(false)
	_refresh_player_labels()


func _is_decor_seller(npc: Node2D) -> bool:
	return npc != null and npc.has_meta("decor_seller") and bool(npc.get_meta("decor_seller"))


func _is_near_decor_seller() -> bool:
	return _get_nearest_decor_seller() != null


func _get_nearest_decor_seller() -> Node2D:
	if _player == null or _forest_map == null:
		return null
	var best: Node2D = null
	var best_d := 40.0
	if _forest_map.get("interact_radius_px") != null:
		best_d = float(_forest_map.get("interact_radius_px"))
	for npc_v in _talkable_npcs():
		var npc := npc_v as Node2D
		if not _is_decor_seller(npc):
			continue
		var d := _player.global_position.distance_to(npc.global_position)
		if d <= best_d:
			best_d = d
			best = npc
	return best


func _ash_name(npc: Node2D = null) -> String:
	var n := npc if npc != null else _ash_npc
	if n != null and n.has_method("get_speaker_name"):
		return str(n.get_speaker_name())
	return "Ash"


func _ash_portrait(npc: Node2D = null) -> Texture2D:
	var n := npc if npc != null else _ash_npc
	if n != null and n.has_method("get_portrait_texture"):
		return n.get_portrait_texture() as Texture2D
	return null


func _start_ash_shop_flow(npc: Node2D = null) -> void:
	_busy = true
	_set_player_locked(true)
	_ash_npc = npc
	_flow_step = "ash_menu"
	var choices: Array[Dictionary] = [
		{"id": "shop", "label": "Browse décor"},
		{"id": "bye", "label": "Just saying hi"},
	]
	_dialogue.show_choices(
		_ash_name(npc),
		"Looking for a cozy hangout for your pets?",
		choices,
		_ash_portrait(npc)
	)


func _on_ash_menu(choice_id: String) -> void:
	match choice_id:
		"shop":
			_show_ash_shop()
		_:
			_flow_step = "forest_npc_hi"
			_dialogue.show_line(
				_ash_name(),
				"Come by anytime — the stump stock turns with the seasons.",
				_ash_portrait()
			)


func _show_ash_shop() -> void:
	_flow_step = "ash_shop"
	var choices: Array[Dictionary] = []
	for item_id in DecorCatalog.shop_item_ids():
		choices.append({
			"id": item_id,
			"label": "%s (%dg)" % [ItemCatalog.get_display_name(item_id), DecorCatalog.SHOP_PRICE],
			"icon": ItemCatalog.get_icon(item_id),
		})
	choices.append({"id": "bye", "label": "Never mind"})
	_dialogue.show_choices(
		_ash_name(),
		"Each piece is %d gold. What catches your eye?" % DecorCatalog.SHOP_PRICE,
		choices,
		_ash_portrait()
	)


func _on_ash_shop_pick(choice_id: String) -> void:
	if choice_id == "bye" or choice_id.is_empty():
		_end_dialogue()
		return
	if not _ash_sells(choice_id):
		_end_dialogue()
		return
	if GameState.remaining_bag_slots() <= 0 and GameState.count_item(choice_id) <= 0:
		_flow_step = "need_gold"
		_dialogue.show_line(
			_ash_name(),
			"Your bag is full — make a little room first.",
			_ash_portrait()
		)
		return
	if not GameState.try_spend_gold(DecorCatalog.SHOP_PRICE):
		_flow_step = "need_gold"
		_dialogue.show_line(
			_ash_name(),
			"That one's %d gold. You only have %d." % [DecorCatalog.SHOP_PRICE, GameState.gold],
			_ash_portrait()
		)
		return
	var leftover := GameState.add_item(choice_id, 1)
	if leftover > 0:
		GameState.add_gold(DecorCatalog.SHOP_PRICE)
		_flow_step = "need_gold"
		_dialogue.show_line(
			_ash_name(),
			"Hmm, couldn't tuck that into your bag. Here's your gold back.",
			_ash_portrait()
		)
		return
	_refresh_player_labels()
	_flow_step = "ash_bought"
	_dialogue.show_line(
		_ash_name(),
		"All yours — check your bag when you're ready to place it.",
		_ash_portrait()
	)


func _on_place_item_requested(item_id: String) -> void:
	if DecorCatalog.is_interior_placeable(item_id):
		return
	var manager := _get_decor_manager()
	if manager == null:
		return
	manager.begin_place_from_inventory(item_id)


func _on_decorate_item_requested(item_id: String) -> void:
	var manager := _get_decor_manager()
	if manager == null:
		return
	if manager.try_apply_decoration(item_id):
		_refresh_player_labels()
		if _profile_menu != null and _profile_menu.has_method("close_after_decorate_success"):
			_profile_menu.close_after_decorate_success()


func _on_decorate_mode_closed() -> void:
	var manager := _get_decor_manager()
	if manager != null:
		manager.cancel_decorate()


func _on_decor_inventory_open(filter_tag: String) -> void:
	if _profile_menu == null:
		return
	_profile_menu.open_menu(filter_tag)


func _on_decor_placement_started() -> void:
	_busy = true
	_set_player_locked(true)
	if _joystick != null and _joystick.has_method("set_input_enabled"):
		_joystick.call("set_input_enabled", false)


func _on_decor_placement_finished() -> void:
	_busy = false
	_set_player_locked(false)
	_refresh_player_labels()
	_sync_joystick_input()


func _ash_sells(item_id: String) -> bool:
	for id in DecorCatalog.shop_item_ids():
		if id == item_id:
			return true
	return false
