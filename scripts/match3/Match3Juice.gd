class_name Match3Juice
extends Node

const DRAG_LIFT_SCALE := 1.08
const INVALID_WIGGLE_OFFSET := 5.0
const INVALID_WIGGLE_STEP := 0.045
const INVALID_WIGGLE_CYCLES := 3
const MATCH_ANTICIPATION_DURATION := 0.07
const MATCH_ANTICIPATION_COLOR := Color(1.45, 1.45, 1.32, 1.0)
const CASCADE_PAUSE_BASE := 0.08
const CASCADE_PAUSE_PER_COMBO := 0.02
const CASCADE_PAUSE_MAX := 0.14

var _combo_label: Label
var _mushroom_callout_label: Label
var _combo_tween: Tween
var _mushroom_callout_tween: Tween
var _wiggle_tween: Tween
var _sfx_player: AudioStreamPlayer
var _match_sfx_player: AudioStreamPlayer


func _ready() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "Match3Sfx"
	_sfx_player.bus = &"Master"
	add_child(_sfx_player)
	_match_sfx_player = AudioStreamPlayer.new()
	_match_sfx_player.name = "Match3MatchSfx"
	_match_sfx_player.bus = &"Master"
	add_child(_match_sfx_player)


func apply_drag_lift(gem: Sprite2D, lifted: bool) -> void:
	if gem == null:
		return
	var base_scale: Vector2 = gem.get_meta("base_scale", gem.scale)
	gem.scale = base_scale * DRAG_LIFT_SCALE if lifted else base_scale


func cascade_pause_for_combo(combo: int) -> float:
	return minf(CASCADE_PAUSE_MAX, CASCADE_PAUSE_BASE + float(maxi(0, combo - 1)) * CASCADE_PAUSE_PER_COMBO)


func play_invalid_swap(gem_a: Sprite2D, gem_b: Sprite2D) -> void:
	_kill_wiggle_tween()
	var entries: Array[Dictionary] = []
	for gem in [gem_a, gem_b]:
		if gem == null:
			continue
		entries.append({
			"gem": gem,
			"base_pos": gem.get_meta("base_pos", gem.position),
		})
	if entries.is_empty():
		return
	Match3Sfx.play_invalid(_sfx_player)
	_wiggle_tween = create_tween().bind_node(self)
	for cycle in INVALID_WIGGLE_CYCLES:
		for entry in entries:
			var gem: Sprite2D = entry.gem
			var base_pos: Vector2 = entry.base_pos
			var sign := 1.0 if cycle % 2 == 0 else -1.0
			var wiggle_pos := base_pos + Vector2(INVALID_WIGGLE_OFFSET * sign, 0.0)
			_wiggle_tween.tween_property(gem, "position", wiggle_pos, INVALID_WIGGLE_STEP)
		for entry in entries:
			var gem: Sprite2D = entry.gem
			var base_pos: Vector2 = entry.base_pos
			_wiggle_tween.tween_property(gem, "position", base_pos, INVALID_WIGGLE_STEP)
	await _wiggle_tween.finished
	_wiggle_tween = null
	for entry in entries:
		var gem: Sprite2D = entry.gem
		gem.position = entry.base_pos


func play_match_anticipation(gems: Array[Sprite2D]) -> void:
	var targets: Array[Sprite2D] = []
	for gem in gems:
		if gem != null and gem.visible:
			targets.append(gem)
	if targets.is_empty():
		return
	Match3Sfx.play_match_sparkle(_match_sfx_player)
	for gem in targets:
		gem.modulate = MATCH_ANTICIPATION_COLOR
	await get_tree().create_timer(MATCH_ANTICIPATION_DURATION).timeout
	for gem in targets:
		if is_instance_valid(gem):
			gem.modulate = Color.WHITE


