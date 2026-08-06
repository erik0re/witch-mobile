class_name LayeredCharacterSprite
extends Node2D

const FILL_TINT_MATERIAL := preload("res://shaders/fill_tint_material.tres")
const PIXEL_OUTLINE_MATERIAL := preload("res://shaders/pixel_outline_material.tres")
const WALK_FRAMES := [1, 2, 3, 2]
const WALK_CYCLE_HZ := 12.0
const HUMAN_IDLE_HZ := 2.5
const HUMAN_WALK_HZ := 10.0
const GROUND_SHADOW_NODE_NAME := "ground_shadow"
const OUTLINE_ROOT_NAME := "silhouette_outline"
const GROUND_SHADOW_TEX_SIZE := Vector2(32.0, 12.0)
const DEFAULT_OUTLINE_COLOR := Color(0.28, 0.16, 0.08, 1.0)

@export var ground_shadow_enabled := true
@export var ground_shadow_walk_only := false
@export_range(0.05, 0.6, 0.01) var ground_shadow_alpha := 0.44
## 1px dark-brown rim drawn behind the whole layered stack (silhouette).
@export var silhouette_outline_enabled := true
@export var silhouette_outline_color := DEFAULT_OUTLINE_COLOR

var _layers: Dictionary = {}
var _outline_layers: Dictionary = {} ## layer_id -> Sprite2D (outline-only twins)
var _outline_root: Node2D
var _outline_material: ShaderMaterial
var _ground_shadow: Sprite2D
var _ground_shadow_texture: ImageTexture
var _tint_layers: Dictionary = {}
var _tint_modes: Dictionary = {}
var _use_shader_tint := true
var _appearance := CharacterAppearance.defaults()
var _catalog_facing := CharacterPartCatalog.FACING_SE
var _human_pose := CharacterPartCatalog.FACING_SE
var _human_stride := "idle"
var _anim := CharacterPartCatalog.ANIM_IDLE
var _flip_h := false
var _frame := 1
var _head_frame := 1
var _walk_index := 0
var _walk_timer := 0.0
var _head_index := 0
var _head_timer := 0.0
var _is_walking := false
var _walk_speed_scale := 1.0
var _sprite_height_px := 32.0
var _last_transform_key := ""
var _warm_cache_depth := 0
var _warm_cache_restore_visible := true
var _sleepy := false
var _sleepy_eyes: Sprite2D


func _ready() -> void:
	## Parent (CottagePlayer) owns world Y-sort from the feet; never deep-sort layers.
	y_sort_enabled = false
	z_as_relative = true
	_use_shader_tint = _shader_tint_available()
	if ground_shadow_enabled:
		_ensure_ground_shadow()
	_ensure_outline_root()
	_build_layers()
	_ensure_sleepy_eyes()
	set_process(true)
	_update_ground_shadow()


func set_silhouette_outline_enabled(enabled: bool) -> void:
	if silhouette_outline_enabled == enabled:
		return
	silhouette_outline_enabled = enabled
	if _outline_root != null:
		_outline_root.visible = enabled
	if enabled:
		_ensure_outline_root()
		_build_layers()
		_apply_layers()


func set_silhouette_outline_color(color: Color) -> void:
	silhouette_outline_color = color
	if _outline_material != null:
		_outline_material.set_shader_parameter("outline_color", color)


func _sync_outline_color_from_skin() -> void:
	if _appearance == null:
		return
	var outline := CharacterColorPalettes.skin_outline_color(_appearance.skin_color_index)
	set_silhouette_outline_color(outline)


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
	_reset_anim_state_for_style()
	_preload_all_textures()
	_warm_render_cache()
	_sync_outline_color_from_skin()
	_apply_layers()


func sync_appearance_if_needed() -> void:
	var latest := GameState.get_character_appearance()
	if latest != null and _appearance.matches(latest):
		return
	refresh_appearance()


func refresh_appearance() -> void:
	_appearance = GameState.get_character_appearance()
	_last_transform_key = ""
	_reset_anim_state_for_style()
	CharacterPartCatalog.clear_texture_cache()
	_preload_all_textures()
	_warm_render_cache()
	_sync_outline_color_from_skin()
	_apply_layers()


