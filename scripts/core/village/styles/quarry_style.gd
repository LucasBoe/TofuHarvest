@tool
class_name QuarryStyle
extends BuildingStyle
## Quarry: the mason's (Buildings.CRAFTS) - a broad round pit cut down into the
## pale rock in rings (the terrain is cut away there, as for the digpit), its
## rim white with stone dust, shear legs with a block on the rope, squared
## blocks stacked beside it and a little reed-roofed shelter. The stone comes
## out of here. Only where bare rock shows (stone_ground.gd).

## The yard, square.
@export_range(1.6, 3.2, 0.01) var width := 2.6
@export_group("Pit")
@export_range(0.6, 1.5, 0.01) var radius := 1.16
@export_range(0.3, 1.2, 0.01) var depth := 0.56
## Rings down to the floor, each a ledge this wide.
@export_range(1, 4) var rings := 3
@export_range(0.1, 0.5, 0.01) var ledge := 0.29
@export_range(12, 40) var sides := 24
@export_group("Blocks")
## Cut blocks stacked in the yard (a pyramid, the bottom row three long).
@export_range(0, 6) var stacked_blocks := 6
## Shear legs over the pit's edge, a block hanging on their rope.
@export var shear_legs := true
@export_group("Shelter")
@export_range(0.25, 0.6, 0.01) var shelter_width := 0.36
@export_range(0.25, 0.6, 0.01) var shelter_height := 0.36
