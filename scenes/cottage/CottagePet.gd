class_name CottagePet
extends Node2D

const _DARKING_SCRIPT := preload("res://scripts/pets/DarkingSprite.gd")
const _HAT_CATALOG := preload("res://scripts/pets/PetHatCatalog.gd")
const PET_ART_SCALE := 0.75
const BALL_DIAMETER := 22
## First opaque row of the darking quad art (32px canvas).
const DARKING_ART_TOP := 8.0
const WANDER_SPEED := 28.0
const WANDER_RADIUS := 48.0
const IDLE_MIN := 2.0
const IDLE_MAX := 10.0
## Cat sit fidget plays occasionally while standing still.
const FIDGET_MIN := 1.0
const FIDGET_MAX := 6.0
const DARKING_JUMP_SFX_PATH := "res://assets/audio/sfx/darking_jump_bubble.wav"
const DARKING_JUMP_SFX_NODE := "DarkingJumpSfx"

var pet_id: String = ""
var pet_uid: String = ""
var pet_name: String = ""
var _ball_sprite: Sprite2D
var _anim_sprite: AnimatedSprite2D
var _darking
var _hat_anchor: Node2D
var _hat_sprite: Sprite2D
var _hat_id: String = ""
var _emote_bubble: NpcSpeechBubble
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
## Stump we're walking toward (kept so we can bail if it fills up mid-walk).
var _seek_target_stump: Node2D = null
## Vacant stump — walking to the left enter zone before the jump starts.
var _mount_pending_stump: Node2D = null
## After a failed / abandoned stump visit, don't immediately re-seek.
var _stump_cooldown := 0.0
var _climb_tween: Tween
var _climb_stump: Node2D = null
var _climb_going_up := true
var _climbing := false
var _jump_from := Vector2.ZERO
var _jump_to := Vector2.ZERO
var _jump_vx := 0.0
var _jump_vy0 := 0.0
var _jump_g := 0.0
const HANGOUT_CHANCE := 0.55
const HANGOUT_MIN := 5.0
const HANGOUT_MAX := 12.0
const HANGOUT_SEEK_RADIUS := 96.0
## Must cover the left enter zone used while walking up to a free stump.
const HANGOUT_MOUNT_RANGE := 28.0
## Close enough to the enter/exit stand to start the jump (no teleport).
const CLIMB_RIM_ARRIVE := 2.5
## Seconds for the hop onto / off the stump.
const CLIMB_DURATION := 0.7
## Extra pixels the apex sits above the higher of takeoff / landing.
const JUMP_ARC_EXTRA := 22.0
const STUMP_COOLDOWN_MIN := 8.0
const STUMP_COOLDOWN_MAX := 14.0


func _ready() -> void:
	## Feet at position — whole pet sorts as one unit with world props.
	## Parent CottagePets is already on the world Y-sort band (z=5); keep relative 0.
	y_sort_enabled = false
	z_as_relative = true
	z_index = 0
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
	_darking = _DARKING_SCRIPT.new()
	_darking.name = "DarkingSprite"
	_darking.visible = false
	add_child(_darking)
	_hat_anchor = Node2D.new()
	_hat_anchor.name = "HatAnchor"
	add_child(_hat_anchor)
	_hat_sprite = Sprite2D.new()
	_hat_sprite.name = "HatSprite"
	_hat_sprite.centered = false
	_hat_sprite.visible = false
	_hat_sprite.z_as_relative = true
	_hat_sprite.z_index = 2
	_hat_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hat_anchor.add_child(_hat_sprite)
	_update_shadow(false)
	_setup_emote_bubble()
	visible = false
	_refresh_map_bounds()
	_idle_timer = randf_range(IDLE_MIN, IDLE_MAX)
	_fidget_timer = randf_range(FIDGET_MIN, FIDGET_MAX)
	GameState.pet_hat_changed.connect(_on_pet_hat_changed)


func _setup_emote_bubble() -> void:
	_emote_bubble = NpcSpeechBubble.new()
	_emote_bubble.name = "EmoteBubble"
	_emote_bubble.visible = false
	_emote_bubble.set_anchor_y(-36.0)
	add_child(_emote_bubble)


## Same heart-eyes bubble the witch uses, shown beside this pet.
func show_emote(emote_id: String, duration_sec: float = 5.0) -> void:
	if _emote_bubble == null:
		_setup_emote_bubble()
	_emote_bubble.position.x = 10.0
	_emote_bubble.show_emote(emote_id, duration_sec)


func _on_pet_hat_changed(uid: String) -> void:
	if not pet_uid.is_empty() and uid == pet_uid:
		set_hat(GameState.get_pet_hat(uid))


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
	_place_hat()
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
	_clear_stump_intent()
	_moving = false
	_restore_world_sort_z()
	_idle_timer = randf_range(IDLE_MIN, IDLE_MAX)
	_update_shadow(false)
	_play_idle()


