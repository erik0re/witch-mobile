extends Control

@onready var _adventure_button: Button = %AdventureButton
@onready var _gold_label: Label = %GoldLabel
@onready var _welcome_label: Label = %WelcomeLabel
@onready var _forest_grid: GridContainer = $ForestGrid
@onready var _witch_sprite: Sprite2D = $WitchSprite


func _ready() -> void:
	_welcome_label.text = "Welcome home, %s!" % GameState.player_name
	_gold_label.text = "Gold: %d" % GameState.gold
	_adventure_button.pressed.connect(func() -> void: SceneManager.go_to_world_map())
	resized.connect(_layout_scene)
	call_deferred("_layout_scene")


func _layout_scene() -> void:
	_populate_forest_tiles()
	var witch_x := clampf(size.x * 0.72, 80.0, size.x - 80.0)
	var witch_y := clampf(size.y * 0.42, 120.0, size.y - 180.0)
	_witch_sprite.position = Vector2(witch_x, witch_y)


func _populate_forest_tiles() -> void:
	for child in _forest_grid.get_children():
		child.queue_free()
	var tile_size := int(floor(size.x / float(_forest_grid.columns)))
	tile_size = clampi(tile_size, 32, 56)
	var colors := [
		Color(0.18, 0.32, 0.2),
		Color(0.16, 0.28, 0.18),
		Color(0.2, 0.36, 0.22),
		Color(0.14, 0.26, 0.16),
	]
	var rows := int(ceil((size.y - 120.0) / float(tile_size)))
	rows = clampi(rows, 6, 12)
	for i in range(_forest_grid.columns * rows):
		var tile := ColorRect.new()
		tile.custom_minimum_size = Vector2(tile_size, tile_size)
		tile.color = colors[i % colors.size()]
		_forest_grid.add_child(tile)
