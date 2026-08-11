class_name CottagePet
extends Node2D

const BALL_DIAMETER := 22
const WANDER_SPEED := 28.0
const WANDER_RADIUS := 48.0
const IDLE_MIN := 2.0
const IDLE_MAX := 10.0
## Cat sit fidget plays occasionally while standing still.
const FIDGET_MIN := 1.0
const FIDGET_MAX := 6.0

var pet_id: String = ""
var pet_uid: String = ""
var pet_name: String = ""
var _ball_sprite: Sprite2D
var _anim_sprite: AnimatedSprite2D
var _feet_shadow: GroundShadow2D
var _idle_timer := 0.0
var _fidget_timer := 0.0
var _target: Vector2 = Vector2.ZERO
var _moving := false
var _facing_right := true
var _map_origin_tiles := Vector2i.ZERO
var _map_size_tiles := Vector2i(20, 24)
var _tile_size := 16
var _home: Vector2 = Vector2.ZERO
var _wander_radius := WANDER_RADIUS
var _tint := Color.WHITE
var _hangout_stump: Node2D = null
var _hangout_timer := 0.0
var _seeking_stump := false
var _climb_tween: Tween
var _climb_stump: Node2D = null
var _climb_side := -1.0
var _climb_going_up := true
var _climbing := false
const HANGOUT_CHANCE := 0.55
const HANGOUT_MIN := 5.0
const HANGOUT_MAX := 12.0
const HANGOUT_SEEK_RADIUS := 96.0
## Must cover the side arc stand (CLIMB_ARC_RADIUS from stump feet).
const HANGOUT_MOUNT_RANGE := 28.0
## Seconds to walk the stump rim up / down (no teleport snap).
const CLIMB_DURATION := 0.65


func _ready() -> void:
	## Feet at position — whole pet sorts as one unit with world props.
	y_sort_enabled = false
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_feet_shadow = GroundShadow2D.ensure_child(self, "FeetShadow")
	_ball_sprite = Sprite2D.new()
	_ball_sprite.name = "BallSprite"
	_ball_sprite.centered = true
	_ball_sprite.position = Vector2(0, -8)
	add_child(_ball_sprite)
	_anim_sprite = AnimatedSprite2D.new()
	_anim_sprite.name = "AnimSprite"
	_anim_sprite.centered = true
	_anim_sprite.position = Vector2(0, -10)
	_anim_sprite.visible = false
	_anim_sprite.animation_finished.connect(_on_anim_finished)
	add_child(_anim_sprite)
	_update_shadow(false)
	visible = false
	_refresh_map_bounds()
	_idle_timer = randf_range(IDLE_MIN, IDLE_MAX)
	_fidget_timer = randf_range(FIDGET_MIN, FIDGET_MAX)


func setup(id: String, spawn_pos: Vector2 = Vector2.INF, display_name: String = "", uid: String = "") -> void:
	pet_id = id
	pet_uid = uid
	pet_name = display_name.strip_edges()
	if pet_name.is_empty():
		pet_name = PetCatalog.display_name(pet_id)
	if not PetCatalog.is_valid(pet_id):
		visible = false
		return
	_apply_visual()
	_apply_tint()
	visible = true
	_refresh_map_bounds()
	if spawn_pos != Vector2.INF:
		position = spawn_pos
		_home = spawn_pos
	elif _home == Vector2.ZERO:
		_home = position
	_moving = false
	_idle_timer = randf_range(IDLE_MIN * 0.5, IDLE_MAX)
	_fidget_timer = randf_range(FIDGET_MIN * 0.5, FIDGET_MAX)
	_play_idle()


func configure_wander(home: Vector2, radius_px: float) -> void:
	_home = home
	_wander_radius = maxf(radius_px, 16.0)


func leave_hangout() -> void:
	_kill_climb_tween()
	_climbing = false
	_climb_stump = null
	_hangout_stump = null
	_hangout_timer = 0.0
	_seeking_stump = false
	_moving = false
	z_as_relative = true
	z_index = 5
	_idle_timer = randf_range(IDLE_MIN, IDLE_MAX)
	_update_shadow(false)
	_play_idle()


func is_hanging_out() -> bool:
	return _hangout_stump != null and is_instance_valid(_hangout_stump)


func is_climbing_stump() -> bool:
	return _climbing


func set_tint(tint: Color) -> void:
	_tint = tint
	_apply_tint()


func _apply_tint() -> void:
	## Tint the body art; keep the ground shadow neutral black.
	if _anim_sprite != null:
		_anim_sprite.modulate = _tint
	if _ball_sprite != null:
		_ball_sprite.modulate = _tint


