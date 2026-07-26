extends SceneTree

## Convert nearly-black BG to alpha for Witchy Wings hills + fireflies.
const JOBS: Array[Dictionary] = [
	{
		"src": "C:/Users/erika/Downloads/Untitled_Artwork (4).png",
		"dst": "C:/Users/erika/OneDrive/Documents/witch-mobile/assets/witchy_wings/hills_background.png",
		"crop_content": true,
	},
	{
		"src": "C:/Users/erika/Downloads/Untitled_Artwork (5).png",
		"dst": "C:/Users/erika/OneDrive/Documents/witch-mobile/assets/witchy_wings/fireflies.png",
		"crop_content": false,
	},
]


func _init() -> void:
	for job in JOBS:
		_process_job(job)
	quit(0)


func _luma(c: Color) -> float:
	return 0.299 * c.r * 255.0 + 0.587 * c.g * 255.0 + 0.114 * c.b * 255.0


func _process_job(job: Dictionary) -> void:
	var src_path: String = job["src"]
	var dst_path: String = job["dst"]
	var crop_content: bool = job.get("crop_content", false)
	var img := Image.new()
	var err := img.load(src_path)
	if err != OK:
		push_error("Failed to load %s (%s)" % [src_path, err])
		return
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var min_x := w
	var min_y := h
	var max_x := -1
	var max_y := -1
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			## Near-black canvas → transparent.
			if _luma(c) <= 18.0 and maxf(c.r, maxf(c.g, c.b)) < 0.12:
				img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
				continue
			if c.a < 0.05:
				continue
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x)
			max_y = maxi(max_y, y)
	if crop_content and max_x >= min_x and max_y >= min_y:
		## Keep a little bottom pad so the hill can sit flush.
		var pad := 1
		var x0 := maxi(min_x - pad, 0)
		var y0 := maxi(min_y - pad, 0)
		var x1 := mini(max_x + pad, w - 1)
		var y1 := mini(max_y + pad, h - 1)
		img = img.get_region(Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1))
		print("cropped ", src_path.get_file(), " to ", img.get_width(), "x", img.get_height())
	else:
		print("kept full ", src_path.get_file(), " ", w, "x", h)
	err = img.save_png(dst_path)
	if err != OK:
		push_error("Failed to save %s (%s)" % [dst_path, err])
		return
	print("wrote ", dst_path)
