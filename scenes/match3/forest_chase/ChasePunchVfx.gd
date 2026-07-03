class_name ChasePunchVfx
extends Node2D

const _STAR_CHARS: Array[String] = ["✦", "✧", "★", "✦"]
const _STAR_COLOR := Color(1.0, 0.92, 0.45, 1.0)


static func play_burst(parent: Node, world_pos: Vector2, direction: Vector2) -> void:
	if parent == null:
		return
	var vfx := ChasePunchVfx.new()
	vfx.position = world_pos
	parent.add_child(vfx)
	vfx._run_burst(direction.normalized())


func _run_burst(direction: Vector2) -> void:
	var dir := direction
	if dir.length_squared() <= 0.001:
		dir = Vector2.RIGHT
	var tween := create_tween().bind_node(self).set_parallel(true)
	for i in range(_STAR_CHARS.size()):
		var star := Label.new()
		star.text = _STAR_CHARS[i]
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		star.add_theme_font_size_override("font_size", 14 + i * 2)
		star.modulate = _STAR_COLOR
		star.position = Vector2(-6.0, -8.0)
		add_child(star)
		var angle := dir.angle() + float(i - 1) * 0.55
		var burst := dir * 10.0 + Vector2(cos(angle), sin(angle)) * 14.0
		tween.tween_property(star, "position", star.position + burst, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(star, "modulate:a", 0.0, 0.16)
		tween.tween_property(star, "scale", Vector2(1.35, 1.35), 0.08)
	await tween.finished
	queue_free()
