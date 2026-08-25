class_name LayeredCharacterSprite
extends Node2D

const FILL_TINT_MATERIAL := preload("res://shaders/fill_tint_material.tres")
const PIXEL_OUTLINE_MATERIAL := preload("res://shaders/pixel_outline_material.tres")
const HUMAN_IDLE_HZ := 2.5
## Breath cycle step rate (playback list is ~21 steps ≈ 2.6s at 8 Hz).
const HUMAN_IDLE_BREATH_HZ := 8.0
const HUMAN_IDLE_BREATH_GAP_MIN := 0.9
const HUMAN_IDLE_BREATH_GAP_MAX := 2.6
const HUMAN_WALK_HZ := 25.0
const HUMAN_WAND_WAVE_HZ := 25.6
const GROUND_SHADOW_NODE_NAME := "ground_shadow"
const OUTLINE_ROOT_NAME := "silhouette_outline"
const GROUND_SHADOW_TEX_SIZE := Vector2(32.0, 12.0)
const DEFAULT_OUTLINE_COLOR := Color(0.34, 0.24, 0.16, 0.58)

@export var ground_shadow_enabled := true
@export var ground_shadow_walk_only := false
@export_range(0.05, 0.6, 0.01) var ground_shadow_alpha := 0.44
## Soft 1px rim drawn behind the whole layered stack (silhouette).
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
var _wand_wave_playing := false
## +1 = swinging up to peak, -1 = returning toward frame 1.
var _wand_wave_dir := 1
## True until the next peak is reached (fires on_peak once per upswing).
var _wand_wave_peak_armed := false
var _wand_wave_resume_pose := CharacterPartCatalog.FACING_SE
var _wand_wave_finished: Callable = Callable()
var _wand_wave_peak: Callable = Callable()
var _idle_breathing := false
var _idle_breath_step := 0
var _idle_breath_gap := 0.0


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
	## Fixed dark-brown rim for every skin tone (not derived from palette).
	set_silhouette_outline_color(DEFAULT_OUTLINE_COLOR)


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
	_human_pose = CharacterPartCatalog.normalize_facing(_human_pose, _appearance)
	_catalog_facing = _human_pose
	if not _is_walking:
		_human_stride = "idle"
	_anim = CharacterPartCatalog.human_body_anim(_human_stride)
	_frame = 1
	_head_frame = 1
	_idle_breathing = false
	_idle_breath_step = 0
	_schedule_idle_breath_gap()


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
	if _wand_wave_playing and stride != CharacterPartCatalog.ANIM_WAND_WAVE:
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
	_idle_breathing = false
	_idle_breath_step = 0
	_schedule_idle_breath_gap()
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
	## Closed-eye dashes are a tight opaque crop (not a 32×64 sheet). Pin their
	## center to the face anchor in the same texture-local space as body layers.
	## Parent scale already sizes the character — no extra 2× / display-height math.
	_sleepy_eyes.visible = true
	_sleepy_eyes.position = Vector2.ZERO
	_sleepy_eyes.scale = Vector2.ONE
	_sleepy_eyes.flip_h = _human_pose == CharacterPartCatalog.FACING_SE
	var reference := CharacterPartCatalog.reference_texture_human(
		_human_pose, _human_stride, _frame, _appearance
	)
	var tex_w := float(reference.get_width()) if reference != null else 32.0
	var tex_h := float(reference.get_height()) if reference != null else 64.0
	var bottom_pad := CharacterPartCatalog.texture_bottom_pad(reference) if reference != null else 0.0
	var foot_offset := Vector2(0.0, -tex_h * 0.5 + bottom_pad)
	var canvas_center := Vector2(tex_w * 0.5, tex_h * 0.5)
	var anchor := CharacterPartCatalog.human_face_anchor(
		_appearance, _human_pose, _human_stride, _frame
	)
	if anchor.is_finite():
		_sleepy_eyes.offset = foot_offset + (anchor - canvas_center)
	else:
		var eyes_rest_fallback := _layers.get("eyes_rest") as Sprite2D
		_sleepy_eyes.offset = eyes_rest_fallback.offset if eyes_rest_fallback != null else foot_offset
	var eyes_rest := _layers.get("eyes_rest") as Sprite2D
	if eyes_rest != null:
		_sleepy_eyes.z_index = maxi(eyes_rest.z_index + 1, 20)
		eyes_rest.visible = false
	if _layers.has("iris"):
		(_layers["iris"] as Sprite2D).visible = false
	var outline_eyes: Sprite2D = _outline_layers.get("eyes_rest") as Sprite2D
	if outline_eyes != null:
		outline_eyes.visible = false
	var outline_iris: Sprite2D = _outline_layers.get("iris") as Sprite2D
	if outline_iris != null:
		outline_iris.visible = false


