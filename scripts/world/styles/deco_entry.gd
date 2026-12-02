@tool
class_name DecoEntry
extends Resource
## One entry of a building's deco pool: a free-standing item (BuildingGen.ITEMS)
## and the chance it is placed (if its cell still has room).

@export_enum("bell_tower", "barrel", "barrels", "bucket", "firewood", "log_pyramid", "hide_rack",
		"reed_stack", "sacks", "haystack", "garden", "baskets_produce", "drying_rack", "basket_berries",
		"basket_mushrooms", "basket_roots", "basket_fish", "fish_rack", "net_rack", "chopping_block",
		"sawhorse", "tarp", "spoil_heap", "shade", "barrow", "shovels", "stones") var item: String = "barrel"
@export_range(0.0, 1.0, 0.05) var chance := 1.0
