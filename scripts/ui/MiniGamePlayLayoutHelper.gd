class_name MiniGamePlayLayoutHelper
extends Node

const _UI := preload("res://scripts/ui/MiniGameUi.gd")

var _root: Control


func _ready() -> void:
	_root = owner as Control
	if _root == null:
		_root = get_parent() as Control
	if _root == null:
		return
	_apply()
	var viewport := _root.get_viewport()
	if viewport != null and not viewport.size_changed.is_connected(_on_viewport_resized):
		viewport.size_changed.connect(_on_viewport_resized)


func _on_viewport_resized() -> void:
	_apply()


func _apply() -> void:
	if _root == null:
		return
	_UI.apply_play_shell_layout(_root)
	var header := _root.find_child("MiniGamePlayHeader", true, false) as CanvasLayer
	if header != null:
		_UI.apply_play_header_layout(header)
	var hud := _root.find_child("Match3Hud", true, false) as Match3Hud
	if hud != null:
		_UI.apply_play_hud_layout(hud)