func is_hanging_out() -> bool:
	return _hangout_stump != null and is_instance_valid(_hangout_stump)


func get_climb_stump() -> Node2D:
	return _climb_stump if _climbing and is_instance_valid(_climb_stump) else null


func get_seek_target_stump() -> Node2D:
	## Reserve while approaching, walking to the rim, or climbing.
	if _mount_pending_stump != null and is_instance_valid(_mount_pending_stump):
		return _mount_pending_stump
	return _seek_target_stump if _seeking_stump and is_instance_valid(_seek_target_stump) else null


func get_hangout_stump() -> Node2D:
	return _hangout_stump if is_hanging_out() else null


func contains_screen_point(screen_pos: Vector2) -> bool:
	## Only the drawn pixels count, so a tap on art behind the pet reaches that art.
	if _hat_sprite != null and _sprite_hits(_hat_sprite, screen_pos):
		return true
	if _darking != null and _darking.visible:
		for child in _darking.get_children():
			var spr := child as Sprite2D
			if spr != null and _sprite_hits(spr, screen_pos):
				return true
		return false
	if _anim_sprite != null and _anim_sprite.visible and _anim_sprite.sprite_frames != null:
		var anim := String(_anim_sprite.animation)
		if anim.is_empty() or not _anim_sprite.sprite_frames.has_animation(anim):
			return false
		var tex := _anim_sprite.sprite_frames.get_frame_texture(anim, _anim_sprite.frame)
		return _texture_hits(
			_anim_sprite,
			tex,
			_anim_sprite.centered,
			_anim_sprite.offset,
			_anim_sprite.flip_h,
			_anim_sprite.flip_v,
			screen_pos
		)
	return _sprite_hits(_ball_sprite, screen_pos)


func _sprite_hits(sprite: Sprite2D, screen_pos: Vector2) -> bool:
	if sprite == null or not sprite.visible or sprite.texture == null:
		return false
	return _texture_hits(sprite, sprite.texture, sprite.centered, sprite.offset, sprite.flip_h, sprite.flip_v, screen_pos)


func _texture_hits(
	node: Node2D,
	tex: Texture2D,
	centered: bool,
	offset: Vector2,
	flip_h: bool,
	flip_v: bool,
	screen_pos: Vector2
) -> bool:
	if node == null or tex == null:
		return false
	var local := node.get_global_transform_with_canvas().affine_inverse() * screen_pos
	local -= offset
	var size := tex.get_size()
	if centered:
		local += size * 0.5
	if flip_h:
		local.x = size.x - local.x
	if flip_v:
		local.y = size.y - local.y
	var x := int(floor(local.x))
	var y := int(floor(local.y))
	if x < 0 or y < 0 or x >= int(size.x) or y >= int(size.y):
		return false
	var img := _alpha_image(tex)
	if img == null:
		return false
	return img.get_pixel(x, y).a >= 0.1


static var _alpha_images: Dictionary = {}


static func _alpha_image(tex: Texture2D) -> Image:
	var key := tex.get_instance_id()
	if _alpha_images.has(key):
		return _alpha_images[key] as Image
	var atlas := tex as AtlasTexture
	var img: Image = null
	if atlas != null and atlas.atlas != null:
		var full := atlas.atlas.get_image()
		if full != null:
			if full.is_compressed():
				full.decompress()
			img = full.get_region(Rect2i(atlas.region))
	else:
		img = tex.get_image()
		if img != null and img.is_compressed():
			img.decompress()
	_alpha_images[key] = img
	return img


## Local y of the top of the pet's art (feet are at 0), from the idle pose so
## it doesn't jump between animation frames.
func visual_top_local() -> float:
	if _darking != null and _darking.visible:
		return -(_DARKING_SCRIPT.FEET_Y - DARKING_ART_TOP) * PET_ART_SCALE
	if _anim_sprite != null and _anim_sprite.visible and _anim_sprite.sprite_frames != null:
		var frames := _anim_sprite.sprite_frames
		if frames.has_animation(PetCatalog.ANIM_IDLE) and frames.get_frame_count(PetCatalog.ANIM_IDLE) > 0:
			var tex := frames.get_frame_texture(PetCatalog.ANIM_IDLE, 0)
			if tex != null:
				return -float(tex.get_height()) * absf(_anim_sprite.scale.y)
	return _ball_sprite.position.y - BALL_DIAMETER * 0.5


