class_name TutorialGlow
extends RefCounted
## Brightness pulse on whatever the tutorial wants tapped next (the same pulse
## as Edit Hotbar's choosable buttons).

const META := &"tutorial_glow"


static func start(item: CanvasItem) -> void:
	if item == null or item.has_meta(META):
		return
	var tween := item.create_tween().set_loops()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(item, "modulate", HomeMenuOverlay.PULSE_BRIGHT, HomeMenuOverlay.PULSE_HALF_SEC)
	tween.tween_property(item, "modulate", Color.WHITE, HomeMenuOverlay.PULSE_HALF_SEC)
	item.set_meta(META, tween)


static func stop(item: CanvasItem) -> void:
	if item == null or not is_instance_valid(item) or not item.has_meta(META):
		return
	var tween := item.get_meta(META) as Tween
	if tween != null:
		tween.kill()
	item.remove_meta(META)
	item.modulate = Color.WHITE
