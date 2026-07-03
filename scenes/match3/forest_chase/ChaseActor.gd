class_name ChaseActor
extends Node2D

enum Facing { FORWARD, BACKWARD, LEFT, RIGHT }

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D

var _facing: Facing = Facing.RIGHT
var _sprite_height_px := 44.0


func _ready() -> void:
	_scale_sprite()


func setup_sprite_height(height_px: float) -> void:
	_sprite_height_px = height_px
	_scale_sprite()


func get_visual_height() -> float:
	return _sprite_height_px


func set_cell_position(world_center: Vector2, facing: Facing = Facing.RIGHT) -> void:
	position = world_center
	_facing = facing
	_play_idle()


func begin_walk(facing: Facing) -> void:
	_facing = facing
	_play_walk()


func end_walk() -> void:
	_play_idle()


func walk_to(world_center: Vector2, facing: Facing) -> void:
	begin_walk(facing)
	var tween := create_tween()
	tween.tween_property(self, "position", world_center, 0.24).set_trans(Tween.TRANS_LINEAR)
	await tween.finished
	end_walk()


func punch_bounce(home: Vector2, direction: Vector2, facing: Facing = Facing.RIGHT) -> void:
	_facing = facing
	_play_walk()
	var offset := direction
	if offset.length_squared() <= 0.001:
		offset = Vector2(16.0, 0.0)
	var peak := home + offset
	var tween := create_tween()
	tween.tween_property(self, "position", peak, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "position", home, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tween.finished
	_play_idle()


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


func _play_walk() -> void:
	var anim := "walk_%s" % _facing_suffix()
	if _sprite.animation != anim or not _sprite.is_playing():
		_sprite.play(anim)


func _play_idle() -> void:
	var anim := "idle_%s" % _facing_suffix()
	if _sprite.animation != anim:
		_sprite.play(anim)
	_sprite.pause()


func _scale_sprite() -> void:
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
	_sprite.scale = Vector2(scale_factor, scale_factor)
	_sprite.offset = Vector2(0.0, -tex_height * 0.5 * scale_factor)
