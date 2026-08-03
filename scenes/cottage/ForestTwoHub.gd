extends Control

const DIALOGUE_OVERLAY_SCRIPT := preload("res://scenes/ui/CottageDialogueOverlay.gd")
## Flip to false (or delete the FPS block) when done performance-testing chunk streaming.
const SHOW_FPS_OVERLAY := true

@onready var _adventure_button: Button = %AdventureButton
@onready var _gold_label: Label = %GoldLabel
@onready var _welcome_label: Label = %WelcomeLabel
@onready var _camera_button: Button = %CameraButton
@onready var _profile_button: Button = %ProfileButton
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


func _ready() -> void:
	_refresh_player_labels()
	MiniGameTheme.style_wood_button(_adventure_button, MiniGameTheme.map_palette())
	_adventure_button.pressed.connect(func() -> void: SceneManager.go_to_world_map())
	_player = _forest_map.get_node_or_null("Player") as CottagePlayer
	if _camera_button:
		_camera_button.pressed.connect(_on_camera_button_pressed)
	if _profile_button:
		_profile_button.pressed.connect(_on_profile_button_pressed)
	if _profile_menu:
		_profile_menu.profile_updated.connect(_on_profile_updated)
	_setup_dialogue()
	_setup_talk_button()
	_setup_fps_overlay()
	call_deferred("_update_camera_button_label")
	resized.connect(_layout_scene)
	_layout_scene()
	if size.x <= 0.0 or size.y <= 0.0:
		call_deferred("_layout_scene")


func _process(_delta: float) -> void:
	_update_talk_button()
	if SHOW_FPS_OVERLAY and _fps_label != null:
		_fps_label.text = "FPS %d" % Engine.get_frames_per_second()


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


func _on_profile_button_pressed() -> void:
	if _profile_menu:
		_profile_menu.toggle()


func _on_camera_button_pressed() -> void:
	if _player:
		_player.cycle_camera_zoom()
	_update_camera_button_label()


func _update_camera_button_label() -> void:
	if _camera_button == null or _player == null:
		return
	_camera_button.text = "Camera: %s" % _player.get_camera_zoom_label()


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
	if _talk_button == null or _busy or (_dialogue != null and _dialogue.is_open()):
		if _talk_button:
			_talk_button.visible = false
		return
	if _is_near_seller() or _is_near_forest_npc():
		_talk_button.text = "Talk"
		_talk_button.visible = true
	elif _is_near_pet():
		_talk_button.text = "Pet"
		_talk_button.visible = true
	else:
		_talk_button.visible = false


func _on_talk_pressed() -> void:
	_try_interact()


func _try_interact() -> bool:
	if _busy or (_dialogue != null and _dialogue.is_open()):
		return false
	if _is_near_seller():
		_start_seller_flow()
		return true
	if _is_near_forest_npc():
		_start_forest_npc_hi()
		return true
	if _is_near_pet():
		_start_pet_meep()
		return true
	return false


func _is_near_seller() -> bool:
	return _forest_map.has_method("is_near_seller") and bool(_forest_map.is_near_seller(_player))


func _is_near_forest_npc() -> bool:
	return _forest_map.has_method("is_near_forest_npc") and bool(_forest_map.is_near_forest_npc(_player))


func _is_near_pet() -> bool:
	return _forest_map.has_method("is_near_pet") and bool(_forest_map.is_near_pet(_player))


func _set_player_locked(locked: bool) -> void:
	if _player:
		_player.set_movement_enabled(not locked)
	if _bottom_bar:
		_bottom_bar.visible = not locked
	if _talk_button:
		_talk_button.visible = false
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


func _start_forest_npc_hi() -> void:
	_busy = true
	_set_player_locked(true)
	_flow_step = "forest_npc_hi"
	var npc: Node2D = _get_forest_npc()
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
		"pick_type":
			_on_pick_type(choice_id)
		"pick_trade_pet":
			_on_pick_trade_pet(choice_id)
		"name_pet":
			if choice_id.begins_with("name:"):
				_finish_with_name(choice_id.substr(5))
			else:
				_end_dialogue()
		"here_you_go", "need_gold", "pet_meep", "forest_npc_hi":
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
	_busy = false
	_set_player_locked(false)
	_refresh_player_labels()