func clear() -> void:
	pet_id = ""
	pet_uid = ""
	pet_name = ""
	visible = false
	_moving = false
	_hangout_stump = null
	_seeking_stump = false
	if _anim_sprite != null:
		_anim_sprite.stop()
		_anim_sprite.visible = false
	if _ball_sprite != null:
		_ball_sprite.visible = false


func _apply_visual() -> void:
	var frames := PetCatalog.sprite_frames(pet_id)
	if frames != null:
		_ball_sprite.visible = false
		_anim_sprite.visible = true
		_anim_sprite.sprite_frames = frames
		_anim_sprite.centered = true
		match pet_id:
			PetCatalog.PET_CAT:
				## Frames are cropped + ground-aligned; 50% of native pixel size.
				_anim_sprite.scale = Vector2(0.5, 0.5)
			PetCatalog.PET_TOAD:
				_anim_sprite.scale = Vector2(0.5, 0.5)
			_:
				_anim_sprite.scale = Vector2.ONE
		_plant_anim_feet()
		_update_shadow(false)
		return
	_anim_sprite.visible = false
	_anim_sprite.stop()
	_ball_sprite.visible = true
	_ball_sprite.texture = PetCatalog.make_ball_texture(PetCatalog.body_color(pet_id), BALL_DIAMETER)
	_ball_sprite.position = Vector2(0, -8)
	_update_shadow(false)


func _plant_anim_feet() -> void:
	## Place the sprite so the bottom of the current frame sits on the feet/shadow.
	if _anim_sprite == null or _anim_sprite.sprite_frames == null:
		return
	var anim := String(_anim_sprite.animation)
	if anim.is_empty() or not _anim_sprite.sprite_frames.has_animation(anim):
		anim = PetCatalog.ANIM_IDLE
	if not _anim_sprite.sprite_frames.has_animation(anim):
		return
	var frame_i := maxi(_anim_sprite.frame, 0)
	var tex := _anim_sprite.sprite_frames.get_frame_texture(anim, frame_i)
	if tex == null:
		tex = _anim_sprite.sprite_frames.get_frame_texture(anim, 0)
	if tex == null:
		return
	var half_h := float(tex.get_height()) * absf(_anim_sprite.scale.y) * 0.5
	_anim_sprite.position = Vector2(0.0, -half_h)


func _physics_process(delta: float) -> void:
	if not visible or pet_id.is_empty():
		return
	if _climbing:
		return
	if is_hanging_out():
		_update_hangout(delta)
		return
	if _moving:
		var to_target := _target - position
		var dist := to_target.length()
		if dist <= 1.5:
			_snap_if_clear(_target)
			_moving = false
			if _seeking_stump and _try_mount_nearby_stump(true):
				return
			if _try_mount_nearby_stump(false):
				return
			_seeking_stump = false
			_idle_timer = randf_range(IDLE_MIN, IDLE_MAX)
			_fidget_timer = randf_range(FIDGET_MIN, FIDGET_MAX)
			_update_shadow(false)
			_play_idle()
			return
		var step := to_target.normalized() * WANDER_SPEED * delta
		if step.length() > dist:
			step = to_target
		_set_facing(step.x)
		var map_root := _forest_map_root()
		var next := ForestTileCollision.resolve_move(map_root, position, step)
		if next.distance_squared_to(position) < 0.01:
			## Blocked by world collision — stop and pick a new path.
			_moving = false
			_seeking_stump = false
			_idle_timer = randf_range(0.4, 1.2)
			_fidget_timer = randf_range(FIDGET_MIN, FIDGET_MAX)
			_update_shadow(false)
			_play_idle()
			return
		position = next
		_clamp_to_map()
		## If seeking a stump, start the rim climb once close enough.
		if _seeking_stump and _try_mount_nearby_stump(true):
			return
		_update_shadow(true)
		_play_move_anim()
		return

	_update_idle_anim(delta)
	_idle_timer -= delta
	if _idle_timer > 0.0:
		return
	if randf() < HANGOUT_CHANCE and _seek_stump_hangout():
		return
	_seeking_stump = false
	_pick_wander_target()
	_moving = true
	_set_facing(_target.x - position.x)
	_update_shadow(true)
	_play_move_anim()


func _snap_if_clear(point: Vector2) -> void:
	var map_root := _forest_map_root()
	if map_root != null and ForestTileCollision.is_blocked(map_root, point):
		return
	position = point


func _update_hangout(delta: float) -> void:
	_update_idle_anim(delta)
	_hangout_timer -= delta
	if _hangout_timer > 0.0:
		return
	_dismount_stump()


