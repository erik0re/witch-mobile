class_name PetStatsPanel
extends TextureRect
## Panel that unfolds under a pet's cell (My Pets list, pet card): one row per
## job (PetLevels.JOBS). Line one is "Lv X Name description"; line two is the
## XP bar with earned/needed in black. As wide as CellList's cell art, with no
## top edge (it hangs off the cell's bottom border). Call `update()` to refresh.

const INK := Color8(51, 47, 6)
const PAPER := Color8(138, 130, 78)
const WELL := Color8(164, 193, 107)
const XP_FILL := Color8(96, 128, 52)
## Art pixels.
const ROW_H := 10
const LABEL_RECT := Rect2i(2, 1, 53, 4)
const BAR_RECT := Rect2i(3, 6, 51, 3)
const LABEL_FONT_SIZE := 12
const XP_FONT_SIZE := 10
const XP_INK := Color(0, 0, 0, 1)

static var _art: Texture2D

var pet_uid := ""
var pixel_scale := 1
## Paper list width in screen px. 0 keeps the cell-art layout used on the pet card.
var paper_width := 0.0
var _levels: Array[Label] = []
var _xp_labels: Array[Label] = []
var _fills: Array[ColorRect] = []
var _paper_panel: Panel


static func create(uid: String, scale_px: int) -> PetStatsPanel:
	var panel := PetStatsPanel.new()
	panel.pet_uid = uid
	panel.pixel_scale = scale_px
	panel._build()
	return panel


func _build() -> void:
	name = "Stats"
	texture = art()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	custom_minimum_size = Vector2(texture.get_size()) * pixel_scale
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_PASS
	for i in PetLevels.JOBS.size():
		var top := Vector2i(0, i * ROW_H)
		var level := CellList.make_label("Level%d" % i, "", LABEL_FONT_SIZE)
		_place(level, Rect2i(LABEL_RECT.position + top, LABEL_RECT.size))
		add_child(level)
		_levels.append(level)
		var fill := ColorRect.new()
		fill.name = "Xp%d" % i
		fill.color = XP_FILL
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(fill)
		_fills.append(fill)
		var xp_label := CellList.make_label("XpText%d" % i, "", XP_FONT_SIZE)
		xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		xp_label.add_theme_color_override("font_color", XP_INK)
		xp_label.add_theme_constant_override("outline_size", 0)
		_place(xp_label, _bar_rect(i))
		add_child(xp_label)
		_xp_labels.append(xp_label)
	update()


func update() -> void:
	for i in PetLevels.JOBS.size():
		var job := PetLevels.JOBS[i]
		var xp := GameState.get_pet_job_xp(pet_uid, job)
		var level := PetLevels.level_for(xp)
		_levels[i].text = "Lv %d %s %s" % [level, PetLevels.job_name(job), bonus_text(pet_uid, job)]
		var need := PetLevels.xp_to_next(level)
		var into := PetLevels.xp_into_level(xp)
		_xp_labels[i].text = "Max" if need <= 0 else "%d/%d" % [into, need]
		var ratio := 1.0 if need <= 0 else clampf(float(into) / float(need), 0.0, 1.0)
		if paper_width > 0.0:
			_place_paper_bar(i, ratio)
		else:
			var bar := _bar_rect(i)
			_place(_fills[i], Rect2i(bar.position, bar.size))
			_fills[i].size.x *= ratio
		_fills[i].visible = ratio > 0.0


## Stretch this panel to the paper pet row and use the inventory paper colors.
func fit_paper(width: float) -> void:
	paper_width = width
	texture = null
	custom_minimum_size = Vector2(width, 28.0 * PetLevels.JOBS.size() + 8.0)
	size = custom_minimum_size
	if _paper_panel == null:
		_paper_panel = Panel.new()
		_paper_panel.name = "Paper"
		_paper_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_paper_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.96, 0.91, 0.78)
		style.border_color = Color(0.22, 0.16, 0.08)
		style.set_border_width_all(2)
		style.set_corner_radius_all(4)
		_paper_panel.add_theme_stylebox_override("panel", style)
		add_child(_paper_panel)
		move_child(_paper_panel, 0)
	for i in PetLevels.JOBS.size():
		var top := 6.0 + i * 28.0
		_levels[i].add_theme_color_override("font_color", Color(0.22, 0.16, 0.08))
		_levels[i].add_theme_constant_override("outline_size", 0)
		_levels[i].add_theme_font_size_override("font_size", 13)
		_levels[i].position = Vector2(8, top)
		_levels[i].size = Vector2(width - 16.0, 14)
		_fills[i].position = Vector2(8, top + 15.0)
		_fills[i].size = Vector2(width - 16.0, 8)
		_xp_labels[i].add_theme_font_size_override("font_size", 11)
		_xp_labels[i].position = Vector2(8, top + 14.0)
		_xp_labels[i].size = Vector2(width - 16.0, 10)
	update()


func _place_paper_bar(index: int, ratio: float) -> void:
	var width := maxf(0.0, paper_width - 16.0)
	_fills[index].position = Vector2(8, 6.0 + index * 28.0 + 15.0)
	_fills[index].size = Vector2(width * ratio, 8)


## The bonus `job`'s level gives pet `uid`, e.g. "+4%".
static func bonus_text(uid: String, job: String) -> String:
	return bonus_text_for_level(job, GameState.get_pet_job_level(uid, job))


## The bonus a pet has at `level` of `job`, e.g. "+4%".
## Counted from level 1, so level 1 shows +0%.
static func bonus_text_for_level(job: String, level: int) -> String:
	if job not in PetLevels.JOBS:
		return ""
	return "+%d%%" % PetLevels.bonus_percent_at(job, level)


static func _bar_rect(row: int) -> Rect2i:
	return Rect2i(BAR_RECT.position + Vector2i(0, row * ROW_H), BAR_RECT.size)


static func art() -> Texture2D:
	if _art != null:
		return _art
	var w := CellList.CELL_TEX.get_width()
	var h := ROW_H * PetLevels.JOBS.size() + 1
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(PAPER)
	img.fill_rect(Rect2i(0, 0, 1, h), INK)
	img.fill_rect(Rect2i(w - 1, 0, 1, h), INK)
	img.fill_rect(Rect2i(0, h - 1, w, 1), INK)
	for i in PetLevels.JOBS.size():
		if i > 0:
			img.fill_rect(Rect2i(2, i * ROW_H, w - 4, 1), INK)
		var bar := _bar_rect(i)
		img.fill_rect(bar.grow(1), INK)
		img.fill_rect(bar, WELL)
	_art = ImageTexture.create_from_image(img)
	return _art


func _place(control: Control, art_rect: Rect2i) -> void:
	control.position = Vector2(art_rect.position * pixel_scale)
	control.size = Vector2(art_rect.size * pixel_scale)
