extends SceneTree
## Bake hand / wand-grip anchors for short-body wand_wave.
##
## Hand = tip of the waving arm on skin_medium (extreme outward column).
## Raised arms use the top of that column; hanging arms use the bottom —
## so the wand starts in the hand, waves, and returns (not neck → hand → neck).
## Runtime offset = hand - opaque wand grip.
##
## Godot ... --headless --path . -s res://tools/bake_hand_anchors_cli.gd

const CATALOG := preload("res://scripts/character/CharacterPartCatalog.gd")
const STORE_SCRIPT := preload("res://scripts/character/CharacterAnchorStore.gd")

const STATES: Array[Dictionary] = [
	{"pose": "front", "stride": "wand_wave", "frames": 4},
	{"pose": "back", "stride": "wand_wave", "frames": 4},
	{"pose": "se", "stride": "wand_wave", "frames": 4},
	{"pose": "sw", "stride": "wand_wave", "frames": 4},
]

## Y band around the shoulder used to decide raised vs hanging arm.
const SHOULDER_Y := 18.0
const RAISE_SLACK_Y := 6.0


func _init() -> void:
	call_deferred("_run")


func _load_png(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _arm_hand(medium: Texture2D, prefer_left: bool) -> Vector2:
	if medium == null:
		return Vector2(-1.0, -1.0)
	var img: Image = medium.get_image()
	if img == null:
		return Vector2(-1.0, -1.0)
	if img.is_compressed():
		img = img.duplicate()
		img.decompress()
	var w := img.get_width()
	var h := img.get_height()
	var max_out := -1
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a <= 0.04:
				continue
			var out := (w - 1 - x) if prefer_left else x
			max_out = maxi(max_out, out)
	if max_out < 0:
		return Vector2(-1.0, -1.0)
	var min_y := 999
	var max_y := -1
	var sum_x := 0.0
	var n := 0
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a <= 0.04:
				continue
			var out := (w - 1 - x) if prefer_left else x
			## Only the extreme outward column — the arm tip, not the torso.
			if out != max_out:
				continue
			min_y = mini(min_y, y)
			max_y = maxi(max_y, y)
			sum_x += float(x) + 0.5
			n += 1
	if n <= 0 or max_y < min_y:
		return Vector2(-1.0, -1.0)
	var cx := sum_x / float(n)
	var mid_y := float(min_y + max_y) * 0.5
	## Raised arm sits above the shoulder band → hand at top of the tip.
	## Hanging / lowered arm → hand at bottom of the tip.
	var hand_y := (
		float(min_y) + 0.5
		if mid_y < SHOULDER_Y + RAISE_SLACK_Y
		else float(max_y) + 0.5
	)
	return Vector2(cx, hand_y)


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