## Roughly the drawn body, which is much smaller than the tap box.
func body_rect_screen() -> Rect2:
	var top_left := get_global_transform_with_canvas() * Vector2(-10.0, -22.0)
	var bottom_right := get_global_transform_with_canvas() * Vector2(10.0, 2.0)
	return Rect2(top_left, bottom_right - top_left).abs()


func talk_hit_rect_screen() -> Rect2:
	var top_left := get_global_transform_with_canvas() * Vector2(-16.0, -38.0)
	var bottom_right := get_global_transform_with_canvas() * Vector2(16.0, 6.0)
	return Rect2(top_left, bottom_right - top_left).abs()


func set_hat(hat_id: String) -> void:
	_hat_id = hat_id.strip_edges()
	if _hat_sprite == null:
		return
	if _hat_id.is_empty() or not _HAT_CATALOG.can_wear(_hat_id):
		_hat_id = ""
		_hat_sprite.texture = null
		_hat_sprite.visible = false
		return
	_hat_sprite.texture = _HAT_CATALOG.load_texture(_hat_id)
	_hat_sprite.visible = _hat_sprite.texture != null
	_place_hat()


func _apply_tint() -> void:
	## Tint the body art; keep the ground shadow neutral black.
	if _anim_sprite != null:
		_anim_sprite.modulate = _tint
	if _ball_sprite != null:
		_ball_sprite.modulate = _tint
	if _darking != null:
		_darking.set_body_tint(_tint)


func clear() -> void:
	pet_id = ""
	pet_uid = ""
	set_hat("")
	pet_name = ""
	visible = false
	_moving = false
	_hangout_stump = null
	_clear_stump_intent()
	if _anim_sprite != null:
		_anim_sprite.stop()
		_anim_sprite.visible = false
	if _ball_sprite != null:
		_ball_sprite.visible = false
	if _darking != null:
		_darking.visible = false
		_darking.set_process(false)


func _apply_visual() -> void:
	if PetCatalog.is_darking(pet_id):
		_ball_sprite.visible = false
		_anim_sprite.visible = false
		_anim_sprite.stop()
		if _darking == null:
			_darking = _DARKING_SCRIPT.new()
			_darking.name = "DarkingSprite"
			add_child(_darking)
		_darking.setup(PetCatalog.darking_variant(pet_id))
		_darking.set_moving(false)
		_apply_body_scale()
		_update_shadow(false)
		_place_hat()
		return
	if _darking != null:
		_darking.visible = false
		_darking.set_process(false)
	var frames := PetCatalog.sprite_frames(pet_id)
	if frames != null:
		_ball_sprite.visible = false
		_anim_sprite.visible = true
		_anim_sprite.sprite_frames = frames
		_anim_sprite.centered = true
		match pet_id:
			PetCatalog.PET_CAT, PetCatalog.PET_TOAD:
				_anim_sprite.scale = Vector2(PET_ART_SCALE, PET_ART_SCALE)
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
	_place_hat()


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
	_place_hat()


func _apply_body_scale() -> void:
	if _darking == null:
		return
	_darking.scale = Vector2(
		PET_ART_SCALE if _facing_right else -PET_ART_SCALE,
		PET_ART_SCALE
	)


func _sync_hat_anchor() -> void:
	if _hat_anchor == null:
		return
	var point: Vector2 = _HAT_CATALOG.hat_anchor(pet_id) * PET_ART_SCALE
	if not _facing_right:
		point.x = -point.x
	_hat_anchor.position = point
	_hat_anchor.scale = Vector2(PET_ART_SCALE, PET_ART_SCALE)


func _place_hat() -> void:
	if _hat_sprite == null or not _hat_sprite.visible:
		return
	_sync_hat_anchor()
	## Origin = opaque sit point, then scale.x flips around that — not the canvas edge.
	var sit: Vector2 = _HAT_CATALOG.sit_offset(_hat_id)
	var fit: float = _HAT_CATALOG.wear_scale(_hat_id)
	_hat_sprite.centered = false
	_hat_sprite.position = Vector2.ZERO
	_hat_sprite.offset = sit
	_hat_sprite.flip_h = false
	_hat_sprite.scale = Vector2(fit if _facing_right else -fit, fit)