func set_walking(walking: bool) -> void:
	if _wand_wave_playing:
		return
	if _is_walking == walking:
		return
	_is_walking = walking
	_walk_index = 0
	_walk_timer = 0.0
	_head_index = 0
	_head_timer = 0.0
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


func is_playing_wand_wave() -> bool:
	return _wand_wave_playing


func is_wand_wave_ascending() -> bool:
	return _wand_wave_playing and _wand_wave_dir > 0


func get_wand_wave_frame() -> int:
	return _frame if _wand_wave_playing else 0


func get_wand_wave_peak_frame() -> int:
	return CharacterPartCatalog.human_wand_wave_frame_count(_wand_wave_resume_pose)


## Start a wand wave from frame 1 ascending. `on_peak` fires each time the
## upswing hits the top frame (hoe / tool apply). `on_finished` when it rests.
func play_wand_wave(
	on_finished: Callable = Callable(),
	on_peak: Callable = Callable(),
) -> bool:
	if not _appearance.is_human():
		return false
	if _wand_wave_playing:
		return false
	_wand_wave_finished = on_finished
	_wand_wave_peak = on_peak
	_wand_wave_resume_pose = _human_pose
	_wand_wave_playing = true
	_wand_wave_dir = 1
	_wand_wave_peak_armed = true
	_is_walking = false
	_walk_timer = 0.0
	_human_stride = CharacterPartCatalog.ANIM_WAND_WAVE
	_catalog_facing = _human_pose
	_anim = CharacterPartCatalog.ANIM_WAND_WAVE
	_frame = 1
	_head_frame = 1
	_last_transform_key = ""
	_apply_layers()
	return true


## While descending (or resting on the peak), reverse to ascend again so rapid
## hoe taps can juggle the arm. Returns false if still in the required upswing.
func retrigger_wand_wave() -> bool:
	if not _wand_wave_playing:
		return false
	var peak := get_wand_wave_peak_frame()
	if _wand_wave_dir > 0 and _frame < peak:
		return false
	_wand_wave_dir = 1
	_wand_wave_peak_armed = true
	_walk_timer = 0.0
	return true


## Face a new direction mid-wave without resetting the swing frame.
func set_wand_wave_pose(pose: String) -> void:
	if not _wand_wave_playing:
		return
	var next := CharacterPartCatalog.normalize_facing(pose, _appearance)
	if next == _human_pose:
		return
	_human_pose = next
	_wand_wave_resume_pose = next
	_catalog_facing = next
	var peak := get_wand_wave_peak_frame()
	if _frame > peak:
		_frame = peak
	_last_transform_key = ""
	_apply_layers()


func _finish_wand_wave() -> void:
	_wand_wave_playing = false
	_wand_wave_dir = 1
	_wand_wave_peak_armed = false
	_human_pose = _wand_wave_resume_pose
	_human_stride = "idle"
	_anim = CharacterPartCatalog.ANIM_IDLE
	_frame = 1
	_head_frame = 1
	_last_transform_key = ""
	_apply_layers()
	_wand_wave_peak = Callable()
	var cb := _wand_wave_finished
	_wand_wave_finished = Callable()
	if cb.is_valid():
		cb.call()


func _fire_wand_wave_peak() -> void:
	if not _wand_wave_peak_armed:
		return
	_wand_wave_peak_armed = false
	var cb := _wand_wave_peak
	if cb.is_valid():
		cb.call()


func set_walk_speed_scale(speed_scale: float) -> void:
	_walk_speed_scale = maxf(speed_scale, 0.25)


func is_walking() -> bool:
	return _is_walking


func get_walk_frame() -> int:
	return _frame


func set_render_facing(catalog_facing: String, _unused_flip_h: bool = false) -> void:
	var next_facing := CharacterPartCatalog.normalize_facing(catalog_facing, _appearance)
	## Flip arg kept for call-site compat; human packs use authored SW/SE sheets.
	var mapped := CharacterPartCatalog.human_pose_stride_from_facing_anim(
		next_facing,
		CharacterPartCatalog.ANIM_WALK if _is_walking else CharacterPartCatalog.ANIM_IDLE,
	)
	set_human_state(str(mapped.pose), str(mapped.stride))


func _human_should_flip() -> bool:
	return CharacterPartCatalog.human_needs_flip(_human_pose, _human_stride)


