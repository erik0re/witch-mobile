class_name LayeredCharacterSprite
extends Node2D

const FILL_TINT_MATERIAL := preload("res://shaders/fill_tint_material.tres")
const WALK_FRAMES := [1, 2, 3, 2]
const WALK_CYCLE_HZ := 12.0
const GROUND_SHADOW_NODE_NAME := "ground_shadow"
const GROUND_SHADOW_TEX_SIZE := Vector2(32.0, 12.0)

@export var ground_shadow_enabled := true
@export var ground_shadow_walk_only := false
@export_range(0.05, 0.6, 0.01) var ground_shadow_alpha := 0.44

var _layers: Dictionary = {}
var _ground_shadow: Sprite2D
var _ground_shadow_texture: ImageTexture
var _tint_layers: Dictionary = {}
var _tint_modes: Dictionary = {}
var _use_shader_tint := true
var _appearance := CharacterAppearance.defaults()
var _catalog_facing := CharacterPartCatalog.FACING_FRONT
var _flip_h := false
var _frame := 2
var _walk_index := 0
var _walk_timer := 0.0
var _is_walking := false
var _walk_speed_scale := 1.0
var _sprite_height_px := 32.0
var _last_transform_key := ""
var _warm_cache_depth := 0
var _warm_cache_restore_visible := true


func _ready() -> void:
	_use_shader_tint = _shader_tint_available()
	if ground_shadow_enabled:
		_ensure_ground_shadow()
	_build_layers()
	set_process(true)
	_update_ground_shadow()


func set_ground_shadow_enabled(enabled: bool) -> void:
	if ground_shadow_enabled == enabled:
		return
	ground_shadow_enabled = enabled
	if not enabled:
		_remove_ground_shadow()
	elif _ground_shadow == null:
		_ensure_ground_shadow()
	_update_ground_shadow()


func _remove_ground_shadow() -> void:
	if _ground_shadow == null:
		return
	if is_instance_valid(_ground_shadow):
		_ground_shadow.queue_free()
	_ground_shadow = null


func setup(appearance: CharacterAppearance) -> void:
	_appearance = appearance.duplicate_appearance() if appearance != null else CharacterAppearance.defaults()
	_preload_all_textures()
	_warm_render_cache()
	_apply_layers()


func sync_appearance_if_needed() -> void:
	var latest := GameState.get_character_appearance()
	if latest != null and _appearance.matches(latest):
		return
	refresh_appearance()


func refresh_appearance() -> void:
	_appearance = GameState.get_character_appearance()
	_last_transform_key = ""
	CharacterPartCatalog.clear_texture_cache()
	_preload_all_textures()
	_warm_render_cache()
	_apply_layers()


func set_sprite_height(height_px: float) -> void:
	var next_height := maxf(height_px, 1.0)
	if is_equal_approx(next_height, _sprite_height_px):
		return
	_sprite_height_px = next_height
	_last_transform_key = ""
	_update_transform()
	_update_ground_shadow()


func set_walking(walking: bool) -> void:
	if _is_walking == walking:
		return
	_is_walking = walking
	if walking:
		if _frame == CharacterPartCatalog.PREVIEW_FRAME:
			_walk_index = 0
			_walk_timer = 0.0
			_frame = WALK_FRAMES[0]
			_apply_frame_textures()
		_update_ground_shadow()
		return
	_walk_index = 0
	_walk_timer = 0.0
	if _frame != CharacterPartCatalog.PREVIEW_FRAME:
		_frame = CharacterPartCatalog.PREVIEW_FRAME
		_apply_frame_textures()
	_update_ground_shadow()


func set_walk_speed_scale(scale: float) -> void:
	_walk_speed_scale = maxf(scale, 0.25)


func is_walking() -> bool:
	return _is_walking


func get_walk_frame() -> int:
	return _frame


func set_render_facing(catalog_facing: String, flip_h: bool = false) -> void:
	var next_facing := CharacterPartCatalog.normalize_facing(catalog_facing)
	## Never remap front → left. Callers that need a mirrored front can pass
	## a real side facing or use texture flip explicitly.
	var use_flip := flip_h and not CharacterPartCatalog.is_side_facing(next_facing)
	if _catalog_facing == next_facing and _flip_h == use_flip:
		return
	_catalog_facing = next_facing
	_flip_h = use_flip
	_last_transform_key = ""
	_apply_layers()