func _physics_process(delta: float) -> void:
	if not visible or pet_id.is_empty():
		return
	if _climbing:
		return
	if is_hanging_out():
		_update_hangout(delta)
		return
	if _stump_cooldown > 0.0:
		_stump_cooldown = maxf(0.0, _stump_cooldown - delta)
	if _moving:
		var reserved := get_seek_target_stump()
		## Seat filled (or claimed) while walking over — pick a new walk target.
		if reserved != null and not _stump_has_vacancy(reserved):
			_abandon_stump(reserved)
			return
		var to_target := _target - position
		var dist := to_target.length()
		if dist <= 1.5:
			_arrive_at_walk_target()
			return
		var step := to_target.normalized() * WANDER_SPEED * delta
		if step.length() > dist:
			step = to_target
		_set_facing(step.x)
		var map_root := _forest_map_root()
		var from := _map_feet(map_root)
		var next := ForestTileCollision.resolve_move(
			map_root,
			from,
			step,
			ForestTileCollision.DEFAULT_RADIUS,
			ForestTileCollision.DEFAULT_RADIUS_Y,
			self,
		)
		if next.distance_squared_to(from) < 0.01:
			## Blocked — reroute; never teleport out of a pocket.
			if reserved != null:
				_abandon_stump(reserved)
				return
			_moving = false
			_idle_timer = randf_range(0.4, 1.2)
			_fidget_timer = randf_range(FIDGET_MIN, FIDGET_MAX)
			_update_shadow(false)
			_play_idle()
			return
		_set_map_feet(map_root, next)
		_clamp_to_map()
		## Close enough to mount: walk to the left enter zone, then jump on.
		if _seeking_stump and _try_start_mount(_seek_target_stump):
			return
		if _mount_pending_stump != null and position.distance_to(_target) <= CLIMB_RIM_ARRIVE:
			_arrive_at_walk_target()
			return
		_update_shadow(true)
		_play_move_anim()
		return

	_update_idle_anim(delta)
	_idle_timer -= delta
	if _idle_timer > 0.0:
		return
	if _stump_cooldown <= 0.0 and randf() < HANGOUT_CHANCE and _seek_stump_hangout():
		return
	_clear_stump_intent()
	_pick_wander_target()
	_moving = true
	_set_facing(_target.x - position.x)
	_update_shadow(true)
	_play_move_anim()


func _arrive_at_walk_target() -> void:
	_snap_if_clear(_target)
	_moving = false
	if _mount_pending_stump != null:
		var stump := _mount_pending_stump
		_mount_pending_stump = null
		if _stump_has_vacancy(stump):
			var land := _pick_enter_land(stump)
			if land.is_finite() and position.distance_to(land) <= CLIMB_RIM_ARRIVE + 1.0:
				_begin_climb(stump, true)
				return
		_abandon_stump(stump)
		return
	if _seeking_stump:
		var stump := _seek_target_stump
		if _try_start_mount(stump):
			return
		_abandon_stump(stump)
		return
	_idle_timer = randf_range(IDLE_MIN, IDLE_MAX)
	_fidget_timer = randf_range(FIDGET_MIN, FIDGET_MAX)
	_update_shadow(false)
	_play_idle()


func _snap_if_clear(point: Vector2) -> void:
	## Sub-pixel settle at the end of a walk only — never a long-range jump.
	if position.distance_squared_to(point) > 9.0:
		return
	var map_root := _forest_map_root()
	if map_root != null and ForestTileCollision.is_blocked(
		map_root,
		_to_map_point(map_root, point),
		ForestTileCollision.DEFAULT_RADIUS,
		ForestTileCollision.DEFAULT_RADIUS_Y,
		self,
	):
		return
	position = point


func _update_hangout(delta: float) -> void:
	_update_idle_anim(delta)
	_hangout_timer -= delta
	if _hangout_timer > 0.0:
		return
	_dismount_stump()


func _stump_feet(stump: Node2D) -> Vector2:
	if stump != null and stump.has_method("get_feet_world"):
		return stump.call("get_feet_world") as Vector2
	return stump.position if stump != null else Vector2.ZERO


func _seek_stump_hangout() -> bool:
	if _stump_cooldown > 0.0:
		return false
	var stump := _find_nearby_stump()
	if stump == null or not _stump_has_vacancy(stump):
		return false
	## Already close: walk to the left enter zone (then jump). Else walk there from farther out.
	if position.distance_to(_stump_feet(stump)) <= HANGOUT_MOUNT_RANGE:
		if _try_start_mount(stump):
			return true
		_abandon_stump(stump)
		return true
	_mount_pending_stump = null
	_seeking_stump = true
	_seek_target_stump = stump
	_target = _stump_approach_pos(stump)
	_moving = true
	_set_facing(_target.x - position.x)
	_update_shadow(true)
	_play_move_anim()
	return true


## Begin (or continue) the walk to the left enter zone. Never teleports onto the stump.
func _try_start_mount(stump: Node2D) -> bool:
	if stump == null or not is_instance_valid(stump):
		return false
	if position.distance_to(_stump_feet(stump)) > HANGOUT_MOUNT_RANGE:
		return false
	if not _stump_has_vacancy(stump):
		return false
	return _start_mount_walk(stump)