func _seek_stump_hangout() -> bool:
	var stump := _find_nearby_stump()
	if stump == null:
		return false
	## Forest-local coords (same space as pet.position / stump.position).
	var approach := _stump_approach_pos(stump)
	if position.distance_to(stump.position) <= HANGOUT_MOUNT_RANGE:
		return _mount_stump(stump)
	_seeking_stump = true
	_target = approach
	_moving = true
	_set_facing(_target.x - position.x)
	_update_shadow(true)
	_play_move_anim()
	return true


func _try_mount_nearby_stump(force: bool = false) -> bool:
	var stump := _find_nearby_stump()
	if stump == null:
		return false
	if position.distance_to(stump.position) > HANGOUT_MOUNT_RANGE:
		return false
	if not force and not _seeking_stump and randf() > HANGOUT_CHANCE:
		return false
	return _mount_stump(stump)


func _stump_approach_pos(stump: Node2D) -> Vector2:
	var map_root := _forest_map_root()
	## Quarter-arc starts at the stump's left (preferred) or right side.
	var candidates := [
		_stump_arc_start(stump, -1.0),
		_stump_arc_start(stump, 1.0),
		stump.position + DecorCatalog.PET_APPROACH_OFFSET,
		stump.position + Vector2(0.0, 22.0),
	]
	for candidate_v in candidates:
		var candidate: Vector2 = candidate_v
		if map_root == null or not ForestTileCollision.is_blocked(map_root, candidate, 4.0, 2.0, stump):
			return _clamp_point(candidate)
	return _clamp_point(candidates[0])


func _climb_arc_radius() -> float:
	return absf(DecorCatalog.PET_SIT_OFFSET.y)


func _stump_arc_start(stump: Node2D, side: float) -> Vector2:
	## Left/right point at stump-feet height — start of the quarter rim arc.
	var s := -1.0 if side < 0.0 else 1.0
	return stump.position + Vector2(s * _climb_arc_radius(), 0.0)



func _find_nearby_stump() -> Node2D:
	var map_root := _forest_map_root()
	if map_root == null:
		return null
	var manager := map_root.get_node_or_null("DecorManager")
	if manager != null and manager.has_method("get_nearby_sit_stump"):
		## Use forest-local position — ForestTwo is scaled, so global dist is wrong.
		return manager.call("get_nearby_sit_stump", position, HANGOUT_SEEK_RADIUS) as Node2D
	return null


func _mount_stump(stump: Node2D) -> bool:
	if stump == null or not stump.has_method("get_pet_slot") or _climbing:
		return false
	var slot := stump.call("get_pet_slot") as Node2D
	if slot == null:
		return false
	## One pet per stump for now.
	for child in slot.get_children():
		if child is CottagePet:
			return false
	_begin_climb(stump, true)
	return true


func _dismount_stump() -> void:
	if _climbing:
		return
	if not is_hanging_out():
		_hangout_stump = null
		return
	_begin_climb(_hangout_stump, false)


