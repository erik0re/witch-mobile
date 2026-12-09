class_name ForestBackdrop
extends SubViewportContainer
## One screen's worth of the home forest, at the same on-screen scale as the
## home camera, shown behind job screens (farm, foraging). The home map renders
## live (wind, cloud shadows) in a SubViewport from a fixed camera, without the
## player, the home pets, or the scatter trees.

const FOREST_HOME_SCENE := preload("res://scenes/cottage/ForestHome.tscn")

## Map tile the view is centered on (clamped so the view stays inside the map).
var focus_tile := Vector2(30.0, 24.0)

var _viewport: SubViewport
var _map: Node2D
var _camera: Camera2D


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process_input(false)
	set_process_unhandled_input(false)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_viewport = SubViewport.new()
	_viewport.name = "ForestView"
	_viewport.disable_3d = true
	_viewport.gui_disable_input = true
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_viewport.snap_2d_transforms_to_pixel = get_viewport().snap_2d_transforms_to_pixel
	_viewport.snap_2d_vertices_to_pixel = get_viewport().snap_2d_vertices_to_pixel
	add_child(_viewport)

	_map = FOREST_HOME_SCENE.instantiate() as Node2D
	var player := _map.get_node_or_null("Player")
	if player != null:
		_map.remove_child(player)
		player.free()
	_viewport.add_child(_map)
	var pets := _map.get_node_or_null("CottagePets")
	if pets != null:
		pets.queue_free()
	## Ground only: tree canopies would cover the play area drawn on top.
	var trees := _map.get_node_or_null("TreeScatterCtrl") as ForestTreeScatter
	if trees != null:
		trees.clear_all()

	_camera = Camera2D.new()
	_camera.name = "Camera"
	_viewport.add_child(_camera)
	_camera.make_current()
	_frame_camera()
	resized.connect(_frame_camera)


func await_initial_load() -> void:
	if _map != null and _map.has_method("await_initial_load"):
		await _map.await_initial_load()


func _frame_camera() -> void:
	if _camera == null or _map == null:
		return
	var tile_px := float(_map.call("get_tile_size"))
	var home_scale := float(_map.get("screen_tile_size")) / tile_px
	var zoom_index := clampi(GameState.cottage_camera_zoom_index, 0, CottagePlayer.CAMERA_ZOOM_LEVELS.size() - 1)
	var zoom := home_scale * CottagePlayer.CAMERA_ZOOM_LEVELS[zoom_index]
	_camera.zoom = Vector2(zoom, zoom)
	var map_px: Vector2 = _map.call("get_map_size_pixels")
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = int(map_px.x)
	_camera.limit_bottom = int(map_px.y)
	_camera.limit_enabled = true
	_camera.position = (focus_tile + Vector2(0.5, 0.5)) * tile_px
	_camera.reset_smoothing()
