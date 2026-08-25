extends ForestHubBase
## Hub for the streamed Forest Two map: shared forest chrome plus dialogue,
## NPC talk prompts, pet-seller / Ash shop flows, and outdoor décor placement.

const DIALOGUE_OVERLAY_SCRIPT := preload("res://scenes/ui/CottageDialogueOverlay.gd")

var _dialogue: CanvasLayer
var _talk_button: Button
var _flow_step := ""
var _pending_pet_type := ""
var _pending_trade_uid := ""
var _mode := "" ## "adopt" | "trade"
var _pending_decor_item := ""
var _ash_npc: Node2D = null
var _decorate_pet_uid := ""
var _pet_action_layer: CanvasLayer
var _pet_action_panel: PanelContainer
var _pet_action_buttons: VBoxContainer
var _pet_action_target: Node2D = null
var _pet_menu_dismiss: Control


func _map_node_name() -> String:
	return "ForestTwo"


func _forest_area_id() -> String:
	return "two"


func _configure_profile_menu() -> void:
	if _profile_menu == null:
		return
	_profile_menu.place_item_requested.connect(_on_place_item_requested)
	_profile_menu.decorate_item_requested.connect(_on_decorate_item_requested)
	_profile_menu.decorate_mode_closed.connect(_on_decorate_mode_closed)


func _configure_joystick() -> void:
	if _joystick != null and _joystick.has_method("set_press_filter"):
		_joystick.call("set_press_filter", Callable(self, "try_talk_at_screen"))


func _hub_ready() -> void:
	_setup_dialogue()
	_setup_talk_button()
	_setup_pet_action_ui()
	call_deferred("_connect_decor_manager")


func _hub_process(_delta: float) -> void:
	_update_talk_button()
	_update_npc_talk_prompts()
	if _pet_action_panel != null and _pet_action_panel.visible:
		_position_pet_action_panel()


func _is_input_blocked() -> bool:
	if _dialogue != null and _dialogue.has_method("is_open") and _dialogue.is_open():
		return true
	var decor := _get_decor_manager()
	if decor != null and decor.is_busy():
		return true
	return false


func _can_open_map() -> bool:
	if not super._can_open_map():
		return false
	if _dialogue != null and _dialogue.has_method("is_open") and _dialogue.is_open():
		return false
	return true


func _on_profile_updated_extra() -> void:
	if _play_map != null and _play_map.has_method("refresh_pet_from_save"):
		_play_map.refresh_pet_from_save()


func _unhandled_input(event: InputEvent) -> void:
	if _busy or (_dialogue != null and _dialogue.is_open()):
		return
	if event.is_action_pressed("ui_accept"):
		if _try_interact():
			get_viewport().set_input_as_handled()


## --- Décor manager --------------------------------------------------------------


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
	if _play_map != null and _play_map.has_method("get_decor_manager"):
		return _play_map.get_decor_manager() as ForestDecorManager
	return _play_map.get_node_or_null("DecorManager") as ForestDecorManager if _play_map != null else null


