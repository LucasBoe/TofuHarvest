@tool
class_name TrainingCampStyle
extends BuildingStyle
## Training Camp: a trodden yard with a cloth tent at the back, a rack of
## spears beside it and straw dummies at the front, where villagers drill
## with the spear before they join the spearmen.

@export_group("Yard")
@export_range(0.8, 2.0, 0.01) var width := 1.2
@export_range(0.6, 1.8, 0.01) var depth := 1.0
@export_group("Tent")
@export_range(0.3, 1.2, 0.01) var tent_width := 0.6
@export_range(0.3, 1.0, 0.01) var tent_depth := 0.46
@export_range(0.3, 1.2, 0.01) var tent_height := 0.6
@export var tent_color := Color(0.86, 0.34, 0.28)
@export_group("Dummies")
@export_range(1, 3) var dummies := 2
@export_range(0.25, 0.7, 0.01) var dummy_height := 0.4
