extends SceneTree
func _init():
	var img := Image.new()
	img.load("res://assets/witchy_wings/cloud_hill_texture.png")
	img.convert(Image.FORMAT_RGBA8)
	var w:=img.get_width(); var h:=img.get_height()
	# Sample top 30 rows luma histogram
	var buckets := PackedInt32Array(); buckets.resize(26); buckets.fill(0)
	for y in range(mini(40,h)):
		for x in range(w):
			var c:=img.get_pixel(x,y)
			var L:=int(0.299*c.r*255+0.587*c.g*255+0.114*c.b*255)
			buckets[clampi(L/10,0,25)] += 1
	print("luma hist top40 rows (decades):")
	for i in range(26):
		if buckets[i]>0:
			print("  ", i*10, "-", i*10+9, ": ", buckets[i])
	# Sample specific columns - pale cushion depth until dark
	for x in [50,150,250,350,450]:
		var first_dark:=-1; var first_mid:=-1
		for y in range(h):
			var c:=img.get_pixel(x,y)
			var L:=0.299*c.r*255+0.587*c.g*255+0.114*c.b*255
			if first_mid<0 and L<=210: first_mid=y
			if first_dark<0 and L<=160: first_dark=y
			if first_dark>=0 and first_mid>=0: break
		print("col ",x," first L<=210@",first_mid," L<=160@",first_dark)
	quit()