func _start_mount_walk(stump: Node2D) -> bool:
	if stump == null or not is_instance_valid(stump) or _climbing:
		return false
	if not _stump_has_vacancy(stump):
		return false
	var land := _pick_enter_land(stump)
	if not land.is_finite():
		return false
	_seeking_stump = false
	_seek_target_stump = null
	_mount_pending_stump = stump
	if position.distance_to(land) <= CLIMB_RIM_ARRIVE:
		_mount_pending_stump = null
		_begin_climb(stump, true)
		return true
	_target = land
	_moving = true
	_set_facing(_target.x - position.x)
	_update_shadow(true)
	_play_move_anim()
	return true


func _clear_stump_intent() -> void:
	_seeking_stump = false
	_seek_target_stump = null
	_mount_pending_stump = null


func _abandon_stump(stump: Node2D) -> void:
	## Walk elsewhere — never snap. Vacancy / reservation already prevents the
	## old "park on the left rim of an occupied stump" jam.
	var feet := _stump_feet(stump)
	_clear_stump_intent()
	_stump_cooldown = randf_range(STUMP_COOLDOWN_MIN, STUMP_COOLDOWN_MAX)
	_pick_wander_target(feet)
	_moving = true
	_set_facing(_target.x - position.x)
	_update_shadow(true)
	_play_move_anim()


func _stump_has_vacancy(stump: Node2D) -> bool:
	if stump == null or not is_instance_valid(stump) or not stump.has_method("get_pet_slot"):
		return false
	var slot := stump.call("get_pet_slot") as Node2D
	if slot != null:
		for child in slot.get_children():
			if child is CottagePet and child != self:
				return false
	## Sitting pets live under the stump slot (not CottagePets). Also block if
	## another pet is climbing or already walking toward this stump.
	for pet in _iter_forest_pets():
		if pet == null or pet == self or not is_instance_valid(pet):
			continue
		if pet.get_hangout_stump() == stump:
			return false
		if pet.get_climb_stump() == stump:
			return false
		if pet.get_seek_target_stump() == stump:
			return false
	return true


func _iter_forest_pets() -> Array[CottagePet]:
	var out: Array[CottagePet] = []
	var map_root := _forest_map_root()
	if map_root == null:
		return out
	for root_name in ["CottagePets", "AmbientPets"]:
		var root := map_root.get_node_or_null(root_name)
		if root == null:
			continue
		for child in root.get_children():
			if child is CottagePet:
				out.append(child as CottagePet)
	## Pets currently sitting on stumps are parented under the stump, not CottagePets.
	var manager := map_root.get_node_or_null("DecorManager")
	if manager != null and manager.has_method("get_stumps"):
		for stump_v in manager.call("get_stumps"):
			var stump := stump_v as Node2D
			if stump == null or not stump.has_method("get_pet_slot"):
				continue
			var slot := stump.call("get_pet_slot") as Node2D
			if slot == null:
				continue
			for child in slot.get_children():
				if child is CottagePet:
					out.append(child as CottagePet)
	return out


func _stump_enter_zone(stump: Node2D) -> Vector2:
	if stump != null and stump.has_method("get_enter_zone_world"):
		return stump.call("get_enter_zone_world") as Vector2
	var half_w := DecorCatalog.STUMP_COLLISION_SIZE.x * 0.5
	return _stump_feet(stump) + Vector2(-(half_w + DecorCatalog.PET_ZONE_GAP_PX), 0.0)


func _stump_exit_zone(stump: Node2D) -> Vector2:
	if stump != null and stump.has_method("get_exit_zone_world"):
		return stump.call("get_exit_zone_world") as Vector2
	var half_w := DecorCatalog.STUMP_COLLISION_SIZE.x * 0.5
	return _stump_feet(stump) + Vector2(half_w + DecorCatalog.PET_ZONE_GAP_PX, 0.0)


func _stump_approach_pos(stump: Node2D) -> Vector2:
	var map_root := _forest_map_root()
	var enter := _stump_enter_zone(stump)
	var feet := _stump_feet(stump)
	## Prefer the left enter pad; fall back around the trunk if that tile is blocked.
	var candidates := [
		enter,
		enter + Vector2(-6.0, 0.0),
		enter + Vector2(0.0, 8.0),
		feet + Vector2(0.0, 22.0),
		feet + DecorCatalog.PET_APPROACH_OFFSET,
	]
	for candidate_v in candidates:
		var candidate: Vector2 = candidate_v
		if map_root == null or not ForestTileCollision.is_blocked(
			map_root, candidate, ForestTileCollision.DEFAULT_RADIUS, ForestTileCollision.DEFAULT_RADIUS_Y, stump
		):
			return _clamp_point(candidate)
	return _clamp_point(enter)