func _process(delta: float) -> void:
	_process_human_anim(delta)
	if _should_draw_ground_shadow():
		_update_ground_shadow()


func _process_human_anim(delta: float) -> void:
	if _wand_wave_playing:
		_process_wand_wave(delta)
		return
	var body_anim := CharacterPartCatalog.human_body_anim(_human_stride)
	var composite := CharacterPartCatalog.human_is_composite_stride(_human_stride)
	if body_anim != _anim:
		_anim = body_anim
		_walk_index = 0
		_walk_timer = 0.0
		_head_index = 0
		_head_timer = 0.0
		_frame = 1
		_head_frame = 1
		_idle_breathing = false
		_idle_breath_step = 0
		_schedule_idle_breath_gap()
		_last_transform_key = ""
		_apply_layers()
		return
	if body_anim != CharacterPartCatalog.ANIM_WALK and _supports_idle_breath():
		_process_idle_breath(delta)
		return
	var body_hz := HUMAN_WALK_HZ if body_anim == CharacterPartCatalog.ANIM_WALK else HUMAN_IDLE_HZ
	var body_count := CharacterPartCatalog.human_frame_count(
		body_anim, _human_stride, _human_pose, _appearance
	)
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
		if composite:
			## Pin walk heads to idle frame 1 — bob comes from anchors, not eye swaps.
			_head_frame = 1
		else:
			_head_frame = _frame
	if dirty:
		_apply_frame_textures()


func _supports_idle_breath() -> bool:
	return CharacterPartCatalog.human_supports_idle_breath(_human_pose, _appearance)


func _schedule_idle_breath_gap() -> void:
	_idle_breath_gap = randf_range(HUMAN_IDLE_BREATH_GAP_MIN, HUMAN_IDLE_BREATH_GAP_MAX)


func _process_idle_breath(delta: float) -> void:
	## Stand on frame 1 most of the time; fairly often play one breath cycle.
	if not _idle_breathing:
		_idle_breath_gap -= delta
		if _frame != 1:
			_frame = 1
			_head_frame = 1
			_apply_frame_textures()
		if _idle_breath_gap > 0.0:
			return
		_idle_breathing = true
		_idle_breath_step = 0
		_walk_timer = 0.0
		var playback_start: Array[int] = CharacterPartCatalog.human_idle_breath_playback(_human_pose)
		var first: int = playback_start[0]
		if first != _frame:
			_frame = first
			_head_frame = first
			_apply_frame_textures()
		return
	var step_duration := 1.0 / (HUMAN_IDLE_BREATH_HZ * _walk_speed_scale)
	_walk_timer += delta
	if _walk_timer < step_duration:
		return
	_walk_timer = fmod(_walk_timer, step_duration)
	_idle_breath_step += 1
	var playback: Array[int] = CharacterPartCatalog.human_idle_breath_playback(_human_pose)
	if _idle_breath_step >= playback.size():
		_idle_breathing = false
		_idle_breath_step = 0
		_frame = 1
		_head_frame = 1
		_schedule_idle_breath_gap()
		_apply_frame_textures()
		return
	var next_frame: int = playback[_idle_breath_step]
	if next_frame != _frame:
		_frame = next_frame
		_head_frame = next_frame
		_apply_frame_textures()