func _setup_pet_action_ui() -> void:
	_pet_action_layer = CanvasLayer.new()
	_pet_action_layer.name = "PetActionUI"
	_pet_action_layer.layer = 40
	add_child(_pet_action_layer)
	_pet_menu_dismiss = Control.new()
	_pet_menu_dismiss.name = "PetMenuDismissPad"
	_pet_menu_dismiss.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pet_menu_dismiss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pet_menu_dismiss.gui_input.connect(_on_pet_menu_dismiss)
	_pet_action_layer.add_child(_pet_menu_dismiss)
	_pet_action_panel = PanelContainer.new()
	_pet_action_panel.visible = false
	_pet_action_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.16, 0.12, 0.1, 0.92)
	panel_style.border_color = Color(0.72, 0.58, 0.38, 1.0)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(8)
	panel_style.set_content_margin_all(4)
	_pet_action_panel.add_theme_stylebox_override("panel", panel_style)
	_pet_action_layer.add_child(_pet_action_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	_pet_action_panel.add_child(margin)
	_pet_action_buttons = VBoxContainer.new()
	_pet_action_buttons.add_theme_constant_override("separation", 6)
	margin.add_child(_pet_action_buttons)


func _pet_at_screen(screen_pos: Vector2) -> Node2D:
	if _play_map != null and _play_map.has_method("get_pet_at_screen"):
		return _play_map.get_pet_at_screen(screen_pos) as Node2D
	return null


func _show_pet_decorate_menu(pet: Node2D) -> void:
	if pet == null or not is_instance_valid(pet):
		return
	var uid := str(pet.get("pet_uid"))
	if uid.is_empty() or GameState.get_pet_by_uid(uid).is_empty():
		return
	_pet_action_target = pet
	for child in _pet_action_buttons.get_children():
		child.queue_free()
	var decorate_btn := Button.new()
	decorate_btn.text = "Decorate"
	decorate_btn.focus_mode = Control.FOCUS_NONE
	decorate_btn.custom_minimum_size = Vector2(120, 40)
	MiniGameTheme.style_wood_button(decorate_btn, MiniGameTheme.map_palette())
	decorate_btn.pressed.connect(_on_pet_decorate_pressed)
	_pet_action_buttons.add_child(decorate_btn)
	if not GameState.get_pet_hat(uid).is_empty():
		var off_btn := Button.new()
		off_btn.text = "Take off"
		off_btn.focus_mode = Control.FOCUS_NONE
		off_btn.custom_minimum_size = Vector2(120, 40)
		MiniGameTheme.style_wood_button(off_btn, MiniGameTheme.map_palette())
		off_btn.pressed.connect(_on_pet_take_hat_off)
		_pet_action_buttons.add_child(off_btn)
	_pet_action_panel.visible = true
	_pet_menu_dismiss.mouse_filter = Control.MOUSE_FILTER_STOP
	_pet_action_panel.reset_size()
	call_deferred("_position_pet_action_panel")


func _hide_pet_decorate_menu() -> void:
	_pet_action_target = null
	if _pet_action_panel != null:
		_pet_action_panel.visible = false
	if _pet_menu_dismiss != null:
		_pet_menu_dismiss.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _position_pet_action_panel() -> void:
	if _pet_action_panel == null or not _pet_action_panel.visible:
		return
	var pet := _pet_action_target
	if pet == null or not is_instance_valid(pet):
		return
	_pet_action_panel.reset_size()
	var panel_size := _pet_action_panel.get_combined_minimum_size()
	if panel_size.x < 8.0 or panel_size.y < 8.0:
		panel_size = Vector2(130, 56)
	_pet_action_panel.size = panel_size
	var screen: Vector2 = pet.get_global_transform_with_canvas() * Vector2(0.0, -28.0)
	var viewport_size := get_viewport().get_visible_rect().size
	var pos := screen + Vector2(-panel_size.x * 0.5, -(panel_size.y + 12.0))
	pos.x = clampf(pos.x, 8.0, viewport_size.x - panel_size.x - 8.0)
	pos.y = clampf(pos.y, 8.0, viewport_size.y - panel_size.y - 8.0)
	_pet_action_panel.global_position = pos


func _on_pet_menu_dismiss(event: InputEvent) -> void:
	if _pet_action_panel == null or not _pet_action_panel.visible:
		return
	var pressed := false
	if event is InputEventScreenTouch:
		pressed = (event as InputEventScreenTouch).pressed
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		pressed = mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT
	if not pressed:
		return
	var screen := Vector2.INF
	if event is InputEventScreenTouch:
		screen = (event as InputEventScreenTouch).position
	elif event is InputEventMouseButton:
		screen = (event as InputEventMouseButton).position
	if screen != Vector2.INF and _pet_action_panel.get_global_rect().has_point(screen):
		return
	_hide_pet_decorate_menu()
	_pet_menu_dismiss.accept_event()


func _on_pet_decorate_pressed() -> void:
	var pet := _pet_action_target
	_hide_pet_decorate_menu()
	if pet == null or not is_instance_valid(pet):
		return
	var uid := str(pet.get("pet_uid"))
	if uid.is_empty() or GameState.get_pet_by_uid(uid).is_empty():
		return
	var manager := _get_decor_manager()
	if manager != null:
		manager.cancel_decorate()
	_decorate_pet_uid = uid
	if _profile_menu != null:
		_profile_menu.open_menu(PetHatCatalog.TAG_HAT)


func _on_pet_take_hat_off() -> void:
	var pet := _pet_action_target
	_hide_pet_decorate_menu()
	if pet == null or not is_instance_valid(pet):
		return
	var uid := str(pet.get("pet_uid"))
	if not GameState.try_unequip_pet_hat(uid):
		return
	if _play_map != null and _play_map.has_method("apply_pet_hat"):
		_play_map.apply_pet_hat(uid, "")
	_refresh_player_labels()


## --- Dialogue / talk ------------------------------------------------------------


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
	if _door_prompt != null and _door_prompt.has_prompt():
		_talk_button.visible = false
		return
	if _is_near_plot_sign():
		_talk_button.text = "Read"
		_talk_button.visible = true
	elif _is_near_pet():
		_talk_button.text = "Decorate"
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
	if _play_map != null and _play_map.has_method("get_talkable_npcs"):
		return _play_map.get_talkable_npcs() as Array[Node2D]
	var out: Array[Node2D] = []
	if _play_map != null and _play_map.has_method("get_pet_seller"):
		var seller := _play_map.get_pet_seller() as Node2D
		if seller != null:
			out.append(seller)
	return out


func _is_npc_in_talk_range(npc: Node2D) -> bool:
	if _player == null or npc == null:
		return false
	var radius := 40.0
	if _play_map != null and "interact_radius_px" in _play_map:
		radius = float(_play_map.get("interact_radius_px"))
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
	var pet := _pet_at_screen(screen_pos)
	if pet != null:
		_show_pet_decorate_menu(pet)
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
		var pet: Node2D = null
		if _play_map != null and _play_map.has_method("get_nearest_pet"):
			pet = _play_map.get_nearest_pet(_player) as Node2D
		if pet != null:
			_show_pet_decorate_menu(pet)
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
	return _play_map.has_method("is_near_seller") and bool(_play_map.is_near_seller(_player))


func _is_near_forest_npc() -> bool:
	return _play_map.has_method("is_near_forest_npc") and bool(_play_map.is_near_forest_npc(_player))


func _is_near_pet() -> bool:
	return _play_map.has_method("is_near_pet") and bool(_play_map.is_near_pet(_player))


func _is_near_plot_sign() -> bool:
	return _play_map.has_method("is_near_plot_sign") and bool(_play_map.is_near_plot_sign(_player))


func _start_plot_sign_read() -> void:
	_busy = true
	_set_player_locked(true)
	_flow_step = "plot_sign"
	var info: Dictionary = {}
	if _play_map.has_method("get_near_plot_sign_info"):
		info = _play_map.get_near_plot_sign_info(_player) as Dictionary
	var title := str(info.get("title", "Home"))
	var body := str(info.get("body", "Nobody lives here."))
	_dialogue.show_line(title, body, null)


func _set_player_locked(locked: bool) -> void:
	if _player != null and _player.has_method("set_movement_enabled"):
		_player.set_movement_enabled(not locked)
	if _bottom_bar:
		_bottom_bar.visible = not locked
	if _talk_button:
		_talk_button.visible = false
	if locked:
		_update_npc_talk_prompts()
	if _play_map != null and _play_map.has_method("set_npc_wander_enabled"):
		_play_map.set_npc_wander_enabled(not locked)


func _get_pet_seller() -> Node2D:
	if _play_map != null and _play_map.has_method("get_pet_seller"):
		return _play_map.get_pet_seller() as Node2D
	return null


func _get_forest_npc() -> Node2D:
	if _play_map != null and _play_map.has_method("get_nearest_forest_npc"):
		return _play_map.get_nearest_forest_npc(_player) as Node2D
	if _play_map != null and _play_map.has_method("get_forest_npc"):
		return _play_map.get_forest_npc() as Node2D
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


func _mark_npc_talked_today(npc: Node2D) -> void:
	if npc != null and npc.has_method("mark_talked_today"):
		npc.call("mark_talked_today")


func _start_seller_flow() -> void:
	_busy = true
	_set_player_locked(true)
	_mark_npc_talked_today(_get_pet_seller())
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
			"label": "Trade (%dg)" % GameState.buy_price(PetCatalog.TRADE_FEE),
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
	if _play_map.has_method("get_nearest_pet"):
		pet = _play_map.get_nearest_pet(_player) as Node2D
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
	_mark_npc_talked_today(npc)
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
		"ash_hats":
			_on_ash_hat_pick(choice_id)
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
			if GameState.gold < GameState.buy_price(PetCatalog.TRADE_FEE):
				_flow_step = "need_gold"
				_dialogue.show_line(
					_seller_name(),
					"Trading costs %d gold. You only have %d." % [
						GameState.buy_price(PetCatalog.TRADE_FEE), GameState.gold
					],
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
		"Which pet will you trade away? (%dg fee)" % GameState.buy_price(PetCatalog.TRADE_FEE),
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
		if _play_map.has_method("adopt_pet"):
			ok = bool(_play_map.adopt_pet(_pending_pet_type, pet_name))
		else:
			ok = GameState.adopt_pet(_pending_pet_type, pet_name)
	elif _mode == "trade":
		if _play_map.has_method("trade_pet"):
			ok = bool(_play_map.trade_pet(_pending_trade_uid, _pending_pet_type, pet_name))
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


## --- Ash décor shop -------------------------------------------------------------


func _is_decor_seller(npc: Node2D) -> bool:
	return npc != null and npc.has_meta("decor_seller") and bool(npc.get_meta("decor_seller"))


func _is_near_decor_seller() -> bool:
	return _get_nearest_decor_seller() != null


func _get_nearest_decor_seller() -> Node2D:
	if _player == null or _play_map == null:
		return null
	var best: Node2D = null
	var best_d := 40.0
	if _play_map.get("interact_radius_px") != null:
		best_d = float(_play_map.get("interact_radius_px"))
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
	_mark_npc_talked_today(npc if npc != null else _ash_npc)
	_flow_step = "ash_menu"
	var choices: Array[Dictionary] = [
		{"id": "shop", "label": "Browse décor"},
		{"id": "hats", "label": "Browse hats"},
		{"id": "bye", "label": "Just saying hi"},
	]
	_dialogue.show_choices(
		_ash_name(npc),
		"Décor for the yard — or a little hat for someone small?",
		choices,
		_ash_portrait(npc)
	)


func _on_ash_menu(choice_id: String) -> void:
	match choice_id:
		"shop":
			_show_ash_shop()
		"hats":
			_show_ash_hat_shop()
		_:
			_flow_step = "forest_npc_hi"
			_dialogue.show_line(
				_ash_name(),
				"Come by anytime — hats and stump stock turn with the seasons.",
				_ash_portrait()
			)


func _show_ash_shop() -> void:
	_flow_step = "ash_shop"
	var choices: Array[Dictionary] = []
	for item_id in DecorCatalog.shop_item_ids():
		choices.append({
			"id": item_id,
			"label": "%s (%dg)" % [
				ItemCatalog.get_display_name(item_id),
				GameState.buy_price(DecorCatalog.SHOP_PRICE),
			],
			"icon": ItemCatalog.get_icon(item_id),
		})
	choices.append({"id": "bye", "label": "Never mind"})
	_dialogue.show_choices(
		_ash_name(),
		"Each piece is %d gold. What catches your eye?" % GameState.buy_price(DecorCatalog.SHOP_PRICE),
		choices,
		_ash_portrait()
	)


func _show_ash_hat_shop() -> void:
	_flow_step = "ash_hats"
	var choices: Array[Dictionary] = []
	for item_id in PetHatCatalog.shop_item_ids():
		choices.append({
			"id": item_id,
			"label": "%s (%dg)" % [
				ItemCatalog.get_display_name(item_id),
				GameState.buy_price(PetHatCatalog.SHOP_PRICE),
			],
			"icon": ItemCatalog.get_icon(item_id),
		})
	choices.append({"id": "bye", "label": "Never mind"})
	_dialogue.show_choices(
		_ash_name(),
		"Each hat is %d gold. Who are we dressing up?" % GameState.buy_price(PetHatCatalog.SHOP_PRICE),
		choices,
		_ash_portrait()
	)


func _on_ash_shop_pick(choice_id: String) -> void:
	_try_ash_purchase(choice_id, DecorCatalog.SHOP_PRICE, "place it")


func _on_ash_hat_pick(choice_id: String) -> void:
	_try_ash_purchase(choice_id, PetHatCatalog.SHOP_PRICE, "tap a pet and decorate")


func _try_ash_purchase(choice_id: String, list_price: int, ready_hint: String) -> void:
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
	var shop_price := GameState.buy_price(list_price)
	if not GameState.try_spend_gold(list_price):
		_flow_step = "need_gold"
		_dialogue.show_line(
			_ash_name(),
			"That one's %d gold. You only have %d." % [shop_price, GameState.gold],
			_ash_portrait()
		)
		return
	var leftover := GameState.add_item(choice_id, 1)
	if leftover > 0:
		if shop_price > 0:
			GameState.add_gold(shop_price)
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
		"All yours — check your bag when you're ready to %s." % ready_hint,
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
	if not _decorate_pet_uid.is_empty():
		if PetHatCatalog.is_hat(item_id) and GameState.try_equip_pet_hat(_decorate_pet_uid, item_id):
			if _play_map != null and _play_map.has_method("apply_pet_hat"):
				_play_map.apply_pet_hat(_decorate_pet_uid, GameState.get_pet_hat(_decorate_pet_uid))
			_decorate_pet_uid = ""
			_refresh_player_labels()
			if _profile_menu != null and _profile_menu.has_method("close_after_decorate_success"):
				_profile_menu.close_after_decorate_success()
		return
	var manager := _get_decor_manager()
	if manager == null:
		return
	if manager.try_apply_decoration(item_id):
		_refresh_player_labels()
		if _profile_menu != null and _profile_menu.has_method("close_after_decorate_success"):
			_profile_menu.close_after_decorate_success()


func _on_decorate_mode_closed() -> void:
	_decorate_pet_uid = ""
	var manager := _get_decor_manager()
	if manager != null:
		manager.cancel_decorate()


func _on_decor_inventory_open(filter_tag: String) -> void:
	if filter_tag != PetHatCatalog.TAG_HAT:
		_decorate_pet_uid = ""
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
	for id in PetHatCatalog.shop_item_ids():
		if id == item_id:
			return true
	return false