func _reset_anim_state_for_style() -> void:
	_walk_index = 0
	_walk_timer = 0.0
	_head_index = 0
	_head_timer = 0.0
	if _appearance.is_human():
		_human_pose = CharacterPartCatalog.normalize_facing(_human_pose, _appearance)
		_catalog_facing = _human_pose
		if not _is_walking:
			_human_stride = "idle"
		_anim = CharacterPartCatalog.human_body_anim(_human_stride)
		_frame = 1
		_head_frame = 1
	else:
		_catalog_facing = CharacterPartCatalog.normalize_facing(
			_catalog_facing if not CharacterPartCatalog.is_diagonal_facing(_catalog_facing)
			else CharacterPartCatalog.FACING_FRONT,
			_appearance,
		)
		_anim = CharacterPartCatalog.ANIM_IDLE
		_frame = CharacterPartCatalog.PREVIEW_FRAME if not _is_walking else WALK_FRAMES[0]


func set_sprite_height(height_px: float) -> void:
	var next_height := maxf(height_px, 1.0)
	if is_equal_approx(next_height, _sprite_height_px):
		return
	_sprite_height_px = next_height
	_last_transform_key = ""
	_update_transform()
	_update_ground_shadow()


func set_human_state(pose: String, stride: String) -> void:
	if not _appearance.is_human():
		return
	var next_pose := CharacterPartCatalog.normalize_facing(pose, _appearance)
	var next_stride := stride if not stride.is_empty() else "idle"
	var canonical := CharacterPartCatalog.human_canonicalize_pose_stride(next_pose, next_stride)
	next_pose = str(canonical.pose)
	next_stride = str(canonical.stride)
	if _human_pose == next_pose and _human_stride == next_stride and _catalog_facing == next_pose:
		_refresh_sleepy_overlay()
		return
	_human_pose = next_pose
	_human_stride = next_stride
	_catalog_facing = next_pose
	_anim = CharacterPartCatalog.human_body_anim(_human_stride)
	_flip_h = false
	_walk_index = 0
	_walk_timer = 0.0
	_head_index = 0
	_head_timer = 0.0
	_frame = 1
	_head_frame = 1
	_last_transform_key = ""
	_apply_layers()
	_refresh_sleepy_overlay()


func set_sleepy(enabled: bool) -> void:
	if _sleepy == enabled:
		_refresh_sleepy_overlay()
		return
	_sleepy = enabled
	_refresh_sleepy_overlay()


func is_sleepy() -> bool:
	return _sleepy


func _ensure_sleepy_eyes() -> void:
	if _sleepy_eyes != null:
		return
	_sleepy_eyes = Sprite2D.new()
	_sleepy_eyes.name = "SleepyEyes"
	_sleepy_eyes.centered = true
	_sleepy_eyes.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sleepy_eyes.texture = EmoteCatalog.sleepy_eyes_texture()
	_sleepy_eyes.z_index = 20
	_sleepy_eyes.visible = false
	add_child(_sleepy_eyes)


func _refresh_sleepy_overlay() -> void:
	_ensure_sleepy_eyes()
	var side := CharacterPartCatalog.is_side_facing(_human_pose) or CharacterPartCatalog.is_side_facing(_catalog_facing)
	if not _sleepy or not _appearance.is_human() or not side:
		_sleepy_eyes.visible = false
		## Do not re-enable eyes_rest/iris here — back/NW views intentionally hide them
		## in _apply_layers, and leftover textures would otherwise show on the hood.
		return
	## Closed-eye dashes for SW art; flip for SE.
	_sleepy_eyes.visible = true
	_sleepy_eyes.flip_h = _human_pose == CharacterPartCatalog.FACING_SE
	_sleepy_eyes.position = Vector2(1.0 if _sleepy_eyes.flip_h else -1.0, -_sprite_height_px * 0.58)
	## Art is a tiny closed-eye dash pair — scale up so it reads on the head.
	_sleepy_eyes.scale = Vector2(2.0, 2.0)
	if _layers.has("eyes_rest"):
		(_layers["eyes_rest"] as Sprite2D).visible = false
	if _layers.has("iris"):
		(_layers["iris"] as Sprite2D).visible = false
	var outline_eyes: Sprite2D = _outline_layers.get("eyes_rest") as Sprite2D
	if outline_eyes != null:
		outline_eyes.visible = false
	var outline_iris: Sprite2D = _outline_layers.get("iris") as Sprite2D
	if outline_iris != null:
		outline_iris.visible = false


