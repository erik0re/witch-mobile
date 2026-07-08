class_name BroomDeliveryNpc
extends Node2D

const TEX_NPC := preload("res://assets/broom_flight/delivery_npc.png")
const DISPLAY_HEIGHT_PX := 54.0
const EMERGE_DURATION := 0.55
const THANKS_DURATION := 1.4

var _sprite: Sprite2D
var _speech: Label
var _sprite_region := Rect2i()


func _init() -> void:
	z_index = 2
	_sprite = Sprite2D.new()
	_sprite_region = SpriteRegionUtil.setup_feet_anchored_sprite(
		_sprite,
		TEX_NPC,
		DISPLAY_HEIGHT_PX,
	)
	add_child(_sprite)

	_speech = Label.new()
	_speech.text = "Thank you!"
	_speech.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speech.add_theme_font_size_override("font_size", 14)
	_speech.add_theme_color_override("font_color", Color(1.0, 0.98, 0.9, 1.0))
	_speech.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.18, 1.0))
	_speech.add_theme_constant_override("outline_size", 4)
	_speech.position = Vector2(-52.0, _sprite.position.y - 28.0)
	_speech.custom_minimum_size = Vector2(104.0, 0.0)
	_speech.visible = false
	add_child(_speech)


func emerge_to(target_position: Vector2, start_position: Vector2, duration: float = EMERGE_DURATION) -> void:
	position = start_position
	visible = true
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "position", target_position, duration)
	await tween.finished


func walk_to(target_position: Vector2, duration: float = 0.5) -> void:
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "position", target_position, duration)
	await tween.finished


func get_package_anchor_global() -> Vector2:
	return global_position + Vector2(6.0, _sprite.position.y * 0.42)


func attach_package_sprite(package_sprite: Sprite2D) -> void:
	if package_sprite == null:
		return
	var local_pos := to_local(package_sprite.global_position)
	package_sprite.get_parent().remove_child(package_sprite)
	add_child(package_sprite)
	package_sprite.position = local_pos
	package_sprite.z_index = 1


func say_thanks() -> void:
	_speech.visible = true
	_speech.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_speech, "modulate:a", 1.0, 0.2)
	await get_tree().create_timer(THANKS_DURATION).timeout
