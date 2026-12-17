class_name WorkshopUpgradesPanel
extends UpgradesPanel
## Workshop upgrades. Each unlocked station has a row that buys one more table
## of that kind for TABLE_PRICE, until the shared grid has no open cells.

const TABLE_TEX := preload("res://assets/cottage/pet_shop/table.png")

var _spots: Label
var _kinds := WorkshopStations.all_kinds()
var _rows: Array[BuyRow] = []


func _title() -> String:
	return "Workshop Upgrades"


func _build_rows() -> void:
	_spots = make_label()
	_column.add_child(_spots)
	for kind in _kinds:
		_rows.append(add_buy_row(StringName("buy_%s" % kind), TABLE_TEX, WorkshopStations.table_name(kind), GameState.try_buy_workshop_table.bind(kind)))
	GameState.workshop_tables_changed.connect(_refresh)
	GameState.renown_changed.connect(_refresh)


func _refresh() -> void:
	var open_cells := GameState.workshop_open_cells()
	_spots.text = "Open spots %d / %d" % [open_cells, WorkshopCatalog.GRID_COUNT]
	for i in _kinds.size():
		var row := _rows[i]
		row.box.visible = GameState.workshop_station_unlocked(_kinds[i])
		if row.box.visible:
			var owned := GameState.get_workshop_table_count(_kinds[i])
			set_row(row, "Owned %d" % owned, WorkshopCatalog.TABLE_PRICE, open_cells <= 0)
