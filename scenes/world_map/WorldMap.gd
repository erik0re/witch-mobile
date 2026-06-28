extends Control

@onready var _location_container: Control = %LocationContainer
@onready var _back_button: Button = %BackButton

const PIN_SIZE := Vector2(80, 80)
const MAP_ART_SIZE := Vector2(702, 1072)


func _ready() -> void:
	_back_button.pressed.connect(func() -> void: SceneManager.go_to_cottage())
	_location_container.resized.connect(_spawn_location_pins)
	call_deferred("_spawn_location_pins")


func _spawn_location_pins() -> void:
	for child in _location_container.get_children():
		child.queue_free()
	if _location_container.size.x <= 0.0:
		return
	var scale := Vector2(
		_location_container.size.x / MAP_ART_SIZE.x,
		_location_container.size.y / MAP_ART_SIZE.y
	)
	for location in LevelRegistry.locations:
		if location.challenges.is_empty():
			continue
		var pin := TextureButton.new()
		pin.ignore_texture_size = true
		pin.custom_minimum_size = PIN_SIZE
		pin.size = PIN_SIZE
		pin.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		var scaled_pos := Vector2(location.map_position.x * scale.x, location.map_position.y * scale.y)
		pin.position = scaled_pos
		pin.position.x = clampf(pin.position.x, 0.0, _location_container.size.x - PIN_SIZE.x)
		pin.position.y = clampf(pin.position.y, 0.0, _location_container.size.y - PIN_SIZE.y)
		if not location.icon_path.is_empty():
			pin.texture_normal = load(location.icon_path) as Texture2D
		else:
			pin.text = location.display_name
		if GameState.is_level_completed(location.challenges[0].id):
			pin.modulate = Color(0.75, 0.75, 0.75, 1.0)
		pin.pressed.connect(_on_pin_pressed.bind(location))
		_location_container.add_child(pin)


func _on_pin_pressed(location: LocationDefinition) -> void:
	GameState.current_location = location
	SceneManager.go_to_level(location.challenges[0])
