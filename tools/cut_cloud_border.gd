extends SceneTree

## Cut pale cushion outside dark scallops; heal any thin vertical gaps.
const SRC := "res://assets/witchy_wings/cloud_hill_texture.png"
const DST_ABS := "C:/Users/erika/OneDrive/Documents/witch-mobile/assets/witchy_wings/cloud_hill_texture_noborder.png"
const PREVIEW_ABS := "C:/Users/erika/OneDrive/Documents/witch-mobile/tools/_cloud_noborder_preview.png"

const STRUCT_LUMA := 195.0
const WHITE_FRINGE := 238.0
## Columns whose top structure is below this are treated as gap candidates.
const GAP_TOP_Y := 80


func _init() -> void:
	var img := Image.new()
	if img.load(SRC) != OK:
		quit(1)
		return
	img.convert(Image.FORMAT_RGBA8)
	var src := img.duplicate()
	_column_cut(img)
	_heal_gaps(img, src)
	img.save_png(DST_ABS)
	_write_preview(img)
	_print_stats(img)
	print("wrote ", DST_ABS)
	quit(0)


func _luma(c: Color) -> float:
	return 0.299 * c.r * 255.0 + 0.587 * c.g * 255.0 + 0.114 * c.b * 255.0


func _is_structure(c: Color) -> bool:
	return c.a > 0.05 and _luma(c) <= STRUCT_LUMA


func _column_cut(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var top_y := PackedInt32Array()
	var bot_y := PackedInt32Array()
	top_y.resize(w)
	bot_y.resize(w)

	for x in range(w):
		top_y[x] = -1
		bot_y[x] = -1
		for y in range(h):
			if _is_structure(img.get_pixel(x, y)):
				if top_y[x] < 0:
					top_y[x] = y
				bot_y[x] = y

	# Prefer nearby healthy columns when this one looks like a seam/gap.
	for x in range(w):
		var unhealthy := top_y[x] < 0 or top_y[x] > GAP_TOP_Y
		if not unhealthy:
			continue
		for d in range(1, 48):
			var xl: int = x - d
			var xr: int = x + d
			if xl >= 0 and top_y[xl] >= 0 and top_y[xl] <= GAP_TOP_Y:
				top_y[x] = top_y[xl]
				bot_y[x] = bot_y[xl]
				break
			if xr < w and top_y[xr] >= 0 and top_y[xr] <= GAP_TOP_Y:
				top_y[x] = top_y[xr]
				bot_y[x] = bot_y[xr]
				break

	var t2 := top_y.duplicate()
	var b2 := bot_y.duplicate()
	for x in range(1, w - 1):
		if top_y[x] < 0:
			continue
		t2[x] = int(round((top_y[x - 1] + top_y[x] + top_y[x + 1]) / 3.0))
		b2[x] = int(round((bot_y[x - 1] + bot_y[x] + bot_y[x + 1]) / 3.0))
	top_y = t2
	bot_y = b2

	for x in range(w):
		var y0: int = top_y[x]
		var y1: int = bot_y[x]
		if y0 < 0:
			for y in range(h):
				var c0 := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(c0.r, c0.g, c0.b, 0.0))
			continue
		for y in range(h):
			if y < y0 or y > y1:
				var c := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))

	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			if c.a < 0.05 or _luma(c) < WHITE_FRINGE:
				continue
			var edge := false
			for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx < 0 or ny < 0 or nx >= w or ny >= h or img.get_pixel(nx, ny).a < 0.05:
					edge = true
					break
			if edge:
				img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))


func _heal_gaps(img: Image, src: Image) -> void:
	## Any nearly-empty column in the mid band is filled from nearest solid neighbors (from src).
	var w := img.get_width()
	var h := img.get_height()
	var density := PackedInt32Array()
	density.resize(w)
	for x in range(w):
		var n := 0
		for y in range(h):
			if img.get_pixel(x, y).a > 0.08:
				n += 1
		density[x] = n

	var median := 0
	var tmp: Array[int] = []
	for x in range(w):
		tmp.append(density[x])
	tmp.sort()
	median = tmp[int(tmp.size() / 2.0)]
	var threshold: int = maxi(int(median * 0.45), 20)
	print("heal density median=", median, " threshold=", threshold)

	for x in range(w):
		if density[x] >= threshold:
			continue
		var left := -1
		var right := -1
		for d in range(1, 64):
			if left < 0 and x - d >= 0 and density[x - d] >= threshold:
				left = x - d
			if right < 0 and x + d < w and density[x + d] >= threshold:
				right = x + d
			if left >= 0 and right >= 0:
				break
		var donor := left if left >= 0 else right
		if donor < 0:
			continue
		# Prefer closer donor; blend if both sides exist.
		for y in range(h):
			var c: Color
			if left >= 0 and right >= 0:
				var tl := float(x - left)
				var tr := float(right - x)
				var t := tl / maxf(tl + tr, 1.0)
				var cl := src.get_pixel(left, y)
				var cr := src.get_pixel(right, y)
				c = cl.lerp(cr, t)
				# Keep transparency from column cut silhouette via neighbor cut result:
				var al := img.get_pixel(left, y).a
				var ar := img.get_pixel(right, y).a
				c.a = lerpf(al, ar, t)
			else:
				c = src.get_pixel(donor, y)
				c.a = img.get_pixel(donor, y).a
			img.set_pixel(x, y, c)
		print("healed col ", x, " density was ", density[x])


func _print_stats(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var opaque := 0
	var tmin := h
	var tmax := 0
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.08:
				opaque += 1
	for x in range(w):
		for y in range(h):
			if img.get_pixel(x, y).a > 0.08:
				tmin = mini(tmin, y)
				tmax = maxi(tmax, y)
				break
	print("opaque=", opaque, " transparent=", w * h - opaque, " top span=", tmax - tmin)
	for p: Vector2i in [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, h - 1), Vector2i(w - 1, h - 1)]:
		print("corner ", p, " a=", snapped(img.get_pixel(p.x, p.y).a, 0.01))


func _write_preview(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var prev := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var mag := Color(1.0, 0.0, 1.0, 1.0)
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			if c.a < 0.08:
				prev.set_pixel(x, y, mag)
			else:
				prev.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
	prev.save_png(PREVIEW_ABS)
