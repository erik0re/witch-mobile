class_name ChaseActor
extends Node2D

enum Facing { FORWARD, BACKWARD, LEFT, RIGHT }

@onready var _layered: LayeredCharacterSprite = get_node_or_null("LayeredCharacterSprite") as LayeredCharacterSprite
@onready var _sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D

var _facing: Facing = Facing.RIGHT
var _sprite_height_px := 44.0
var _is_walking := false
var _move_tween: Tween
var max_vertical_jump := 1


func get_max_vertical_jump() -> int:
	return maxi(1, max_vertical_jump)


func _ready() -> void:
	if _uses_layered():
		_layered.setup(GameState.get_character_appearance())
		_layered.set_sprite_height(_sprite_height_px)
		_apply_layered_facing()
	elif _sprite:
		_apply_feet_anchor()


func uses_layered_appearance() -> bool:
	return _uses_layered()


func refresh_appearance() -> void:
	if not _uses_layered():
		return
	_layered.refresh_appearance()
	_layered.set_sprite_height(_sprite_height_px)
	_apply_layered_facing()


func sync_appearance_if_needed() -> void:
	if not _uses_layered():
		return
	_layered.sync_appearance_if_needed()
	_layered.set_sprite_height(_sprite_height_px)
	_apply_layered_facing()


func setup_sprite_height(height_px: float) -> void:
	_sprite_height_px = height_px
	if _uses_layered():
		scale = Vector2.ONE
		_layered.set_sprite_height(_sprite_height_px)
	elif _sprite:
		_apply_feet_anchor()


func get_visual_height() -> float:
	return _sprite_height_px


func set_cell_position(world_feet_pos: Vector2, facing: Facing = Facing.RIGHT) -> void:
	position = world_feet_pos.round()
	_facing = facing
	_play_idle()


func begin_walk(facing: Facing) -> void:
	_facing = facing
	if _uses_layered():
		_layered.set_walk_speed_scale(1.4)
	_play_walk()


func end_walk() -> void:
	_play_idle()


func walk_to(world_feet_pos: Vector2, facing: Facing, duration: float = -1.0) -> void:
	_kill_move_tween()
	begin_walk(facing)
	var start_pos := position
	if duration < 0.0:
		duration = clampf(0.22 + start_pos.distance_to(world_feet_pos) / 48.0 * 0.16, 0.22, 0.45)
	_move_tween = create_tween()
	var step := _move_tween.tween_property(self, "position", world_feet_pos.round(), duration)
	if world_feet_pos.y > start_pos.y + 0.5:
		step.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	elif world_feet_pos.y < start_pos.y - 0.5:
		step.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		step.set_trans(Tween.TRANS_LINEAR)
	await _move_tween.finished
	_move_tween = null
	end_walk()


func punch_bounce(home: Vector2, direction: Vector2, facing: Facing = Facing.RIGHT) -> void:
	_kill_move_tween()
	_facing = facing
	var offset := direction
	if offset.length_squared() <= 0.001:
		offset = Vector2(16.0, 0.0)
	var is_down := offset.y > absf(offset.x)
	if is_down:
		_play_idle()
		var peak := home + offset
		var linger := home + offset * 0.32
		_move_tween = create_tween()
		_move_tween.tween_property(self, "position", peak, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_move_tween.tween_property(self, "position", linger, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await _move_tween.finished
		_move_tween = null
		return
	_play_walk()
	var peak_h := home + offset
	_move_tween = create_tween()
	_move_tween.tween_property(self, "position", peak_h, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_move_tween.tween_property(self, "position", home, 0.13).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await _move_tween.finished
	_move_tween = null
	_play_idle()


func _kill_move_tween() -> void:
	if _move_tween != null:
		_move_tween.kill()
		_move_tween = null
	end_walk()


func await_move_finished() -> void:
	if _move_tween != null and _move_tween.is_valid():
		await _move_tween.finished


func _uses_layered() -> bool:
	return _layered != null


func _catalog_facing() -> String:
	match _facing:
		Facing.BACKWARD:
			return CharacterPartCatalog.FACING_BACK
		Facing.LEFT:
			return CharacterPartCatalog.FACING_LEFT
		Facing.RIGHT:
			return CharacterPartCatalog.FACING_RIGHT
		_:
			return CharacterPartCatalog.FACING_FRONT


func _apply_layered_facing() -> void:
	if not _uses_layered():
		return
	## Walking must be set first so human set_render_facing maps to a walk stride
	## (side_r / front / …) instead of idle — otherwise the witch slides without steps.
	_layered.set_walking(_is_walking)
	_layered.set_render_facing(_catalog_facing())


func _play_walk() -> void:
	_is_walking = true
	if _uses_layered():
		_apply_layered_facing()
		return
	var anim := "walk_%s" % _facing_suffix()
	if _sprite.animation != anim or not _sprite.is_playing():
		_sprite.play(anim)


func _play_idle() -> void:
	_is_walking = false
	if _uses_layered():
		_apply_layered_facing()
		return
	var anim := "idle_%s" % _facing_suffix()
	if _sprite.animation != anim:
		_sprite.play(anim)
	_sprite.pause()


func _facing_suffix() -> String:
	match _facing:
		Facing.BACKWARD:
			return "backward"
		Facing.LEFT:
			return "left"
		Facing.RIGHT:
			return "right"
		_:
			return "forward"


func _apply_feet_anchor() -> void:
	if _sprite == null:
		return
	var frames := _sprite.sprite_frames
	if frames == null:
		return
	var tex := frames.get_frame_texture("idle_forward", 0)
	if tex == null:
		return
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tex_height := float(tex.get_height())
	if tex_height <= 0.0:
		return
	var scale_factor := _sprite_height_px / tex_height
	# Match LayeredCharacterSprite: scale the actor root, feet at this node's origin.
	scale = Vector2(scale_factor, scale_factor)
	_sprite.scale = Vector2.ONE
	_sprite.centered = true
	_sprite.offset = Vector2(0.0, -tex_height * 0.5)


func _scale_sprite() -> void:
	_apply_feet_anchor()
