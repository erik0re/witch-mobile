class_name ForestHubBase
extends CottagePlayHubBase
## Outdoor forest hubs (CottageHub, ForestTwoHub). HUD lives on CottagePlayHubBase.
## Subclasses keep map-specific systems (dialogue, NPCs, décor).


func _map_node_name() -> String:
	return "ForestHome"


func _background_color() -> Color:
	return ForestTopHud.FOREST_BG