func show_combo_callout(combo: int, anchor: Vector2) -> void:
	if combo < 2:
		return
	_ensure_combo_label()
	_kill_combo_tween()
	_combo_label.text = "x%d" % combo
	_combo_label.reset_size()
	_combo_label.modulate = Color(1.0, 0.95, 0.55, 1.0)
	_combo_label.scale = Vector2(0.55, 0.55)
	_combo_label.pivot_offset = _combo_label.size * 0.5
	_combo_label.position = anchor - _combo_label.pivot_offset
	_combo_label.visible = true
	Match3Sfx.play_combo(_sfx_player, combo)
	_combo_tween = create_tween().bind_node(self).set_parallel(true)
	_combo_tween.tween_property(_combo_label, "scale", Vector2(1.15, 1.15), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_combo_tween.tween_property(_combo_label, "modulate:a", 0.0, 0.42).set_delay(0.18)
	_combo_tween.chain().tween_callback(func() -> void:
		if _combo_label:
			_combo_label.visible = false
			_combo_label.modulate = Color.WHITE
		_combo_tween = null
	)


func show_score_popup(points: int, anchor: Vector2) -> void:
	if points <= 0:
		return
	var label := Label.new()
	label.name = "ScorePopup"
	label.text = "+%d" % points
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.55, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.04, 1.0))
	label.add_theme_constant_override("outline_size", 7)
	label.z_index = 26
	label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	label.scale = Vector2(0.55, 0.55)
	## Parent to the board Control so popups scroll/move with the match cluster.
	var host: Node = get_parent() if get_parent() is Control else self
	host.add_child(label)
	label.reset_size()
	label.pivot_offset = label.size * 0.5
	label.position = anchor - label.pivot_offset + Vector2(0.0, -8.0)
	var start_y := label.position.y
	var tw := create_tween().bind_node(label)
	## ~1s pulse to draw attention, then fade while drifting up.
	tw.tween_property(label, "scale", Vector2(1.35, 1.35), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "scale", Vector2(1.05, 1.05), 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(label, "scale", Vector2(1.22, 1.22), 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.set_parallel(true)
	tw.tween_property(label, "scale", Vector2(0.95, 0.95), 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(label, "modulate:a", 0.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(label, "position:y", start_y - 22.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(label.queue_free)


func show_mushroom_callout(text: String, anchor: Vector2) -> void:
	_ensure_mushroom_callout_label()
	_kill_mushroom_callout_tween()
	_mushroom_callout_label.text = text
	_mushroom_callout_label.reset_size()
	_mushroom_callout_label.modulate = Color(0.92, 1.0, 0.82, 1.0)
	_mushroom_callout_label.scale = Vector2(0.7, 0.7)
	_mushroom_callout_label.pivot_offset = _mushroom_callout_label.size * 0.5
	_mushroom_callout_label.position = anchor - _mushroom_callout_label.pivot_offset
	_mushroom_callout_label.visible = true
	_mushroom_callout_tween = create_tween().bind_node(self).set_parallel(true)
	_mushroom_callout_tween.tween_property(_mushroom_callout_label, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_mushroom_callout_tween.tween_property(_mushroom_callout_label, "modulate:a", 0.0, 0.55).set_delay(0.65)


func hide_mushroom_callout() -> void:
	_kill_mushroom_callout_tween()
	if _mushroom_callout_label:
		_mushroom_callout_label.visible = false
		_mushroom_callout_label.modulate = Color.WHITE


func play_mushroom_warn_pulse(pulse_index: int) -> void:
	Match3Sfx.play_mushroom_warn_pulse(_sfx_player, pulse_index)


func play_mushroom_transform() -> void:
	Match3Sfx.play_mushroom_transform(_sfx_player)


func match_cluster_center(positions: Array[Vector2i], cell_center_fn: Callable) -> Vector2:
	if positions.is_empty():
		return Vector2.ZERO
	var sum := Vector2.ZERO
	for pos in positions:
		sum += cell_center_fn.call(pos)
	return sum / float(positions.size())


func _ensure_combo_label() -> void:
	if _combo_label != null and is_instance_valid(_combo_label):
		return
	_combo_label = Label.new()
	_combo_label.name = "ComboCallout"
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_combo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_label.add_theme_font_size_override("font_size", 30)
	_combo_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45, 1.0))
	_combo_label.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.05, 1.0))
	_combo_label.add_theme_constant_override("outline_size", 6)
	_combo_label.z_index = 25
	_combo_label.visible = false
	add_child(_combo_label)


func _kill_wiggle_tween() -> void:
	if _wiggle_tween and _wiggle_tween.is_valid():
		_wiggle_tween.kill()
	_wiggle_tween = null


func _kill_combo_tween() -> void:
	if _combo_tween and _combo_tween.is_valid():
		_combo_tween.kill()
	_combo_tween = null


func _ensure_mushroom_callout_label() -> void:
	if _mushroom_callout_label != null and is_instance_valid(_mushroom_callout_label):
		return
	_mushroom_callout_label = Label.new()
	_mushroom_callout_label.name = "MushroomCallout"
	_mushroom_callout_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mushroom_callout_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mushroom_callout_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mushroom_callout_label.add_theme_font_size_override("font_size", 22)
	_mushroom_callout_label.add_theme_color_override("font_color", Color(0.88, 1.0, 0.78, 1.0))
	_mushroom_callout_label.add_theme_color_override("font_outline_color", Color(0.08, 0.14, 0.1, 1.0))
	_mushroom_callout_label.add_theme_constant_override("outline_size", 5)
	_mushroom_callout_label.z_index = 24
	_mushroom_callout_label.visible = false
	add_child(_mushroom_callout_label)


func _kill_mushroom_callout_tween() -> void:
	if _mushroom_callout_tween and _mushroom_callout_tween.is_valid():
		_mushroom_callout_tween.kill()
	_mushroom_callout_tween = null