func _pick_enter_land(stump: Node2D) -> Vector2:
	## Left pad only — jump onto the stump from here. Walk to it; never teleport.
	var map_root := _forest_map_root()
	var enter := _clamp_point(_stump_enter_zone(stump))
	if map_root == null or not ForestTileCollision.is_blocked(
		map_root, enter, ForestTileCollision.DEFAULT_RADIUS, ForestTileCollision.DEFAULT_RADIUS_Y, stump
	):
		return enter
	var farther := _clamp_point(enter + Vector2(-6.0, 0.0))
	if not ForestTileCollision.is_blocked(
		map_root, farther, ForestTileCollision.DEFAULT_RADIUS, ForestTileCollision.DEFAULT_RADIUS_Y, stump
	):
		return farther
	var south := _clamp_point(enter + Vector2(0.0, 8.0))
	if not ForestTileCollision.is_blocked(
		map_root, south, ForestTileCollision.DEFAULT_RADIUS, ForestTileCollision.DEFAULT_RADIUS_Y, stump
	):
		return south
	return Vector2.INF


func _pick_exit_land(stump: Node2D) -> Vector2:
	## Right pad only — hop off to here. Prefer a nearby open tile if the pad is blocked.
	var map_root := _forest_map_root()
	var exit := _clamp_point(_stump_exit_zone(stump))
	if map_root == null or not ForestTileCollision.is_blocked(
		map_root, exit, ForestTileCollision.DEFAULT_RADIUS, ForestTileCollision.DEFAULT_RADIUS_Y, stump
	):
		return exit
	var farther := _clamp_point(exit + Vector2(6.0, 0.0))
	if not ForestTileCollision.is_blocked(
		map_root, farther, ForestTileCollision.DEFAULT_RADIUS, ForestTileCollision.DEFAULT_RADIUS_Y, stump
	):
		return farther
	var south := _clamp_point(exit + Vector2(0.0, 8.0))
	if not ForestTileCollision.is_blocked(
		map_root, south, ForestTileCollision.DEFAULT_RADIUS, ForestTileCollision.DEFAULT_RADIUS_Y, stump
	):
		return south
	return exit


func _find_nearby_stump() -> Node2D:
	var map_root := _forest_map_root()
	if map_root == null:
		return null
	var manager := map_root.get_node_or_null("DecorManager")
	if manager != null and manager.has_method("get_nearby_sit_stump"):
		## Use forest-local position — the forest may be scaled, so global dist is wrong.
		return manager.call("get_nearby_sit_stump", position, HANGOUT_SEEK_RADIUS) as Node2D
	return null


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
	_clear_stump_intent()
	_moving = false
	_climb_stump = stump
	var sit := _stump_sit_pos(stump)
	var land := Vector2.ZERO
	if going_up:
		## Must already be at the left enter pad from walking — never teleport here.
		var enter := _pick_enter_land(stump)
		if not enter.is_finite() or position.distance_to(enter) > CLIMB_RIM_ARRIVE + 1.5:
			_climb_stump = null
			if not _start_mount_walk(stump):
				_abandon_stump(stump)
			return
		_climbing = true
		_climb_going_up = true
		_jump_from = position
		_jump_to = sit
	else:
		## Leave PetSlot into forest space, keep world seat, then hop down to the right pad.
		land = _pick_exit_land(stump)
		_climbing = true
		_climb_going_up = false
		_reparent_to_forest_pets(sit)
		position = sit
		_jump_from = sit
		_jump_to = land
		_hangout_stump = null
		_hangout_timer = 0.0
	_setup_jump_ballistics()
	_restore_world_sort_z()
	_play_move_anim()
	_play_darking_jump_sfx()
	_climb_tween = create_tween()
	_climb_tween.set_parallel(false)
	## Linear clock — gravity in `_apply_jump_arc_path` owns the pacing.
	_climb_tween.tween_method(
		func(t: float) -> void:
			_apply_jump_arc_path(t),
		0.0,
		1.0,
		CLIMB_DURATION,
	)
	if going_up:
		_climb_tween.finished.connect(_finish_climb_up.bind(stump), CONNECT_ONE_SHOT)
	else:
		_climb_tween.finished.connect(_finish_climb_down.bind(land), CONNECT_ONE_SHOT)


