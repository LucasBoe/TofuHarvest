@tool
class_name ForgeStyle
extends BuildingStyle
## Smithy (forge): a poor bog-iron smithy, open toward the camera - back left
## the hearth of stacked stone (the coals glowing on it) with its stone
## chimney, the bellows and their lever; back right a low thatched shed of
## wattle; out in front the anvil on a stump with the quench tub; a heap of
## charcoal and one of bog ore; all on a rough patch of trodden earth.
## Nobody's to order (Buildings.DEFS only): other folks' places
## (Village.add_outpost) have one.

@export_group("Yard")
@export_range(1.0, 2.4, 0.01) var width := 1.5
@export_range(0.8, 2.0, 0.01) var depth := 1.2
## The trodden earth (on soil).
@export var yard_tint := Color(0.92, 0.95, 0.95)
## Soot on the cinders, the stones and the clay (1: none).
@export var soot := Color(0.62, 0.57, 0.52)
@export_group("Shed")
## The shed's share of the yard's depth (at the back), its wall height.
@export_range(0.15, 0.5, 0.01) var shed_depth := 0.3
@export_range(0.25, 0.7, 0.01) var wall_height := 0.4
@export_range(0.4, 1.1, 0.01) var roof_pitch := 0.92
@export var roof_tint := Color(0.8, 0.74, 0.68)
@export_group("Hearth")
## The hearth's height (to the coals), the chimney's top, its lean there
## and its width at the foot.
@export_range(0.12, 0.35, 0.01) var hearth_height := 0.24
@export_range(0.5, 1.4, 0.01) var chimney_height := 1.25
@export_range(0.0, 0.08, 0.005) var chimney_lean := 0.04
@export_range(0.15, 0.5, 0.01) var chimney_width := 0.3
## The hearth's and chimney's clay (on daub): light, so they stand out
## against the dark ground behind and the dark smith against them.
@export var clay_tint := Color(1.0, 0.97, 0.92)
## The bellows' leather (on cloth).
@export var leather_tint := Color(0.82, 0.64, 0.5)
@export_group("Heaps")
@export_range(0, 50) var charcoal_lumps := 30
@export_range(0, 40) var ore_lumps := 18
@export var ore_tint := Color(1.0, 0.52, 0.32)
