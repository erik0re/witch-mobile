extends Control

@onready var _adventure_button: Button = %AdventureButton
@onready var _gold_label: Label = %GoldLabel
@onready var _welcome_label: Label = %WelcomeLabel
@onready var _camera_button: Button = %CameraButton
@onready var _profile_button: Button = %ProfileButton
@onready var _profile_menu: PlayerProfileMenu = %PlayerProfileMenu
@onready var _forest_map: Node2D = $ForestTwo
@onready var _bottom_bar: MarginContainer = $UICanvas/BottomBar

var _player: Node2D = null
var _dialogue: CottageDialogueOverlay
var _talk_button: Button
var _busy := false


func _ready() -> void:
	_refresh_player_labels()
	_adventure_button.pressed.connect(func() -> void: SceneManager.go_to_world_map())
	_player = _forest_map.get_node_or_null("Player")
	if _camera_button:
		_camera_button.pressed.connect(_on_camera_button_pressed)
	if _profile_button:
		_profile_button.pressed.connect(_on_profile_button_pressed)
	if _profile_menu:
		_profile_menu.profile_updated.connect(_on_profile_updated)
	_setup_dialogue()
	_setup_talk_button()
	call_deferred("_update_camera_button_label")
	resized.connect(_layout_scene)
	_layout_scene()
	if size.x <= 0.0 or size.y <= 0.0:
		call_deferred("_layout_scene")


func _process(_delta: float) -> void:
	_update_talk_button()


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
	if _player and _player.has_method("refresh_appearance"):
		_player.refresh_appearance()


func _on_profile_button_pressed() -> void:
	if _profile_menu:
		_profile_menu.toggle()


func _on_camera_button_pressed() -> void:
	if _player and _player.has_method("cycle_camera_zoom"):
		_player.cycle_camera_zoom()
	_update_camera_button_label()


func _update_camera_button_label() -> void:
	if _camera_button == null or _player == null:
		return
	if _player.has_method("get_camera_zoom_label"):
		_camera_button.text = "Camera: %s" % _player.get_camera_zoom_label()


func _layout_scene() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_forest_map.fit_to_viewport()


func _setup_dialogue() -> void:
	_dialogue = CottageDialogueOverlay.new()
	_dialogue.name = "CottageDialogueOverlay"
	add_child(_dialogue)
	_dialogue.choice_made.connect(_on_dialogue_choice)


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
	var near_seller: bool = _forest_map.has_method("is_near_seller") and bool(_forest_map.is_near_seller(_player))
	var near_pet: bool = _forest_map.has_method("is_near_pet") and bool(_forest_map.is_near_pet(_player))
	if near_seller:
		_talk_button.text = "Talk"
		_talk_button.visible = true
	elif near_pet:
		_talk_button.text = "Pet"
		_talk_button.visible = true
	else:
		_talk_button.visible = false


func _on_talk_pressed() -> void:
	_try_interact()


func _try_interact() -> bool:
	if _busy or (_dialogue != null and _dialogue.is_open()):
		return false
	if _forest_map.has_method("is_near_seller") and _forest_map.is_near_seller(_player):
		_start_seller_flow()
		return true
	if _forest_map.has_method("is_near_pet") and _forest_map.is_near_pet(_player):
		_start_pet_meep()
		return true
	return false


func _set_player_locked(locked: bool) -> void:
	if _player and _player.has_method("set_movement_enabled"):
		_player.set_movement_enabled(not locked)
	if _bottom_bar:
		_bottom_bar.visible = not locked
	if _talk_button:
		_talk_button.visible = false


var _flow_step := ""
var _pending_pet_id := ""


func _start_seller_flow() -> void:
	_busy = true
	_set_player_locked(true)
	var seller: PetSeller = _forest_map.get_pet_seller() if _forest_map.has_method("get_pet_seller") else null
	var portrait: Texture2D = seller.get_portrait_texture() if seller else null
	var speaker := seller.get_speaker_name() if seller else "Pet Keeper"
	if GameState.has_pet():
		_flow_step = "trade_intro"
		_dialogue.show_line(
			speaker,
			"Want to trade your %s for a different pet?" % PetCatalog.display_name(GameState.pet_id),
			portrait
		)
	else:
		_flow_step = "adopt_intro"
		_dialogue.show_line(speaker, "Would you like to adopt a pet?", portrait)


func _start_pet_meep() -> void:
	_busy = true
	_set_player_locked(true)
	_flow_step = "pet_meep"
	var pet: CottagePet = _forest_map.get_cottage_pet() if _forest_map.has_method("get_cottage_pet") else null
	var pet_name := "Pet"
	var icon: Texture2D = null
	if pet and PetCatalog.is_valid(pet.pet_id):
		pet_name = PetCatalog.display_name(pet.pet_id)
		icon = PetCatalog.make_ball_texture(PetCatalog.body_color(pet.pet_id), 48)
	_dialogue.show_line(pet_name, "meep!", icon)


func _on_dialogue_choice(choice_id: String) -> void:
	match _flow_step:
		"adopt_intro", "trade_intro":
			if choice_id == "continue":
				_show_pet_picker()
		"pick_pet":
			if choice_id in PetCatalog.ALL_PETS:
				_pending_pet_id = choice_id
				if _forest_map.has_method("adopt_pet"):
					_forest_map.adopt_pet(_pending_pet_id)
				_flow_step = "here_you_go"
				var seller: PetSeller = _forest_map.get_pet_seller() if _forest_map.has_method("get_pet_seller") else null
				var portrait: Texture2D = seller.get_portrait_texture() if seller else null
				var speaker := seller.get_speaker_name() if seller else "Pet Keeper"
				_dialogue.show_line(speaker, "Here you go!", portrait)
		"here_you_go":
			if choice_id == "continue":
				_pending_pet_id = ""
				_end_dialogue()
		"pet_meep":
			if choice_id == "continue":
				_end_dialogue()
		_:
			_end_dialogue()


func _show_pet_picker() -> void:
	_flow_step = "pick_pet"
	var seller: PetSeller = _forest_map.get_pet_seller() if _forest_map.has_method("get_pet_seller") else null
	var portrait: Texture2D = seller.get_portrait_texture() if seller else null
	var speaker := seller.get_speaker_name() if seller else "Pet Keeper"
	var prompt := "Pick a companion:"
	if GameState.has_pet():
		prompt = "Which pet would you like instead?"
	var choices: Array[Dictionary] = []
	for pet_id in PetCatalog.ALL_PETS:
		choices.append({
			"id": pet_id,
			"label": PetCatalog.display_name(pet_id),
			"icon": PetCatalog.make_ball_texture(PetCatalog.body_color(pet_id), 28),
		})
	_dialogue.show_choices(speaker, prompt, choices, portrait)


func _end_dialogue() -> void:
	_flow_step = ""
	_busy = false
	if _dialogue:
		_dialogue.close()
	_set_player_locked(false)
