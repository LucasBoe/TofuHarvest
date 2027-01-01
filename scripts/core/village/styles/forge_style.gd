@tool
class_name ForgeStyle
extends BuildingStyle
## Smithy (forge, ForgeGen): a bottle of clay with the fire in its mouth, the
## bellows and their lever at its left, a steep roof of boards at its right;
## out in front the anvil on a stump with the quench tub; a heap of charcoal
## and one of bog ore; all on a rough patch of trodden earth. Other folks'
## places (Village.add_outpost) have one too.

@export_group("Yard")
@export_range(1.0, 2.4, 0.01) var width := 1.5
@export_range(0.8, 2.0, 0.01) var depth := 1.2
## The trodden earth (on soil).
@export var yard_tint := Color(0.92, 0.95, 0.95)
@export_group("Furnace")
## The belly's radius, the top of the neck (the weapon smithy's is taller).
@export_range(0.2, 0.36, 0.01) var furnace_radius := 0.32
@export_range(0.8, 1.5, 0.01) var furnace_height := 1.2
## The clay (on daub): light, so it stands out against the dark ground.
@export var clay_tint := Color(1.0, 0.97, 0.92)
## Soot on it, round the mouth and at the top (1: none).
@export var soot := Color(0.62, 0.57, 0.52)
## The bellows' leather (on cloth).
@export var leather_tint := Color(0.82, 0.64, 0.5)
@export_group("Heaps")
@export_range(0, 50) var charcoal_lumps := 30
@export_range(0, 40) var ore_lumps := 18
@export var ore_tint := Color(1.0, 0.52, 0.32)
