class_name FloatingPetCard
extends Control
## A card that floats centered on one pet and follows it. Tapping anywhere
## else closes it, unless the tap lands on another pet (find_pet), which moves
## the card to that pet. Subclasses build `_card` in _build_card() and fill it
## in _refresh_copy().

signal dismissed

var pixel_scale := 4
## (screen_pos: Vector2) -> CottagePet. Lets a tap on another pet swap cards.
var find_pet: Callable
## () -> float. Screen y the card must stay below (bottom of the top HUD).
var top_limit: Callable
var _pet: CottagePet
var _card: Control
var _dismiss: Control


func _build_card() -> void:
	pass


func _refresh_copy() -> void:
	pass


## Called by show_for before the card switches from `_pet` to `pet`.
func _on_pet_changing(_next: CottagePet) -> void:
	pass


func _on_closed() -> void:
	pass


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	_dismiss = Control.new()
	_dismiss.name = "Dismiss"
	_dismiss.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dismiss.mouse_filter = Control.MOUSE_FILTER_STOP
	_dismiss.gui_input.connect(_on_dismiss_gui_input)
	add_child(_dismiss)
	_build_card()


func is_open() -> bool:
	return visible and _pet != null


func shown_pet() -> CottagePet:
	return _pet


func show_for(pet: CottagePet) -> void:
	if pet == null:
		close()
		return
	_on_pet_changing(pet)
	_pet = pet
	_refresh_copy()
	visible = true
	_follow_pet()


func close() -> void:
	var was_open := visible
	visible = false
	_pet = null
	_on_closed()
	if was_open:
		dismissed.emit()


func refresh() -> void:
	if is_open():
		_refresh_copy()


func _process(_delta: float) -> void:
	if not visible:
		return
	if _pet == null or not is_instance_valid(_pet) or not _pet.is_visible_in_tree():
		close()
		return
	_follow_pet()


func _follow_pet() -> void:
	if _pet == null or not _pet.is_inside_tree() or _card == null:
		return
	## Midpoint of the pet's art, so the card sits centered on the pet.
	var mid_y := _pet.visual_top_local() * 0.5
	var center := _pet.get_global_transform_with_canvas() * Vector2(0.0, mid_y)
	var pos := center - _card.size * 0.5
	var min_y := float(top_limit.call()) if top_limit.is_valid() else 0.0
	var view := get_viewport_rect().size
	pos.x = clampf(pos.x, 0.0, maxf(0.0, view.x - _card.size.x))
	pos.y = clampf(pos.y, min_y, maxf(min_y, view.y - _card.size.y))
	_card.position = pos.round()


func _on_dismiss_gui_input(event: InputEvent) -> void:
	var screen := Vector2.ZERO
	var pressed := false
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		pressed = touch.pressed
		screen = touch.position
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		pressed = mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT
		screen = mouse.position
	if not pressed:
		return
	_dismiss.accept_event()
	if find_pet.is_valid():
		var other := find_pet.call(screen) as CottagePet
		if other != null:
			show_for(other)
			return
	close()