func _process_wand_wave(delta: float) -> void:
	var peak := get_wand_wave_peak_frame()
	var step_duration := 1.0 / (HUMAN_WAND_WAVE_HZ * _walk_speed_scale)
	_walk_timer += delta
	if _walk_timer < step_duration:
		return
	_walk_timer = fmod(_walk_timer, step_duration)

	## Already on the peak and still ascending (retriggered on the top frame) —
	## apply the peak action and start back down without waiting another step.
	if _wand_wave_dir > 0 and _frame >= peak:
		_frame = peak
		_head_frame = 1
		_apply_frame_textures()
		_fire_wand_wave_peak()
		_wand_wave_dir = -1
		return

	var next_frame := _frame + _wand_wave_dir
	if _wand_wave_dir > 0:
		if next_frame >= peak:
			_frame = peak
			_head_frame = 1
			_apply_frame_textures()
			_fire_wand_wave_peak()
			_wand_wave_dir = -1
			return
	else:
		if next_frame <= 1:
			_frame = 1
			_head_frame = 1
			_apply_frame_textures()
			_finish_wand_wave()
			return

	_frame = next_frame
	_head_frame = 1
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
	return GroundShadow2D.make_texture(
		GROUND_SHADOW_TEX_SIZE.x,
		GROUND_SHADOW_TEX_SIZE.y,
		Color(0.0, 0.0, 0.0, 1.0),
		GroundShadow2D.DEFAULT_SMOOTHING,
	)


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
	_anim = CharacterPartCatalog.human_body_anim(_human_stride)
	var layer_data_list: Array = CharacterPartCatalog.resolve_human_state_layers(
		_appearance, _human_pose, _human_stride, _frame, _head_frame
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
	_apply_layers()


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
		var wand_mirror := bool(layer_data.get("wand_mirror", false))
		if CharacterPartCatalog.human_is_hair_layer(layer_id):
			layer.flip_h = hair_mirror != parent_flip
		elif CharacterPartCatalog.human_is_wand_layer(layer_id):
			layer.flip_h = wand_mirror != parent_flip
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
	var flip := _flip_h or _human_should_flip()
	var transform_key := "%s|%s|%d|%d|%s|%.1f|%s|%s" % [
		_human_pose, _human_stride, anchor_frame, _frame, str(flip), _sprite_height_px, _appearance.art_style, _appearance.body_type,
	]
	if transform_key == _last_transform_key:
		return
	_last_transform_key = transform_key

	var reference := CharacterPartCatalog.reference_texture_human(
		_human_pose, _human_stride, anchor_frame, _appearance
	)
	if reference == null:
		return
	var tex_height := float(reference.get_height())
	if tex_height <= 0.0:
		return
	# Canvas is 32x64 with large empty margins; plant from opaque feet, scale from
	# typical opaque content height for stable world size.
	var scale_basis := CharacterPartCatalog.HUMAN_CONTENT_HEIGHT_PX
	var bottom_pad := CharacterPartCatalog.texture_bottom_pad(reference)
	var scale_factor := _sprite_height_px / scale_basis
	scale = Vector2(scale_factor, scale_factor)
	if flip:
		scale.x = -absf(scale_factor)
	else:
		scale.x = absf(scale_factor)
	position = Vector2.ZERO
	_apply_layer_offsets(tex_height, bottom_pad)
	_update_ground_shadow()


func _side_walk_flatten_y(bottom_pad: float) -> float:
	## Side-walk art tucks 1px on the far-leg plant (frames 5–6). Planting from
	## those feet drops the whole body; hold the standing pad so neither step dips.
	if _human_stride != "side_l" and _human_stride != "side_r":
		return 0.0
	const STAND_PAD := 17.0
	return minf(0.0, STAND_PAD - bottom_pad)


func _apply_layer_offsets(tex_height: float, bottom_pad: float = 0.0) -> void:
	# Centered sprites put the canvas mid at the node; shift so opaque feet sit on y=0.
	var foot_offset := Vector2(0.0, -tex_height * 0.5 + bottom_pad + _side_walk_flatten_y(bottom_pad))
	var parent_flip := _flip_h or _human_should_flip()
	for layer_id: String in _layers:
		var layer: Sprite2D = _layers[layer_id]
		layer.centered = true
		var anchor_offset := CharacterPartCatalog.human_layer_anchor_offset(
			_appearance, _catalog_facing, _frame, layer_id, _anim, _human_stride
		)
		layer.offset = foot_offset + anchor_offset
		if CharacterPartCatalog.human_is_hair_layer(layer_id):
			var hair_mirror := CharacterPartCatalog.human_hair_wants_mirror(_human_pose, _human_stride)
			layer.flip_h = hair_mirror != parent_flip
		elif CharacterPartCatalog.human_is_wand_layer(layer_id):
			var wand_mirror := CharacterPartCatalog.human_hair_wants_mirror(_human_pose, _human_stride)
			layer.flip_h = wand_mirror != parent_flip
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
	var reference := CharacterPartCatalog.reference_texture_human(
		_human_pose, _human_stride, _frame, _appearance
	)
	if reference == null:
		return
	var tex_height := float(reference.get_height())
	if tex_height <= 0.0:
		return
	var bottom_pad := CharacterPartCatalog.texture_bottom_pad(reference)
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
		var idle_frames := CharacterPartCatalog.human_idle_frame_count(pose, _appearance)
		for frame: int in range(1, idle_frames + 1):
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
		var walk_frames := CharacterPartCatalog.human_frame_count(
			CharacterPartCatalog.ANIM_WALK, _human_stride, _human_pose, _appearance
		)
		for frame: int in range(1, walk_frames + 1):
			_frame = frame
			_head_frame = 1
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