func _setup_jump_ballistics() -> void:
	## Constant gravity, even horizontal speed. Solves g / launch vy so the
	## hop hits `_jump_to` and peaks JUMP_ARC_EXTRA above the higher endpoint.
	var duration := CLIMB_DURATION
	var dy := _jump_to.y - _jump_from.y
	_jump_vx = (_jump_to.x - _jump_from.x) / duration
	var y_apex := minf(_jump_from.y, _jump_to.y) - JUMP_ARC_EXTRA
	var a := (_jump_from.y + _jump_to.y) * 0.5 - y_apex
	var disc := a * a - dy * dy * 0.25
	if disc < 0.0:
		_jump_g = 8.0 * JUMP_ARC_EXTRA / (duration * duration)
		_jump_vy0 = dy / duration - 0.5 * _jump_g * duration
		return
	var root := sqrt(disc)
	var inv_t2 := 4.0 / (duration * duration)
	## Heavier g first — snappier takeoff/landing, longer hang at the apex.
	var g_heavy := inv_t2 * (a + root)
	var g_light := inv_t2 * (a - root)
	_jump_g = g_heavy
	if g_heavy > 1.0:
		var t_peak_heavy := 0.5 * duration - dy / (g_heavy * duration)
		if t_peak_heavy > 0.04 and t_peak_heavy < duration - 0.04:
			_jump_g = g_heavy
		elif g_light > 1.0:
			var t_peak_light := 0.5 * duration - dy / (g_light * duration)
			if t_peak_light > 0.04 and t_peak_light < duration - 0.04:
				_jump_g = g_light
	elif g_light > 1.0:
		_jump_g = g_light
	_jump_vy0 = dy / duration - 0.5 * _jump_g * duration


func _apply_jump_arc_path(clock: float) -> void:
	var u := clampf(clock, 0.0, 1.0)
	var t := u * CLIMB_DURATION
	var prev := position
	if u >= 1.0:
		position = _jump_to
	else:
		position = Vector2(
			_jump_from.x + _jump_vx * t,
			_jump_from.y + _jump_vy0 * t + 0.5 * _jump_g * t * t,
		)
	_set_facing(position.x - prev.x)
	var ground_y := maxf(_jump_from.y, _jump_to.y)
	var peak_y := minf(_jump_from.y, _jump_to.y) - JUMP_ARC_EXTRA
	var air := clampf((ground_y - position.y) / maxf(ground_y - peak_y, 1.0), 0.0, 1.0)
	var groundness := 1.0 - air
	if _feet_shadow != null:
		_feet_shadow.z_as_relative = true
		_feet_shadow.z_index = 0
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
			## Seat taken while climbing — walk away from the enter pad.
			_climb_stump = null
			_abandon_stump(stump)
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
	var stump := _climb_stump
	_climbing = false
	_climb_tween = null
	_climb_stump = null
	_hangout_stump = null
	_hangout_timer = 0.0
	_clear_stump_intent()
	## Tween already ended on the right pad — only settle if we're already there.
	if position.distance_to(land) <= CLIMB_RIM_ARRIVE + 1.0:
		position = land
	_restore_world_sort_z()
	_clamp_to_map()
	## Don't linger on the exit pad — walk into open ground.
	if stump != null and is_instance_valid(stump):
		_abandon_stump(stump)
		return
	_update_shadow(false)
	_play_idle()
	_idle_timer = randf_range(IDLE_MIN, IDLE_MAX)


func _stump_sit_pos(stump: Node2D) -> Vector2:
	if stump != null and stump.has_method("get_sit_world_position"):
		return stump.call("get_sit_world_position") as Vector2
	return _stump_feet(stump) + DecorCatalog.PET_SIT_OFFSET if stump != null else position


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
	_restore_world_sort_z()


func _restore_world_sort_z() -> void:
	## CottagePets / AmbientPets sit on world band z=5; relative 0 keeps abs=5.
	## (Direct forest child would need z=5 — rare fallback only.)
	z_as_relative = true
	var parent_node := get_parent()
	if parent_node != null and parent_node.z_index >= 5:
		z_index = 0
	else:
		z_index = 5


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
	if _darking != null and _darking.visible:
		_darking.set_moving(false)
		_update_shadow(false)
		return
	if not _anim_sprite.visible or _anim_sprite.sprite_frames == null:
		return
	if _anim_sprite.sprite_frames.has_animation(PetCatalog.ANIM_IDLE):
		_anim_sprite.play(PetCatalog.ANIM_IDLE)
		_plant_anim_feet()
		_update_shadow(false)


func _play_move_anim() -> void:
	if _darking != null and _darking.visible:
		_darking.set_moving(true)
		return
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


func _play_darking_jump_sfx() -> void:
	if not PetCatalog.is_darking(pet_id) or _darking == null or not _darking.visible:
		return
	var player := get_node_or_null(DARKING_JUMP_SFX_NODE) as AudioStreamPlayer
	if player == null:
		player = AudioStreamPlayer.new()
		player.name = DARKING_JUMP_SFX_NODE
		player.bus = &"Master"
		player.volume_db = -6.0
		add_child(player)
	if player.stream == null:
		player.stream = load(DARKING_JUMP_SFX_PATH)
	player.play()


