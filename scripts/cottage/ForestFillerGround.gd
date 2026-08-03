class_name ForestFillerGround
extends Sprite2D
## Full-map procedural filler under authored ground tiles.

const SHADER := preload("res://shaders/forest_filler_ground.gdshader")

@export var ground_seed: float = 17.0:
	set(v):
		ground_seed = v
		_apply_uniforms()

@export_range(0.005, 0.2, 0.001) var stripe_freq: float = 0.03:
	set(v):
		stripe_freq = v
		_apply_uniforms()

@export_range(0.1, 0.9, 0.01) var stripe_thickness: float = 0.5:
	set(v):
		stripe_thickness = v
		_apply_uniforms()

@export_range(0.0, 90.0, 1.0) var stripe_angle_deg: float = 12.0:
	set(v):
		stripe_angle_deg = v
		_apply_uniforms()

@export_range(0.005, 0.08, 0.001) var stripe_bend_freq: float = 0.028:
	set(v):
		stripe_bend_freq = v
		_apply_uniforms()

@export_range(0.0, 3.0, 0.05) var stripe_bend_amp: float = 0.20:
	set(v):
		stripe_bend_amp = v
		_apply_uniforms()

@export_range(0.05, 1.0, 0.01) var edge_noise_scale: float = 0.22:
	set(v):
		edge_noise_scale = v
		_apply_uniforms()

@export_range(0.0, 0.4, 0.01) var edge_noise_amp: float = 0.58:
	set(v):
		edge_noise_amp = v
		_apply_uniforms()

@export_range(0.1, 2.0, 0.01) var edge_noise_fine_scale: float = 0.55:
	set(v):
		edge_noise_fine_scale = v
		_apply_uniforms()

@export_range(0.0, 0.25, 0.01) var edge_noise_fine_amp: float = 0.14:
	set(v):
		edge_noise_fine_amp = v
		_apply_uniforms()

@export_range(3.0, 32.0, 0.5) var grass_cell_px: float = 17.0:
	set(v):
		grass_cell_px = v
		_apply_uniforms()

@export_range(0.0, 1.0, 0.01) var grass_density_min: float = 0.12:
	set(v):
		grass_density_min = v
		_apply_uniforms()

@export_range(0.0, 1.0, 0.01) var grass_density_max: float = 1.0:
	set(v):
		grass_density_max = v
		_apply_uniforms()

@export_range(0.005, 0.08, 0.001) var grass_patch_scale: float = 0.018:
	set(v):
		grass_patch_scale = v
		_apply_uniforms()

@export_range(1.0, 4.0, 0.05) var grass_dense_rarity: float = 2.4:
	set(v):
		grass_dense_rarity = v
		_apply_uniforms()

@export_range(0.7, 1.0, 0.01) var grass_outline_darken: float = 0.97:
	set(v):
		grass_outline_darken = v
		_apply_uniforms()

@export_range(4.0, 40.0, 0.5) var sway_radius: float = 12.0:
	set(v):
		sway_radius = v
		_apply_uniforms()

@export_range(0.0, 16.0, 0.1) var sway_strength: float = 5.5:
	set(v):
		sway_strength = v
		_apply_uniforms()

@export_range(1.0, 8.0, 0.1) var wake_decay: float = 3.4:
	set(v):
		wake_decay = v
		_apply_uniforms()

@export_range(4.0, 24.0, 0.5) var wake_freq: float = 13.0:
	set(v):
		wake_freq = v
		_apply_uniforms()

var _player: Node2D
var _map_size_pixels: Vector2 = Vector2(320.0, 384.0)
var _last_player_pos: Vector2 = Vector2(-99999.0, -99999.0)
var _player_facing: Vector2 = Vector2(1.0, 0.0)


func configure(map_size_pixels: Vector2, p_seed: float = 17.0) -> void:
	ground_seed = p_seed
	_map_size_pixels = map_size_pixels
	z_index = -20
	z_as_relative = false
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = Vector2.ZERO
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	texture = ImageTexture.create_from_image(img)
	scale = map_size_pixels
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	material = mat
	_player = get_parent().get_node_or_null("Player") as Node2D if get_parent() != null else null
	_last_player_pos = Vector2(-99999.0, -99999.0)
	_apply_uniforms()
	set_process(true)


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		var parent := get_parent()
		_player = parent.get_node_or_null("Player") as Node2D if parent != null else null
	var mat := material as ShaderMaterial
	if mat == null:
		return
	if _player != null:
		var pos := _player.position
		var vel := Vector2.ZERO
		if _last_player_pos.x > -90000.0 and delta > 0.0001:
			vel = (pos - _last_player_pos) / delta
		if vel.length() > 8.0:
			_player_facing = vel.normalized()
		_last_player_pos = pos
		## Same space as UV * map_size_px in the shader.
		mat.set_shader_parameter("player_world_pos", pos)
		mat.set_shader_parameter("player_velocity", vel)
		mat.set_shader_parameter("player_facing", _player_facing)
	else:
		mat.set_shader_parameter("player_world_pos", Vector2(-99999.0, -99999.0))
		mat.set_shader_parameter("player_velocity", Vector2.ZERO)


func _apply_uniforms() -> void:
	var mat := material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("seed", ground_seed)
	mat.set_shader_parameter("stripe_freq", stripe_freq)
	mat.set_shader_parameter("stripe_thickness", stripe_thickness)
	mat.set_shader_parameter("stripe_angle_deg", stripe_angle_deg)
	mat.set_shader_parameter("stripe_bend_freq", stripe_bend_freq)
	mat.set_shader_parameter("stripe_bend_amp", stripe_bend_amp)
	mat.set_shader_parameter("edge_noise_scale", edge_noise_scale)
	mat.set_shader_parameter("edge_noise_amp", edge_noise_amp)
	mat.set_shader_parameter("edge_noise_fine_scale", edge_noise_fine_scale)
	mat.set_shader_parameter("edge_noise_fine_amp", edge_noise_fine_amp)
	mat.set_shader_parameter("grass_cell_px", grass_cell_px)
	mat.set_shader_parameter("grass_density_min", grass_density_min)
	mat.set_shader_parameter("grass_density_max", grass_density_max)
	mat.set_shader_parameter("grass_patch_scale", grass_patch_scale)
	mat.set_shader_parameter("grass_dense_rarity", grass_dense_rarity)
	mat.set_shader_parameter("grass_outline_darken", grass_outline_darken)
	mat.set_shader_parameter("map_size_px", _map_size_pixels)
	mat.set_shader_parameter("sway_radius", sway_radius)
	mat.set_shader_parameter("sway_strength", sway_strength)
	mat.set_shader_parameter("wake_decay", wake_decay)
	mat.set_shader_parameter("wake_freq", wake_freq)
