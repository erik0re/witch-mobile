extends Node

signal level_won
signal level_lost

@export var lava_rise_seconds: float = 45.0
@export var drain_per_match: float = 0.08
@export var win_drain_threshold: float = 0.0

var lava_level: float = 0.35

@onready var _lava_fill: ColorRect = %LavaFill
@onready var _witch_sprite: Sprite2D = %WitchSprite

const _TEX_IDLE: Texture2D = preload("res://assets/characters/witch_idle.png")
const _TEX_SCARED: Texture2D = preload("res://assets/characters/witch_scared.png")


func _ready() -> void:
	await get_tree().process_frame
	_set_witch_scared(false)
	_update_visuals()


func _process(delta: float) -> void:
	if lava_rise_seconds <= 0.0:
		return
	lava_level += delta / lava_rise_seconds
	lava_level = clampf(lava_level, 0.0, 1.0)
	_update_visuals()
	if lava_level >= 1.0:
		set_process(false)
		_set_witch_scared(true)
		level_lost.emit()


func on_match_resolved(_gem_count: int, combo: int) -> void:
	var combo_bonus := 1.0 + float(combo - 1) * 0.15
	lava_level -= drain_per_match * combo_bonus
	lava_level = maxf(lava_level, win_drain_threshold)
	_update_visuals()
	if lava_level <= win_drain_threshold:
		set_process(false)
		_set_witch_scared(false)
		level_won.emit()


func reset_lava(start_level: float = 0.35) -> void:
	lava_level = start_level
	set_process(true)
	_set_witch_scared(false)
	_update_visuals()


func _update_visuals() -> void:
	if _lava_fill == null:
		return
	var pit := _lava_fill.get_parent() as Control
	var pit_height := pit.size.y if pit else _lava_fill.size.y
	_lava_fill.offset_top = -pit_height * lava_level
	_lava_fill.color = Color(1.0, 0.45, 0.1, 0.85)


func _set_witch_scared(scared: bool) -> void:
	if _witch_sprite:
		_witch_sprite.texture = _TEX_SCARED if scared else _TEX_IDLE