func _set_facing(dx: float) -> void:
	if absf(dx) < 0.05:
		return
	_facing_right = dx > 0.0
	if _anim_sprite != null:
		_anim_sprite.flip_h = not _facing_right
	_apply_body_scale()
	if _hat_sprite != null:
		_hat_sprite.flip_h = false
		_hat_sprite.scale.x = absf(_hat_sprite.scale.y) * (1.0 if _facing_right else -1.0)
	_sync_hat_anchor()


func _pick_wander_target(avoid: Vector2 = Vector2.INF) -> void:
	var map_root := _forest_map_root()
	var has_avoid := avoid != Vector2.INF
	var best := position
	var best_score := -1.0
	for _attempt in range(16):
		var angle := randf() * TAU
		var dist := randf_range(16.0, maxf(_wander_radius, 24.0))
		var candidate := _clamp_point(_home + Vector2(cos(angle), sin(angle)) * dist)
		if map_root != null and ForestTileCollision.is_blocked(
			map_root,
			_to_map_point(map_root, candidate),
			ForestTileCollision.DEFAULT_RADIUS,
			ForestTileCollision.DEFAULT_RADIUS_Y,
			self,
		):
			continue
		if candidate.distance_squared_to(position) < 36.0:
			continue
		var score := candidate.distance_squared_to(position)
		if has_avoid:
			score = candidate.distance_squared_to(avoid)
		if score > best_score:
			best_score = score
			best = candidate
			## Good enough — leave the avoid point / current feet.
			if has_avoid and score >= 40.0 * 40.0:
				_target = best
				return
			if not has_avoid:
				_target = best
				return
	if best_score >= 0.0:
		_target = best
		return
	## Last resort: step away from the avoid point (or a random nudge).
	var away_dir := (position - avoid).normalized() if has_avoid and not position.is_equal_approx(avoid) else Vector2.RIGHT.rotated(randf() * TAU)
	var fallback := _clamp_point(position + away_dir * 28.0)
	if map_root == null or not ForestTileCollision.is_blocked(
		map_root,
		_to_map_point(map_root, fallback),
		ForestTileCollision.DEFAULT_RADIUS,
		ForestTileCollision.DEFAULT_RADIUS_Y,
		self,
	):
		_target = fallback
	else:
		_target = position


func _forest_map_root() -> Node2D:
	var n: Node = get_parent()
	while n != null:
		if n.has_method("get_map_size_tiles"):
			return n as Node2D
		n = n.get_parent()
	return get_parent() as Node2D


func _map_feet(map_root: Node2D) -> Vector2:
	if map_root == null or not is_inside_tree():
		return position
	return map_root.to_local(global_position)


func _set_map_feet(map_root: Node2D, map_pos: Vector2) -> void:
	if map_root == null or not is_inside_tree():
		position = map_pos
		return
	var parent_node := get_parent() as Node2D
	if parent_node == null:
		position = map_pos
		return
	position = parent_node.to_local(map_root.to_global(map_pos))


func _to_map_point(map_root: Node2D, parent_local: Vector2) -> Vector2:
	if map_root == null:
		return parent_local
	var parent_node := get_parent() as Node2D
	if parent_node == null or not parent_node.is_inside_tree():
		return parent_local
	return map_root.to_local(parent_node.to_global(parent_local))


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
	## GroundShadow2D defaults to z -1. On a job screen that drops the oval
	## behind the forest backdrop, so the pet's shadow stays on the pet's band
	## and show_behind_parent keeps it under the body.
	_feet_shadow.z_as_relative = true
	_feet_shadow.z_index = 0
	var size := GroundShadow2D.pet_size(_pet_body_width_px(), walking)
	var alpha := GroundShadow2D.walk_alpha() if walking else GroundShadow2D.idle_alpha()
	_feet_shadow.apply_size(size, alpha, GroundShadow2D.PET_CONTACT_NUDGE_FRAC)


func _pet_body_width_px() -> float:
	if _darking != null and _darking.visible:
		return 20.0 * absf(_darking.scale.y)
	if _anim_sprite != null and _anim_sprite.visible and _anim_sprite.sprite_frames != null:
		var anim := String(_anim_sprite.animation)
		if anim.is_empty() or not _anim_sprite.sprite_frames.has_animation(anim):
			anim = PetCatalog.ANIM_IDLE
		if _anim_sprite.sprite_frames.has_animation(anim):
			var tex := _anim_sprite.sprite_frames.get_frame_texture(anim, 0)
			if tex != null:
				return float(tex.get_width()) * absf(_anim_sprite.scale.x)
	return float(BALL_DIAMETER)