func set_walking(walking: bool) -> void:
	if _is_walking == walking:
		return
	_is_walking = walking
	_walk_index = 0
	_walk_timer = 0.0
	_head_index = 0
	_head_timer = 0.0
	if _appearance.is_human():
		if not walking:
			_human_stride = "idle"
		_anim = CharacterPartCatalog.human_body_anim(_human_stride)
		_frame = 1
		_head_frame = 1
		_last_transform_key = ""
		# When starting to walk, pose/stride is applied just before via set_human_state.
		if walking and _human_stride == "idle":
			_update_ground_shadow()
			return
		_apply_layers()
		_update_ground_shadow()
		return
	if walking:
		if _frame == CharacterPartCatalog.PREVIEW_FRAME:
			_frame = WALK_FRAMES[0]
			_apply_frame_textures()
		_update_ground_shadow()
		return
	if _frame != CharacterPartCatalog.PREVIEW_FRAME:
		_frame = CharacterPartCatalog.PREVIEW_FRAME
		_apply_frame_textures()
	_update_ground_shadow()


func set_walk_speed_scale(speed_scale: float) -> void:
	_walk_speed_scale = maxf(speed_scale, 0.25)


func is_walking() -> bool:
	return _is_walking


func get_walk_frame() -> int:
	return _frame


func set_render_facing(catalog_facing: String, flip_h: bool = false) -> void:
	var next_facing := CharacterPartCatalog.normalize_facing(catalog_facing, _appearance)
	## Never remap front → left. Callers that need a mirrored front can pass
	## a real side facing or use texture flip explicitly.
	var use_flip := flip_h and not CharacterPartCatalog.is_side_facing(next_facing)
	if _appearance.is_human():
		var mapped := CharacterPartCatalog.human_pose_stride_from_facing_anim(
			next_facing,
			CharacterPartCatalog.ANIM_WALK if _is_walking else CharacterPartCatalog.ANIM_IDLE,
		)
		set_human_state(str(mapped.pose), str(mapped.stride))
		return
	if _catalog_facing == next_facing and _flip_h == use_flip:
		return
	_catalog_facing = next_facing
	_flip_h = use_flip
	_last_transform_key = ""
	_apply_layers()


func _human_should_flip() -> bool:
	if not _appearance.is_human():
		return false
	return CharacterPartCatalog.human_needs_flip(_human_pose, _human_stride)


func _process(delta: float) -> void:
	if _appearance.is_human():
		_process_human_anim(delta)
	elif _is_walking:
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


