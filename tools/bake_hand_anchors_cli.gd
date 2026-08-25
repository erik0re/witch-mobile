extends SceneTree
## Bake hand / wand-grip anchors for short-body wand_wave.
##
## Hand = palm near the arm tip on skin_medium.
## Side frame 1 often has the head as the extreme-X tip — prefer a tip below
## the shoulder when one exists so the wand starts in the hands, not on the scalp.
##
## Godot ... --headless --path . -s res://tools/bake_hand_anchors_cli.gd

const CATALOG := preload("res://scripts/character/CharacterPartCatalog.gd")
const STORE_SCRIPT := preload("res://scripts/character/CharacterAnchorStore.gd")

const STATES: Array[Dictionary] = [
	{"pose": "front", "stride": "wand_wave", "frames": 7},
	{"pose": "back", "stride": "wand_wave", "frames": 7},
	{"pose": "se", "stride": "wand_wave", "frames": 8},
	{"pose": "sw", "stride": "wand_wave", "frames": 8},
]

## Tip columns taller than this are treated as a raised vertical hand.
const RAISED_TIP_MIN_HEIGHT := 5
## Y at/above this is head/shoulder — don't treat head silhouette as the hand
## when a real arm tip exists below.
const SHOULDER_Y := 22
## Minimum opaque pixels for a below-shoulder tip to count as a real hand.
const BODY_TIP_MIN_PIXELS := 3


func _init() -> void:
	call_deferred("_run")


func _load_png(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _out_coord(x: int, w: int, prefer_left: bool) -> int:
	return (w - 1 - x) if prefer_left else x


func _arm_hand(medium: Texture2D, prefer_left: bool) -> Vector2:
	if medium == null:
		return Vector2(-1.0, -1.0)
	var img: Image = medium.get_image()
	if img == null:
		return Vector2(-1.0, -1.0)
	if img.is_compressed():
		img = img.duplicate()
		img.decompress()

	var global_tip := _find_tip(img, prefer_left, 0)
	if global_tip.max_out < 0:
		return Vector2(-1.0, -1.0)

	## If the extreme tip is on the head, prefer the arm tip below the shoulder.
	var tip := global_tip
	if global_tip.tip_max_y < SHOULDER_Y:
		var body_tip := _find_tip(img, prefer_left, SHOULDER_Y)
		if body_tip.max_out >= 0 and body_tip.outer_n >= BODY_TIP_MIN_PIXELS:
			tip = body_tip

	return _hand_from_tip(tip)


func _find_tip(img: Image, prefer_left: bool, y_min: int) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var max_out := -1
	for y in range(y_min, h):
		for x in w:
			if img.get_pixel(x, y).a <= 0.04:
				continue
			max_out = maxi(max_out, _out_coord(x, w, prefer_left))
	if max_out < 0:
		return {"max_out": -1}

	var tip_min_y := 999
	var tip_max_y := -1
	for y in range(y_min, h):
		for x in w:
			if img.get_pixel(x, y).a <= 0.04:
				continue
			if _out_coord(x, w, prefer_left) != max_out:
				continue
			tip_min_y = mini(tip_min_y, y)
			tip_max_y = maxi(tip_max_y, y)
	if tip_max_y < tip_min_y:
		return {"max_out": -1}

	var band_min := maxi(y_min, tip_min_y - 1)
	var band_max := mini(h - 1, tip_max_y + 1)
	var outer_sum := Vector2.ZERO
	var outer_n := 0
	var inner_sum := Vector2.ZERO
	var inner_n := 0
	var top_sum := Vector2.ZERO
	var top_n := 0
	var top_y := tip_min_y
	for y in range(band_min, band_max + 1):
		for x in w:
			if img.get_pixel(x, y).a <= 0.04:
				continue
			var out := _out_coord(x, w, prefer_left)
			if out < max_out - 1:
				continue
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			if out == max_out:
				outer_sum += p
				outer_n += 1
				if y <= tip_min_y + 1:
					top_sum += p
					top_n += 1
					top_y = mini(top_y, y)
			else:
				inner_sum += p
				inner_n += 1

	return {
		"max_out": max_out,
		"tip_min_y": tip_min_y,
		"tip_max_y": tip_max_y,
		"outer_sum": outer_sum,
		"outer_n": outer_n,
		"inner_sum": inner_sum,
		"inner_n": inner_n,
		"top_sum": top_sum,
		"top_n": top_n,
		"top_y": top_y,
	}


func _hand_from_tip(tip: Dictionary) -> Vector2:
	var outer_n: int = tip.outer_n
	var inner_n: int = tip.inner_n
	if outer_n <= 0 and inner_n <= 0:
		return Vector2(-1.0, -1.0)
	var tip_h: int = int(tip.tip_max_y) - int(tip.tip_min_y) + 1
	var top_n: int = tip.top_n
	if tip_h >= RAISED_TIP_MIN_HEIGHT and top_n > 0:
		## Raised arm: grip near the top of the tip (wand held up).
		var top_sum: Vector2 = tip.top_sum
		return Vector2(top_sum.x / float(top_n), float(tip.top_y) + 1.5)
	## Mid-wave / extended: prefer fist column one step in from the fingertips.
	if inner_n > 0:
		return tip.inner_sum / float(inner_n)
	return tip.outer_sum / float(outer_n)


func _run() -> void:
	var store = STORE_SCRIPT.load_store()
	if store == null:
		store = STORE_SCRIPT.new()
	var root := CATALOG.ROOT_HUMAN
	var grip: Vector2 = CATALOG.human_wand_content_grip()
	print("wand opaque grip=%s" % grip)
	var baked := 0
	for state in STATES:
		var pose: String = state.pose
		var stride: String = state.stride
		var frames: int = int(state.frames)
		var prefer_left := pose == "sw"
		for frame in range(1, frames + 1):
			var med := _load_png(root + "%s/%s/frame_%d/skin_medium.png" % [pose, stride, frame])
			if med == null:
				print("  skip %s/%s f%d" % [pose, stride, frame])
				continue
			var hand := _arm_hand(med, prefer_left)
			if hand.x < 0.0:
				print("  skip %s/%s f%d (no hand)" % [pose, stride, frame])
				continue
			store.set_hand_anchor("short", pose, stride, frame, hand)
			baked += 1
			var use_grip: Vector2 = CATALOG.human_wand_grip_point(pose, stride)
			print(
				"  hand short %s/%s f%d: %s off=%s"
				% [pose, stride, frame, hand, hand - use_grip]
			)
	var err: Error = store.save()
	if err != OK:
		push_error("bake_hand_anchors: save failed (%s)" % err)
		quit()
		return
	print("Baked %d hand anchors -> %s" % [baked, STORE_SCRIPT.STORE_PATH])
	quit()
