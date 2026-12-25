class_name WorkshopUpgradesPanel
extends UpgradesPanel
## Workshop upgrades. Each unlocked station has a row that buys one more table
## of that kind for TABLE_PRICE, until the shared grid has no open cells.

var _spots: Label
var _kinds := WorkshopStations.all_kinds()
var _rows: Array[BuyRow] = []
var _slot2: BuyRow
var _slot3: BuyRow


func _title() -> String:
	return "Workshop Upgrades"


func _build_rows() -> void:
	_spots = make_label()
	_column.add_child(_spots)
	for kind in _kinds:
		_rows.append(add_buy_row(StringName("buy_%s" % kind), WorkshopFloor.table_texture(kind), WorkshopStations.table_name(kind), GameState.try_buy_workshop_table.bind(kind)))
	_slot2 = add_buy_row(&"workshop_slot_2", WorkshopFloor.table_texture("dry"), "Second Pet", _noop)
	_slot3 = add_buy_row(&"workshop_slot_3", WorkshopFloor.table_texture("dry"), "Third Pet", _noop)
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
	_fill_slot(_slot2, 2)
	_fill_slot(_slot3, 3)


func _fill_slot(row: BuyRow, slot: int) -> void:
	var open := GameState.workshop_slot_limit() >= slot
	var need := RenownUnlocks.job_slot_renown(slot, RenownUnlocks.DRYING_LEVEL)
	row.owned_label.text = "Open" if open else "Locked"
	row.price_label.text = "Renown %d" % need
	row.button.text = "Open" if open else "Locked"
	row.button.disabled = true
	row.button.self_modulate = Color.WHITE


func _noop() -> bool:
	return false
