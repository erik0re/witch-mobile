class_name MenuPanelLayout
extends RefCounted
## The one size and place for the branch-framed menu panels (Character,
## Settings, Emotes, home menu, Adventure). The panel is laid out at
## LAYOUT_SIZE, scaled down only as far as needed to fit the screen width,
## shortened if the screen is too short, and centered between the top bar and
## the hotbar.

const LAYOUT_SIZE := Vector2(320.0, 700.0)
const MAX_SCALE := 1.0
const SIDE_CLEAR_PX := 10
const TOP_HUD_CLEAR_PX := 56


static func hotbar_reserve() -> float:
	return Hotbar.bar_size().y + ForestTopHud.HOTBAR_MARGIN_B


static func scale_for(viewport_size: Vector2) -> float:
	return minf(MAX_SCALE, (viewport_size.x - float(SIDE_CLEAR_PX * 2)) / LAYOUT_SIZE.x)


## Unscaled size the panel is laid out at.
static func layout_size(viewport_size: Vector2) -> Vector2:
	var max_h := (viewport_size.y - hotbar_reserve() - TOP_HUD_CLEAR_PX) / scale_for(viewport_size)
	return Vector2(LAYOUT_SIZE.x, minf(LAYOUT_SIZE.y, max_h))


## Where the scaled panel sits on screen.
static func screen_rect(viewport_size: Vector2) -> Rect2:
	var shown := layout_size(viewport_size) * scale_for(viewport_size)
	var gap_w := viewport_size.x - float(SIDE_CLEAR_PX * 2)
	var gap_h := viewport_size.y - TOP_HUD_CLEAR_PX - hotbar_reserve()
	var pos := Vector2(
		SIDE_CLEAR_PX + (gap_w - shown.x) * 0.5,
		TOP_HUD_CLEAR_PX + (gap_h - shown.y) * 0.5,
	)
	return Rect2(pos.floor(), shown)


## Sizes and places `panel` (whose parent covers the whole screen).
static func place(panel: Control, viewport_size: Vector2) -> void:
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.pivot_offset = Vector2.ZERO
	panel.position = screen_rect(viewport_size).position
	panel.size = layout_size(viewport_size)
	var s := scale_for(viewport_size)
	panel.scale = Vector2(s, s)