func _process(delta: float) -> void:
	if _is_walking:
		var frame_duration := 1.0 / (WALK_CYCLE_HZ * _walk_speed_scale)
		_walk_timer += delta
		if _walk_timer >= frame_duration:
			_walk_timer = fmod(_walk_timer, frame_duration)
			_walk_index = (_walk_index + 1) % WALK_FRAMES.size()
			var next_frame: int = WALK_FRAMES[_walk_index]
			if next_frame != _frame:
				_frame = next_frame
				_apply_frame_textures()
	if _should_draw_ground_shadow():
		_update_ground_shadow()


func _should_draw_ground_shadow() -> bool:
	if not ground_shadow_enabled:
		return false
	if ground_shadow_walk_only:
		return _is_walking
	return true


func _ensure_ground_shadow() -> void:
	if _ground_shadow != null or not ground_shadow_enabled:
		return
	_ground_shadow_texture = _make_ground_shadow_texture()
	_ground_shadow = Sprite2D.new()
	_ground_shadow.name = GROUND_SHADOW_NODE_NAME
	_ground_shadow.texture = _ground_shadow_texture
	_ground_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_ground_shadow.centered = true
	_ground_shadow.z_index = -1
	add_child(_ground_shadow)
	move_child(_ground_shadow, 0)


func _make_ground_shadow_texture() -> ImageTexture:
	var size := Vector2i(32, 12)
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	var center := Vector2(float(size.x) * 0.5, float(size.y) * 0.5)
	var radius_x := float(size.x) * 0.5 - 1.0
	var radius_y := float(size.y) * 0.5 - 1.0
	for y in size.y:
		for x in size.x:
			var dx := (float(x) - center.x) / radius_x
			var dy := (float(y) - center.y) / radius_y
			var dist_sq := dx * dx + dy * dy
			if dist_sq > 1.0:
				continue
			var alpha := 1.0 - sqrt(dist_sq)
			image.set_pixel(x, y, Color(0.0, 0.0, 0.0, alpha * alpha))
	var texture := ImageTexture.create_from_image(image)
	return texture


func _ground_shadow_world_size() -> Vector2:
	var world_radius_x := _sprite_height_px * 0.28
	var world_radius_y := world_radius_x * 0.40
	if _is_walking:
		var step_weight := 1.0 if _frame == 1 or _frame == 3 else 0.35
		world_radius_x *= 1.0 + step_weight * 0.08
		world_radius_y *= 1.0 - step_weight * 0.06
	return Vector2(world_radius_x * 2.0, world_radius_y * 2.0)


func _update_ground_shadow() -> void:
	if _ground_shadow == null:
		return
	var show_shadow := _should_draw_ground_shadow()
	_ground_shadow.visible = show_shadow
	if not show_shadow:
		return
	var world_size := _ground_shadow_world_size()
	var scale_factor := maxf(absf(scale.x), 0.001)
	_ground_shadow.position = Vector2(0.0, 1.0 / scale_factor)
	_ground_shadow.scale = Vector2(
		world_size.x / (GROUND_SHADOW_TEX_SIZE.x * scale_factor),
		world_size.y / (GROUND_SHADOW_TEX_SIZE.y * scale_factor),
	)
	var alpha := ground_shadow_alpha
	if _is_walking:
		alpha = minf(ground_shadow_alpha + 0.06, 0.55)
	_ground_shadow.modulate = Color(1.0, 1.0, 1.0, alpha)


func _apply_layers() -> void:
	if _layers.is_empty():
		_build_layers()
	var layer_data_list := CharacterPartCatalog.resolve_layers(_appearance, _catalog_facing, _frame)
	var active_ids: Dictionary = {}
	for layer_data in layer_data_list:
		active_ids[layer_data.id] = true
	for layer_id: String in _layers:
		if not active_ids.has(layer_id):
			var inactive_layer: Sprite2D = _layers[layer_id]
			inactive_layer.visible = false
	_apply_all_layer_data(layer_data_list)
	_update_transform()


