extends ForestHubBase
## Hub chrome for Forest Home (the cottage clearing). Map-specific systems live
## on ForestHome itself; this hub only names the map and area-map id.


func _map_node_name() -> String:
	return "ForestHome"


func _forest_area_id() -> String:
	return "home"