func _process_human_anim(delta: float) -> void:
	var body_anim := CharacterPartCatalog.human_body_anim(_human_stride)
	var head_anim := CharacterPartCatalog.human_head_anim(_human_stride)
	var composite := CharacterPartCatalog.human_is_composite_stride(_human_stride)
	if body_anim != _anim:
		_anim = body_anim
		_walk_index = 0
		_walk_timer = 0.0
		_head_index = 0
		_head_timer = 0.0
		_frame = 1
		_head_frame = 1
		_last_transform_key = ""
		_apply_layers()
		return
	var body_hz := HUMAN_WALK_HZ if body_anim == CharacterPartCatalog.ANIM_WALK else HUMAN_IDLE_HZ
	var body_count := CharacterPartCatalog.human_frame_count(body_anim)
	var body_duration := 1.0 / (body_hz * _walk_speed_scale)
	var dirty := false
	_walk_timer += delta
	if _walk_timer >= body_duration:
		_walk_timer = fmod(_walk_timer, body_duration)
		_walk_index = (_walk_index + 1) % body_count
		var next_body := _walk_index + 1
		if next_body != _frame:
			_frame = next_body
			dirty = true
		if not composite:
			_head_frame = _frame
	if composite:
		var head_count := CharacterPartCatalog.human_frame_count(head_anim)
		var head_duration := 1.0 / (HUMAN_IDLE_HZ * _walk_speed_scale)
		_head_timer += delta
		if _head_timer >= head_duration:
			_head_timer = fmod(_head_timer, head_duration)
			_head_index = (_head_index + 1) % head_count
			var next_head := _head_index + 1
			if next_head != _head_frame:
				_head_frame = next_head
				dirty = true
	if dirty:
		_apply_frame_textures()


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
	var layer_data_list: Array
	if _appearance.is_human():
		_anim = CharacterPartCatalog.human_body_anim(_human_stride)
		layer_data_list = CharacterPartCatalog.resolve_human_state_layers(
			_appearance, _human_pose, _human_stride, _frame, _head_frame
		)
	else:
		layer_data_list = CharacterPartCatalog.resolve_layers(
			_appearance, _catalog_facing, _frame, _anim
		)
	var active_ids: Dictionary = {}
	for layer_data in layer_data_list:
		active_ids[layer_data.id] = true
	for layer_id: String in _layers:
		if not active_ids.has(layer_id):
			var inactive_layer: Sprite2D = _layers[layer_id]
			inactive_layer.visible = false
			var inactive_outline: Sprite2D = _outline_layers.get(layer_id) as Sprite2D
			if inactive_outline != null:
				inactive_outline.visible = false
	_apply_all_layer_data(layer_data_list)
	_update_transform()
	_refresh_sleepy_overlay()


func _apply_frame_textures() -> void:
	if _appearance.is_human():
		_apply_layers()
		return
	if _layers.is_empty():
		_build_layers()
	var specs: Array = CharacterPartCatalog.layer_specs_for_facing(_catalog_facing, _appearance, _anim)
	var active_ids: Dictionary = {}
	for spec in specs:
		active_ids[str(spec.id)] = true
		if not CharacterPartCatalog.is_frame_dependent_kind(spec.kind):
			continue
		var layer_id: String = spec.id
		var layer: Sprite2D = _layers.get(layer_id)
		if layer == null:
			continue
		var path := CharacterPartCatalog.resolve_layer_path(
			_appearance, _catalog_facing, _frame, spec, _anim
		)
		var texture := CharacterPartCatalog.load_texture(path, _appearance)
		layer.texture = texture
		layer.visible = texture != null
	# Hide leftover layers from a previous facing (e.g. side-only pieces).
	for layer_id: String in _layers:
		if not active_ids.has(layer_id):
			(_layers[layer_id] as Sprite2D).visible = false
			var leftover_outline: Sprite2D = _outline_layers.get(layer_id) as Sprite2D
			if leftover_outline != null:
				leftover_outline.visible = false
	_update_layer_offsets()
	_update_transform()


func _apply_all_layer_data(layer_data_list: Array) -> void:
	var ordered_layers: Array[Sprite2D] = []
	for layer_index in layer_data_list.size():
		var layer_data = layer_data_list[layer_index]
		var layer_id: String = layer_data.id
		var layer: Sprite2D = _layers.get(layer_id)
		if layer == null:
			continue
		# Keep z_index at 0 / relative so clothing stays inside the player's feet Y-sort unit.
		# Stack order comes from child order instead.
		layer.z_index = 0
		layer.z_as_relative = true
		layer.y_sort_enabled = false
		ordered_layers.append(layer)
		var texture: Texture2D = layer_data.texture
		layer.texture = texture
		layer.visible = texture != null
		var tint: Color = layer_data.tint
		if _tint_layers.has(layer_id):
			_apply_layer_tint(layer, layer_id, tint, layer_data.get("tint_mode", _tint_modes.get(layer_id, "shader")))
		var hair_mirror := bool(layer_data.get("hair_mirror", false))
		var parent_flip := _flip_h or _human_should_flip()
		if CharacterPartCatalog.human_is_hair_layer(layer_id):
			layer.flip_h = hair_mirror != parent_flip
		elif (
			_appearance.is_human()
			and CharacterPartCatalog.human_is_composite_stride(_human_stride)
			and parent_flip
			and CharacterPartCatalog.human_is_head_layer(layer_id)
		):
			# Counter-flip NW idle head so parent left-flip doesn't turn it into NE.
			layer.flip_h = true
		else:
			layer.flip_h = false
		_sync_outline_layer(layer_id, layer)
	_reorder_layers_for_draw(ordered_layers)


