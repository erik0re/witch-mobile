class_name TutorialGuide
extends Node
## Runs the new-player tutorial (Tutorial) on one hub. Shows the current step's
## popup when the player is where it happens, and makes the next thing to tap
## glow with a red arrow on it: the home button, then the menu button for the
## place the step needs, or the step's own targets, which the hub supplies
## (CottagePlayHubBase._tutorial_targets). While a menu button is the target,
## the rest of the menu is greyed out. The hub sets the fields below before
## adding it.

var hub: CottagePlayHubBase
## Home-menu place this hub is (Tutorial.PLACES), or &"" for none.
var place: StringName = &""
var hotbar: Hotbar
var home_menu: HomeMenuOverlay
var top_bar: Control
## True while the hub shows a popup of its own (away report, level up).
var blocked := func() -> bool: return false
## Foraging: the field the first-path steps run on.
var field: ForagingField

var _popup: TutorialPopup
var _glowing: Array[CanvasItem] = []
var _arrows: TutorialArrows
var _gold_chip: Control
var _renown_badge: Control


func _ready() -> void:
	_arrows = TutorialArrows.new()
	_arrows.name = "TutorialArrows"
	add_child(_arrows)
	var hud := top_bar.get_parent() if top_bar != null else null
	if hud != null:
		_gold_chip = hud.get_node_or_null("GoldChip") as Control
		_renown_badge = hud.get_node_or_null("RenownBadge") as Control
	if _gold_chip != null:
		_gold_chip.gui_input.connect(_on_hud_input.bind(Tutorial.GOLD, _gold_chip))
	## Runs before the badge's own tap (which opens the Renown page).
	if _renown_badge != null:
		_renown_badge.gui_input.connect(_on_hud_input.bind(Tutorial.RENOWN, _renown_badge))
	if field != null:
		field.path_shown.connect(_on_path_shown)
		field.hint_item_held.connect(_on_hint_item_held)
		field.item_gathered.connect(_on_item_gathered)


func _exit_tree() -> void:
	_set_targets([])


func _process(_delta: float) -> void:
	var free: bool = _popup == null and not SceneManager.is_busy() and not blocked.call()
	if free and hub != null:
		hub._tutorial_poll(Tutorial.current())
	var step := Tutorial.current()
	if _gold_chip != null:
		_gold_chip.mouse_filter = Control.MOUSE_FILTER_STOP if step == Tutorial.GOLD else Control.MOUSE_FILTER_IGNORE
	if step.is_empty():
		_set_targets([])
		return
	if free:
		_advance_on_state(step)
	_set_targets(_wanted_targets(Tutorial.current()))


func _is_here(step: String) -> bool:
	var need := Tutorial.place_for(step)
	return need.is_empty() or need == place or (home_menu != null and home_menu.is_showing_list(need))


## Steps that move on by themselves once the player is in the right place.
func _advance_on_state(step: String) -> void:
	if Tutorial.POPUP_STEPS.has(step):
		if _is_here(step):
			_show(step)
		return
	if home_menu == null:
		return
	match step:
		Tutorial.EDIT_HOTBAR:
			if home_menu.is_choosing():
				Tutorial.finish(step)
		Tutorial.HOTBAR_CHOOSE:
			if not home_menu.is_open() or not home_menu.is_choosing():
				home_menu.stop_choosing()
				Tutorial.finish(step)


## What should glow now. Entries are CanvasItems (glow and arrow) or
## { "arrow": CanvasItem } for an arrow without the glow.
func _wanted_targets(step: String) -> Array:
	if step.is_empty() or _popup != null or blocked.call():
		return []
	if not _is_here(step):
		return menu_route(Tutorial.place_for(step))
	match step:
		Tutorial.GOLD:
			return [_gold_chip]
		Tutorial.RENOWN:
			return [_renown_badge]
	return hub._tutorial_targets(step) if hub != null else []


## Leads to home-menu button `id`: the hotbar's home button while the menu is
## shut, `id` on the menu grid, and the back arrow on any other menu page.
## Empty once page `id` is showing.
func menu_route(id: StringName) -> Array:
	if home_menu == null or hotbar == null:
		return []
	if not home_menu.is_open():
		return [hotbar.get_button(Hotbar.HOME_ID)]
	if home_menu.is_showing_menu():
		return [home_menu.get_menu_button(id)]
	if home_menu.is_showing_list(id):
		return []
	var back := home_menu.get_page_back_button()
	return [back] if back != null else []


func _set_targets(entries: Array) -> void:
	var glows: Array[CanvasItem] = []
	var arrows: Array[CanvasItem] = []
	for entry in entries:
		var raw: Variant = entry.get("arrow") if entry is Dictionary else entry
		if not is_instance_valid(raw) or not (raw is CanvasItem):
			continue
		var item := raw as CanvasItem
		arrows.append(item)
		if not (entry is Dictionary):
			glows.append(item)
	## Targets can be freed between frames (the adopted shop pet leaves the floor).
	for item in _glowing:
		if is_instance_valid(item) and not glows.has(item):
			TutorialGlow.stop(item)
	_glowing = glows
	var focus: TextureButton = null
	for item in glows:
		TutorialGlow.start(item)
		if home_menu != null and home_menu.is_menu_button(item):
			focus = item as TextureButton
	if home_menu != null:
		home_menu.set_tutorial_focus(focus)
	if _arrows != null:
		_arrows.targets = arrows


## Shows `step`'s popup; closing it finishes the step, then runs `after`.
## `keep_clear`: screen point the popup stays away from.
func _show(step: String, after: Callable = Callable(), keep_clear := Vector2.INF) -> void:
	_popup = TutorialPopup.new()
	_popup.name = "TutorialPopup"
	_popup.pages = Tutorial.pages(step)
	_popup.keep_clear = keep_clear
	_popup.closed.connect(func() -> void:
		_popup = null
		Tutorial.finish(step)
		if after.is_valid():
			after.call()
	)
	_set_targets([])
	add_child(_popup)


func _on_hud_input(event: InputEvent, step: String, target: Control) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if not Tutorial.is_at(step) or _popup != null:
		return
	target.accept_event()
	_show(step)


## --- Foraging --------------------------------------------------------------------


func _on_path_shown() -> void:
	var step := Tutorial.current()
	if not _is_here(step) or _popup != null:
		return
	if step == Tutorial.FIRST_PATH:
		_show_radius_popup()
	elif step == Tutorial.HOLD_PLANT:
		_show_hold_hint()


## Paused with the pet on screen (before it can pick anything) and its radius drawn.
func _show_radius_popup() -> void:
	field.set_paused(true)
	field.bring_pet_in()
	field.show_gather_radius(true)
	var after := func() -> void:
		field.show_gather_radius(false)
		_show_hold_hint()
	_show(Tutorial.FIRST_PATH, after, field.get_pet().get_global_transform_with_canvas().origin)


func _show_hold_hint() -> void:
	if not field.show_hold_hint():
		field.set_paused(false)
		Tutorial.finish(Tutorial.HOLD_PLANT)


func _on_hint_item_held() -> void:
	Tutorial.finish(Tutorial.HOLD_PLANT)


func _on_item_gathered(_item_id: String) -> void:
	if not Tutorial.is_at(Tutorial.FIRST_ITEM) or not _is_here(Tutorial.FIRST_ITEM) or _popup != null:
		return
	field.set_paused(true)
	_show(Tutorial.FIRST_ITEM, field.set_paused.bind(false))
