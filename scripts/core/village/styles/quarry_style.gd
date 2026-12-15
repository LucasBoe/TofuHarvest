@tool
class_name QuarryStyle
extends BuildingStyle
## Quarry: the mason's (Buildings.CRAFTS) - a knoll of grey rock at the back
## of a dusty yard, its front cut back in steps, shear legs over the lowest
## step with a block hanging on the rope, cut blocks stacked in the yard and a
## little reed-roofed shelter beside the rock. The stone comes out of here.
## Never on swamp (Buildings.PLACEABLE).

@export_group("Yard")
@export_range(0.8, 2.0, 0.01) var width := 1.25
@export_range(0.6, 1.6, 0.01) var depth := 1.05
@export_group("Rock")
## The rock's share of the yard's width and depth (at the back left), and
## its height.
@export_range(0.4, 0.9, 0.01) var rock_width := 0.64
@export_range(0.3, 0.8, 0.01) var rock_depth := 0.6
@export_range(0.3, 1.2, 0.01) var rock_height := 0.42
## Steps cut into its front, each a step lower toward the yard.
@export_range(1, 5) var steps := 3
## The weathered rock; its fresh cuts (the step tops, the blocks) stay lighter.
@export var rock_tint := Color(0.62, 0.63, 0.66)
@export_group("Blocks")
## Cut blocks stacked in the yard (a pyramid, the bottom row three long).
@export_range(0, 6) var stacked_blocks := 6
## Shear legs at the left end of the steps, a block hanging on their rope.
@export var shear_legs := true
@export_group("Shelter")
@export_range(0.25, 0.6, 0.01) var shelter_width := 0.36
@export_range(0.25, 0.6, 0.01) var shelter_height := 0.36