func _sync_outline_layer(layer_id: String, layer: Sprite2D) -> void:
	if not silhouette_outline_enabled:
		return
	_ensure_outline_root()
	var outline: Sprite2D = _outline_layers.get(layer_id) as Sprite2D
	if outline == null:
		outline = _make_outline_sprite(layer_id)
		_outline_root.add_child(outline)
		_outline_layers[layer_id] = outline
	outline.texture = layer.texture
	outline.visible = layer.visible and layer.texture != null
	outline.centered = layer.centered
	outline.offset = layer.offset
	outline.flip_h = layer.flip_h
	outline.flip_v = layer.flip_v


func _reorder_layers_for_draw(ordered_layers: Array[Sprite2D]) -> void:
	var insert_at := 0
	if _ground_shadow != null and is_instance_valid(_ground_shadow) and _ground_shadow.get_parent() == self:
		_ground_shadow.z_index = -1
		move_child(_ground_shadow, 0)
		insert_at = 1
	if (
		silhouette_outline_enabled
		and _outline_root != null
		and is_instance_valid(_outline_root)
		and _outline_root.get_parent() == self
	):
		_outline_root.visible = true
		_outline_root.z_index = 0
		move_child(_outline_root, insert_at)
		insert_at += 1
		## Keep outline twin order matching fill stack so covered edges stay covered.
		for i in ordered_layers.size():
			var fill := ordered_layers[i]
			var outline: Sprite2D = _outline_layers.get(fill.name) as Sprite2D
			if outline == null or outline.get_parent() != _outline_root:
				continue
			var outline_target := i
			if outline.get_index() != outline_target:
				_outline_root.move_child(outline, outline_target)
	elif _outline_root != null:
		_outline_root.visible = false
	for i in ordered_layers.size():
		var layer := ordered_layers[i]
		if layer.get_parent() != self:
			continue
		var target := insert_at + i
		if layer.get_index() != target:
			move_child(layer, target)


func _apply_layer_tint(layer: Sprite2D, _layer_id: String, tint: Color, tint_mode: String) -> void:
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
	if not _appearance.is_human() and CharacterPartCatalog.is_side_facing(_catalog_facing) and not _appearance.is_v2():
		anchor_frame = CharacterPartCatalog.PREVIEW_FRAME
	var flip := _flip_h or _human_should_flip()
	var frame_key := _frame if CharacterPartCatalog.is_side_facing(_catalog_facing) or _appearance.is_human() else 0
	var facing_key := _human_pose if _appearance.is_human() else _catalog_facing
	var stride_key := _human_stride if _appearance.is_human() else _anim
	var body_key := _appearance.body_type if _appearance.is_human() else ""
	var transform_key := "%s|%s|%d|%d|%s|%.1f|%s|%s" % [
		facing_key, stride_key, anchor_frame, frame_key, str(flip), _sprite_height_px, _appearance.art_style, body_key,
	]
	if transform_key == _last_transform_key:
		return
	_last_transform_key = transform_key

	var reference: Texture2D
	if _appearance.is_human():
		reference = CharacterPartCatalog.reference_texture_human(
			_human_pose, _human_stride, anchor_frame, _appearance
		)
	else:
		reference = CharacterPartCatalog.reference_texture(
			_catalog_facing, anchor_frame, _appearance, _anim
		)
	if reference == null:
		return
	var tex_height := float(reference.get_height())
	if tex_height <= 0.0:
		return
	var scale_basis := tex_height
	var bottom_pad := 0.0
	if _appearance.is_human():
		# Canvas is 32x64 with large empty margins; plant from opaque feet, scale from
		# short-body content size so Tall (+4px) actually appears taller in world.
		scale_basis = CharacterPartCatalog.HUMAN_CONTENT_HEIGHT_PX
		bottom_pad = CharacterPartCatalog.texture_bottom_pad(reference)
	var scale_factor := _sprite_height_px / scale_basis
	scale = Vector2(scale_factor, scale_factor)
	if flip:
		scale.x = -absf(scale_factor)
	else:
		scale.x = absf(scale_factor)
	position = Vector2.ZERO
	_apply_layer_offsets(tex_height, bottom_pad)
	_update_ground_shadow()


