@tool
class_name BuildingStyle
extends Resource
## The tweakable look of one building type, saved as res://buildings/<id>.tres:
## its size and turn in the village, its deco pool, plus the type's own shape
## values (the subclasses). Edit it in the inspector - the BuildingModel nodes
## in scenes/buildings/ rebuild while you change it; the game reads it on start.

@export_group("Village")
## Size relative to the standard building scale.
@export_range(0.5, 2.0, 0.01) var scale := 1.0
## Turned this far out of facing the camera (radians; left or right at random,
## the clan hall always the same way): a three-quarter view.
@export_range(0.0, 1.2, 0.01) var yaw := 0.4
@export_group("Deco pool")
## Free-standing deco placed around the building, in this order, wherever its
## cell still has room once all buildings stand.
@export var deco: Array[DecoEntry] = []


## All exported values (deco entries included) as one string, so editor
## previews can tell when something changed.
func signature() -> String:
	var parts := PackedStringArray()
	for p in get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.usage & PROPERTY_USAGE_STORAGE and p.name != "deco":
			parts.append("%s=%s" % [p.name, var_to_str(get(p.name))])
	for e in deco:
		parts.append("%s:%s" % [e.item, e.chance] if e else "-")
	return ";".join(parts)