func _apply_frame_textures() -> void:
	if _layers.is_empty():
		_build_layers()
	var specs: Array = CharacterPartCatalog.layer_specs_for_facing(_catalog_facing, _appearance)
	var active_ids: Dictionary = {}
	for spec in specs:
		active_ids[str(spec.id)] = true
		if not CharacterPartCatalog.is_frame_dependent_kind(spec.kind):
			continue
		var layer_id: String = spec.id
		var layer: Sprite2D = _layers.get(layer_id)
		if layer == null:
			continue
		var path := CharacterPartCatalog.resolve_layer_path(_appearance, _catalog_facing, _frame, spec)
		var texture := CharacterPartCatalog.load_texture(path, _appearance)
		layer.texture = texture
		layer.visible = texture != null
	# Hide leftover layers from a previous facing (e.g. side-only pieces).
	for layer_id: String in _layers:
		if not active_ids.has(layer_id):
			(_layers[layer_id] as Sprite2D).visible = false
	_update_layer_offsets()


func _apply_all_layer_data(layer_data_list: Array) -> void:
	var ordered_layers: Array[Sprite2D] = []
	for layer_index in layer_data_list.size():
		var layer_data = layer_data_list[layer_index]
		var layer_id: String = layer_data.id
		var layer: Sprite2D = _layers.get(layer_id)
		if layer == null:
			continue
		# Keep z_index at 0 so clothing stays inside the player's draw unit for map Y-sort.
		# Stack order comes from child order instead.
		layer.z_index = 0
		ordered_layers.append(layer)
		var texture: Texture2D = layer_data.texture
		layer.texture = texture
		layer.visible = texture != null
		var tint: Color = layer_data.tint
		if _tint_layers.has(layer_id):
			_apply_layer_tint(layer, layer_id, tint, layer_data.get("tint_mode", _tint_modes.get(layer_id, "shader")))
	_reorder_layers_for_draw(ordered_layers)


func _reorder_layers_for_draw(ordered_layers: Array[Sprite2D]) -> void:
	var insert_at := 0
	if _ground_shadow != null and is_instance_valid(_ground_shadow) and _ground_shadow.get_parent() == self:
		_ground_shadow.z_index = -1
		move_child(_ground_shadow, 0)
		insert_at = 1
	for i in ordered_layers.size():
		var layer := ordered_layers[i]
		if layer.get_parent() != self:
			continue
		var target := insert_at + i
		if layer.get_index() != target:
			move_child(layer, target)


func _apply_layer_tint(layer: Sprite2D, layer_id: String, tint: Color, tint_mode: String) -> void:
	if tint_mode == "modulate":
		layer.material = null
		layer.self_modulate = tint
		return
	layer.self_modulate = Color.WHITE
	if _use_shader_tint:
		var tint_material: ShaderMaterial = _ensure_shader_material(layer)
		if _is_shader_ready(tint_material):
			tint_material.set_shader_parameter("tint_color", tint)
			return
	layer.self_modulate = tint


func _ensure_shader_material(layer: Sprite2D) -> ShaderMaterial:
	var tint_material := layer.material as ShaderMaterial
	if tint_material != null and _is_fill_tint_shader(tint_material.shader):
		return tint_material
	tint_material = FILL_TINT_MATERIAL.duplicate() as ShaderMaterial
	if not _is_shader_ready(tint_material):
		return null
	tint_material.set_shader_parameter("tint_color", Color.WHITE)
	layer.material = tint_material
	return tint_material


func _is_shader_ready(tint_material: ShaderMaterial) -> bool:
	if tint_material == null:
		return false
	var shader: Shader = tint_material.shader
	return shader != null and shader.code != ""


func _is_fill_tint_shader(shader: Shader) -> bool:
	return shader != null and shader.resource_path == "res://shaders/fill_tint.gdshader"


func _update_transform() -> void:
	var anchor_frame := _frame
	if CharacterPartCatalog.is_side_facing(_catalog_facing) and not _appearance.is_v2():
		anchor_frame = CharacterPartCatalog.PREVIEW_FRAME
	var frame_key := _frame if CharacterPartCatalog.is_side_facing(_catalog_facing) else 0
	var transform_key := "%s|%d|%d|%s|%.1f|%s" % [
		_catalog_facing, anchor_frame, frame_key, str(_flip_h), _sprite_height_px, _appearance.art_style,
	]
	if transform_key == _last_transform_key:
		return
	_last_transform_key = transform_key

	var reference := CharacterPartCatalog.reference_texture(_catalog_facing, anchor_frame, _appearance)
	if reference == null:
		return
	var tex_height := float(reference.get_height())
	if tex_height <= 0.0:
		return
	var scale_factor := _sprite_height_px / tex_height
	scale = Vector2(scale_factor, scale_factor)
	if _flip_h and not CharacterPartCatalog.is_side_facing(_catalog_facing):
		scale.x = -absf(scale_factor)
	else:
		scale.x = absf(scale_factor)
	position = Vector2.ZERO
	_apply_layer_offsets(tex_height)
	_update_ground_shadow()