func _apply_layer_offsets(tex_height: float, bottom_pad: float = 0.0) -> void:
	# Centered sprites put the canvas mid at the node; shift so opaque feet sit on y=0.
	var foot_offset := Vector2(0.0, -tex_height * 0.5 + bottom_pad)
	var parent_flip := _flip_h or _human_should_flip()
	for layer_id: String in _layers:
		var layer: Sprite2D = _layers[layer_id]
		layer.centered = true
		var clothing_nudge := CharacterPartCatalog.side_clothing_layer_offset(
			_appearance, _catalog_facing, _frame, layer_id, _anim, _human_stride
		)
		layer.offset = foot_offset + clothing_nudge
		if _appearance.is_human():
			if CharacterPartCatalog.human_is_hair_layer(layer_id):
				var hair_mirror := CharacterPartCatalog.human_hair_wants_mirror(_human_pose, _human_stride)
				layer.flip_h = hair_mirror != parent_flip
			elif (
				CharacterPartCatalog.human_is_composite_stride(_human_stride)
				and parent_flip
				and CharacterPartCatalog.human_is_head_layer(layer_id)
			):
				layer.flip_h = true
			else:
				layer.flip_h = false
		_sync_outline_layer(layer_id, layer)


func _update_layer_offsets() -> void:
	var anchor_frame := _frame
	if not _appearance.is_human() and CharacterPartCatalog.is_side_facing(_catalog_facing) and not _appearance.is_v2():
		anchor_frame = CharacterPartCatalog.PREVIEW_FRAME
	var reference: Texture2D
	if _appearance.is_human():
		reference = CharacterPartCatalog.reference_texture_human(
			_human_pose, _human_stride, anchor_frame, _appearance
		)
	else:
		reference = CharacterPartCatalog.reference_texture(
			_catalog_facing, anchor_frame, _appearance, _anim
		)
	if reference == null:
		return
	var tex_height := float(reference.get_height())
	if tex_height <= 0.0:
		return
	var bottom_pad := CharacterPartCatalog.texture_bottom_pad(reference) if _appearance.is_human() else 0.0
	_apply_layer_offsets(tex_height, bottom_pad)


func _shader_tint_available() -> bool:
	return _is_shader_ready(FILL_TINT_MATERIAL)


func _ensure_outline_root() -> void:
	if _outline_root != null and is_instance_valid(_outline_root):
		_outline_root.visible = silhouette_outline_enabled
		if _outline_material != null:
			_outline_material.set_shader_parameter("outline_color", silhouette_outline_color)
		return
	if _outline_material == null:
		_outline_material = PIXEL_OUTLINE_MATERIAL.duplicate() as ShaderMaterial
		if _outline_material != null:
			_outline_material.set_shader_parameter("outline_color", silhouette_outline_color)
			_outline_material.set_shader_parameter("outline_only", true)
	_outline_root = Node2D.new()
	_outline_root.name = OUTLINE_ROOT_NAME
	_outline_root.y_sort_enabled = false
	_outline_root.z_index = 0
	_outline_root.visible = silhouette_outline_enabled
	add_child(_outline_root)
	var insert_at := 1 if _ground_shadow != null and is_instance_valid(_ground_shadow) else 0
	move_child(_outline_root, insert_at)


func _make_outline_sprite(layer_id: String) -> Sprite2D:
	var outline := Sprite2D.new()
	outline.name = "outline_%s" % layer_id
	outline.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	outline.centered = true
	outline.y_sort_enabled = false
	outline.z_index = 0
	outline.material = _outline_material
	return outline