func _begin_climb(stump: Node2D, going_up: bool) -> void:
	if stump == null or not is_instance_valid(stump):
		return
	_kill_climb_tween()
	_climbing = true
	_climb_going_up = going_up
	_seeking_stump = false
	_moving = false
	_climb_stump = stump
	var sit := _stump_sit_pos(stump)
	## Prefer left-side quarter arc; use right if left is blocked.
	_climb_side = -1.0
	var land := _stump_arc_start(stump, _climb_side)
	var map_root := _forest_map_root()
	if map_root != null and ForestTileCollision.is_blocked(map_root, land, 4.0, 2.0, stump):
		_climb_side = 1.0
		land = _stump_arc_start(stump, _climb_side)
		if ForestTileCollision.is_blocked(map_root, land, 4.0, 2.0, stump):
			land = _clamp_point(stump.position + Vector2(0.0, 22.0))
	if going_up:
		## Plant at the side stand, then ride the quarter rim onto the top.
		position = land
	else:
		## Leave PetSlot into forest space, keep world seat, then arc down to the side.
		_reparent_to_forest_pets(sit)
		position = sit
		_hangout_stump = null
		_hangout_timer = 0.0
	z_as_relative = true
	z_index = 5
	_play_move_anim()
	_climb_tween = create_tween()
	_climb_tween.set_parallel(false)
	_climb_tween.tween_method(
		func(t: float) -> void:
			_apply_quarter_arc_path(stump, t),
		0.0,
		1.0,
		CLIMB_DURATION,
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if going_up:
		_climb_tween.finished.connect(_finish_climb_up.bind(stump), CONNECT_ONE_SHOT)
	else:
		_climb_tween.finished.connect(_finish_climb_down.bind(land), CONNECT_ONE_SHOT)


func _apply_quarter_arc_path(stump: Node2D, t: float) -> void:
	if stump == null or not is_instance_valid(stump):
		return
	## Quarter circle centered on stump feet:
	## left (-R,0) → top (0,-R), or mirrored from the right.
	var center := stump.position
	var radius := _climb_arc_radius()
	var a_side: float
	var a_top: float
	if _climb_side < 0.0:
		a_side = PI
		a_top = PI + PI * 0.5 ## 3π/2 → up in Y-down cos/sin
	else:
		a_side = 0.0
		a_top = -PI * 0.5
	var angle := lerpf(a_side, a_top, t) if _climb_going_up else lerpf(a_top, a_side, t)
	var prev := position
	position = center + Vector2(cos(angle), sin(angle)) * radius
	_set_facing(position.x - prev.x)
	## Shadow full at the side, lighter on the top face.
	var groundness := 1.0 - t if _climb_going_up else t
	if _feet_shadow != null:
		var size := GroundShadow2D.pet_size(_pet_body_width_px(), true)
		size *= lerpf(0.35, 1.0, groundness)
		var alpha := GroundShadow2D.walk_alpha() * lerpf(0.2, 1.0, groundness)
		_feet_shadow.apply_size(size, alpha, GroundShadow2D.PET_CONTACT_NUDGE_FRAC)
	_play_move_anim()


func _finish_climb_up(stump: Node2D) -> void:
	_climbing = false
	_climb_tween = null
	if stump == null or not is_instance_valid(stump) or not stump.has_method("get_pet_slot"):
		_climb_stump = null
		_play_idle()
		return
	var slot := stump.call("get_pet_slot") as Node2D
	if slot == null:
		_climb_stump = null
		_play_idle()
		return
	for child in slot.get_children():
		if child is CottagePet and child != self:
			## Seat taken while climbing — drop back to the approach.
			position = _stump_approach_pos(stump)
			_climb_stump = null
			_update_shadow(false)
			_play_idle()
			return
	var parent_node := get_parent()
	if parent_node != null:
		parent_node.remove_child(self)
	slot.add_child(self)
	## Sit between stem and topper via PetSlot, on the light top face.
	z_as_relative = true
	z_index = 0
	position = Vector2.ZERO
	_hangout_stump = stump
	_hangout_timer = randf_range(HANGOUT_MIN, HANGOUT_MAX)
	_climb_stump = null
	_update_shadow(false)
	_play_idle()


func _finish_climb_down(land: Vector2) -> void:
	_climbing = false
	_climb_tween = null
	_climb_stump = null
	_hangout_stump = null
	_hangout_timer = 0.0
	_seeking_stump = false
	position = land
	z_as_relative = true
	z_index = 5
	_clamp_to_map()
	_update_shadow(false)
	_play_idle()
	_idle_timer = randf_range(IDLE_MIN, IDLE_MAX)


func _stump_sit_pos(stump: Node2D) -> Vector2:
	if stump != null and stump.has_method("get_sit_world_position"):
		return stump.call("get_sit_world_position") as Vector2
	return stump.position + DecorCatalog.PET_SIT_OFFSET if stump != null else position


func _reparent_to_forest_pets(world_pos: Vector2) -> void:
	var map_root := _forest_map_root()
	var pet_root := map_root.get_node_or_null("CottagePets") if map_root != null else null
	var slot_parent := get_parent()
	if slot_parent != null:
		slot_parent.remove_child(self)
	if pet_root != null:
		pet_root.add_child(self)
	elif map_root != null:
		map_root.add_child(self)
	position = world_pos


func _kill_climb_tween() -> void:
	if _climb_tween != null and is_instance_valid(_climb_tween):
		_climb_tween.kill()
	_climb_tween = null


func _update_idle_anim(delta: float) -> void:
	if not PetCatalog.uses_sprite_art(pet_id) or _anim_sprite == null or not _anim_sprite.visible:
		return
	if pet_id != PetCatalog.PET_CAT:
		return
	if _anim_sprite.animation == PetCatalog.ANIM_IDLE_FIDGET and _anim_sprite.is_playing():
		return
	_fidget_timer -= delta
	if _fidget_timer > 0.0:
		return
	_fidget_timer = randf_range(FIDGET_MIN, FIDGET_MAX)
	if _anim_sprite.sprite_frames != null and _anim_sprite.sprite_frames.has_animation(PetCatalog.ANIM_IDLE_FIDGET):
		_anim_sprite.play(PetCatalog.ANIM_IDLE_FIDGET)
		_plant_anim_feet()
		_update_shadow(false)


func _on_anim_finished() -> void:
	if _moving:
		return
	if _anim_sprite.animation == PetCatalog.ANIM_IDLE_FIDGET:
		_play_idle()


func _play_idle() -> void:
	if not _anim_sprite.visible or _anim_sprite.sprite_frames == null:
		return
	if _anim_sprite.sprite_frames.has_animation(PetCatalog.ANIM_IDLE):
		_anim_sprite.play(PetCatalog.ANIM_IDLE)
		_plant_anim_feet()
		_update_shadow(false)


func _play_move_anim() -> void:
	if not _anim_sprite.visible or _anim_sprite.sprite_frames == null:
		return
	var anim := PetCatalog.ANIM_WALK
	if pet_id == PetCatalog.PET_TOAD:
		anim = PetCatalog.ANIM_JUMP
	if not _anim_sprite.sprite_frames.has_animation(anim):
		return
	if _anim_sprite.animation != anim or not _anim_sprite.is_playing():
		_anim_sprite.play(anim)
		_plant_anim_feet()


func _set_facing(dx: float) -> void:
	if absf(dx) < 0.05:
		return
	_facing_right = dx > 0.0
	if _anim_sprite != null:
		_anim_sprite.flip_h = not _facing_right


func _pick_wander_target() -> void:
	var map_root := _forest_map_root()
	for _attempt in range(12):
		var angle := randf() * TAU
		var dist := randf_range(12.0, _wander_radius)
		var candidate := _clamp_point(_home + Vector2(cos(angle), sin(angle)) * dist)
		if map_root != null and ForestTileCollision.is_blocked(map_root, candidate):
			continue
		_target = candidate
		return
	## Stay put rather than walking into a blocked cell.
	_target = position


func _forest_map_root() -> Node2D:
	var n: Node = get_parent()
	while n != null:
		if n.has_method("get_map_size_tiles") or n.get_node_or_null("Ground") != null:
			return n as Node2D
		n = n.get_parent()
	return get_parent() as Node2D


func _refresh_map_bounds() -> void:
	var clearing := _forest_map_root()
	if clearing == null:
		return
	if clearing.has_method("get_walkable_rect_tiles"):
		var rect: Rect2i = clearing.call("get_walkable_rect_tiles") as Rect2i
		_map_origin_tiles = rect.position
		_map_size_tiles = rect.size
	else:
		_map_origin_tiles = Vector2i.ZERO
		if clearing.has_method("get_map_origin_tiles"):
			_map_origin_tiles = clearing.call("get_map_origin_tiles") as Vector2i
		if clearing.has_method("get_map_size_tiles"):
			_map_size_tiles = clearing.get_map_size_tiles()
	if clearing.has_method("get_tile_size"):
		_tile_size = int(clearing.get_tile_size())


func _clamp_to_map() -> void:
	position = _clamp_point(position)


func _clamp_point(point: Vector2) -> Vector2:
	var origin_x := float(_map_origin_tiles.x * _tile_size)
	var origin_y := float(_map_origin_tiles.y * _tile_size)
	var map_w := float(_map_size_tiles.x * _tile_size)
	var map_h := float(_map_size_tiles.y * _tile_size)
	var margin := 10.0
	point.x = clampf(point.x, origin_x + margin, origin_x + map_w - margin)
	point.y = clampf(point.y, origin_y + margin, origin_y + map_h - margin)
	return point


func _update_shadow(walking: bool) -> void:
	if _feet_shadow == null:
		_feet_shadow = GroundShadow2D.ensure_child(self, "FeetShadow")
	if _feet_shadow == null:
		return
	var size := GroundShadow2D.pet_size(_pet_body_width_px(), walking)
	var alpha := GroundShadow2D.walk_alpha() if walking else GroundShadow2D.idle_alpha()
	_feet_shadow.apply_size(size, alpha, GroundShadow2D.PET_CONTACT_NUDGE_FRAC)


func _pet_body_width_px() -> float:
	if _anim_sprite != null and _anim_sprite.visible and _anim_sprite.sprite_frames != null:
		var anim := String(_anim_sprite.animation)
		if anim.is_empty() or not _anim_sprite.sprite_frames.has_animation(anim):
			anim = PetCatalog.ANIM_IDLE
		if _anim_sprite.sprite_frames.has_animation(anim):
			var tex := _anim_sprite.sprite_frames.get_frame_texture(anim, 0)
			if tex != null:
				return float(tex.get_width()) * absf(_anim_sprite.scale.x)
	return float(BALL_DIAMETER)