func _apply_layer_offsets(tex_height: float) -> void:
	var foot_offset := Vector2(0.0, -tex_height * 0.5)
	for layer_id: String in _layers:
		var layer: Sprite2D = _layers[layer_id]
		layer.centered = true
		var clothing_nudge := CharacterPartCatalog.side_clothing_layer_offset(
			_appearance, _catalog_facing, _frame, layer_id
		)
		layer.offset = foot_offset + clothing_nudge


func _update_layer_offsets() -> void:
	var anchor_frame := _frame
	if CharacterPartCatalog.is_side_facing(_catalog_facing) and not _appearance.is_v2():
		anchor_frame = CharacterPartCatalog.PREVIEW_FRAME
	var reference := CharacterPartCatalog.reference_texture(_catalog_facing, anchor_frame, _appearance)
	if reference == null:
		return
	var tex_height := float(reference.get_height())
	if tex_height <= 0.0:
		return
	_apply_layer_offsets(tex_height)


func _shader_tint_available() -> bool:
	return _is_shader_ready(FILL_TINT_MATERIAL)


func _build_layers() -> void:
	var valid_ids: Dictionary = {}
	for spec in CharacterPartCatalog.ALL_LAYER_SPECS:
		valid_ids[spec.id] = true
	for child in get_children():
		if child is Sprite2D and not valid_ids.has(child.name):
			if child.name == GROUND_SHADOW_NODE_NAME:
				continue
			child.queue_free()
			_layers.erase(child.name)
			_tint_layers.erase(child.name)
			_tint_modes.erase(child.name)

	for layer_index in CharacterPartCatalog.ALL_LAYER_SPECS.size():
		var spec = CharacterPartCatalog.ALL_LAYER_SPECS[layer_index]
		var layer_id: String = spec.id
		if _layers.has(layer_id):
			_layers[layer_id].z_index = 0
			continue
		var layer := Sprite2D.new()
		layer.name = layer_id
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		layer.centered = true
		layer.z_index = 0
		var tint_key: String = spec.get("tint", "")
		if not tint_key.is_empty():
			_tint_layers[layer_id] = true
			_tint_modes[layer_id] = spec.get("tint_mode", "shader")
			if _tint_modes[layer_id] == "shader" and _use_shader_tint:
				var tint_material: ShaderMaterial = FILL_TINT_MATERIAL.duplicate()
				if tint_material.shader != null:
					tint_material.set_shader_parameter("tint_color", Color.WHITE)
					layer.material = tint_material
				else:
					_use_shader_tint = false
					layer.self_modulate = Color.WHITE
			else:
				layer.self_modulate = Color.WHITE
		add_child(layer)
		_layers[layer_id] = layer


func _preload_all_textures() -> void:
	CharacterPartCatalog.preload_appearance(_appearance)


func _warm_render_cache() -> void:
	var saved_facing := _catalog_facing
	var saved_flip := _flip_h
	var saved_frame := _frame
	var saved_walking := _is_walking
	if _warm_cache_depth == 0:
		_warm_cache_restore_visible = visible
		visible = false
	_warm_cache_depth += 1
	var facings := [
		CharacterPartCatalog.FACING_FRONT,
		CharacterPartCatalog.FACING_BACK,
		CharacterPartCatalog.FACING_LEFT,
		CharacterPartCatalog.FACING_RIGHT,
	]
	for facing in facings:
		_catalog_facing = facing
		_flip_h = false
		_frame = CharacterPartCatalog.PREVIEW_FRAME
		_last_transform_key = ""
		_apply_layers()
		for frame in [1, 2, 3]:
			_frame = frame
			_apply_frame_textures()
	_catalog_facing = saved_facing
	_flip_h = saved_flip
	_frame = saved_frame
	_is_walking = saved_walking
	_last_transform_key = ""
	_warm_cache_depth -= 1
	if _warm_cache_depth == 0:
		visible = _warm_cache_restore_visible