func _build_layers() -> void:
	var valid_ids: Dictionary = {}
	for spec in CharacterPartCatalog.ALL_LAYER_SPECS:
		valid_ids[spec.id] = true
	for child in get_children():
		if child.name == GROUND_SHADOW_NODE_NAME or child.name == OUTLINE_ROOT_NAME:
			continue
		if child is Sprite2D and not valid_ids.has(child.name):
			child.queue_free()
			_layers.erase(child.name)
			_tint_layers.erase(child.name)
			_tint_modes.erase(child.name)

	if silhouette_outline_enabled:
		_ensure_outline_root()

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
		layer.y_sort_enabled = false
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
		if silhouette_outline_enabled:
			var outline := _make_outline_sprite(layer_id)
			_outline_root.add_child(outline)
			_outline_layers[layer_id] = outline


func _preload_all_textures() -> void:
	CharacterPartCatalog.preload_appearance(_appearance)


func _warm_render_cache() -> void:
	var saved_facing := _catalog_facing
	var saved_pose := _human_pose
	var saved_stride := _human_stride
	var saved_flip := _flip_h
	var saved_frame := _frame
	var saved_head := _head_frame
	var saved_walking := _is_walking
	var saved_anim := _anim
	if _warm_cache_depth == 0:
		_warm_cache_restore_visible = visible
		visible = false
	_warm_cache_depth += 1
	if _appearance.is_human():
		_is_walking = false
		for pose: String in [
			CharacterPartCatalog.FACING_HUMAN_FRONT,
			CharacterPartCatalog.FACING_HUMAN_BACK,
			CharacterPartCatalog.FACING_SE,
			CharacterPartCatalog.FACING_SW,
		]:
			_human_pose = pose
			_human_stride = "idle"
			_catalog_facing = pose
			_flip_h = false
			_frame = 1
			_head_frame = 1
			_last_transform_key = ""
			_apply_layers()
			for frame: int in range(1, CharacterPartCatalog.HUMAN_IDLE_FRAME_COUNT + 1):
				_frame = frame
				_head_frame = frame
				_apply_frame_textures()
		_is_walking = true
		for entry: Dictionary in [
			{"pose": CharacterPartCatalog.FACING_HUMAN_FRONT, "stride": "front"},
			{"pose": CharacterPartCatalog.FACING_HUMAN_BACK, "stride": "back"},
			{"pose": CharacterPartCatalog.FACING_SE, "stride": "side_r"},
			{"pose": CharacterPartCatalog.FACING_SW, "stride": "side_l"},
		]:
			_human_pose = str(entry.pose)
			_human_stride = str(entry.stride)
			_catalog_facing = _human_pose
			_flip_h = false
			_frame = 1
			_head_frame = 1
			_last_transform_key = ""
			_apply_layers()
			for frame: int in range(1, CharacterPartCatalog.HUMAN_WALK_FRAME_COUNT + 1):
				_frame = frame
				_head_frame = 1
				_apply_frame_textures()
	else:
		var facings: Array[String] = [
			CharacterPartCatalog.FACING_FRONT,
			CharacterPartCatalog.FACING_BACK,
			CharacterPartCatalog.FACING_LEFT,
			CharacterPartCatalog.FACING_RIGHT,
		]
		for facing: String in facings:
			_catalog_facing = facing
			_flip_h = false
			_frame = CharacterPartCatalog.PREVIEW_FRAME
			_last_transform_key = ""
			_apply_layers()
			for frame: int in [1, 2, 3]:
				_frame = frame
				_apply_frame_textures()
	_catalog_facing = saved_facing
	_human_pose = saved_pose
	_human_stride = saved_stride
	_flip_h = saved_flip
	_frame = saved_frame
	_head_frame = saved_head
	_is_walking = saved_walking
	_anim = saved_anim
	_last_transform_key = ""
	_apply_layers()
	_warm_cache_depth -= 1
	if _warm_cache_depth == 0:
		visible = _warm_cache_restore_visible
