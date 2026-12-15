@tool
class_name BoatyardStyle
extends BuildingStyle
## Boatyard: the boatwright's (Buildings.CRAFTS) - a slipway of log rails
## running down into the water across the front of a sandy yard, a hull half
## built on it (keel, stem and ribs, the lower strakes planked); at the back
## a small open shed under a reed roof and a rack of timber with a finished
## boat upturned on top.

@export_group("Yard")
@export_range(0.8, 2.0, 0.01) var width := 1.25
@export_range(0.6, 1.6, 0.01) var depth := 1.05
@export_group("Hull")
## The hull on the slipway: its length and beam, and how many of its
## strakes (planks along the side, four up to the gunwale) are on.
@export_range(0.5, 1.2, 0.01) var hull_length := 1.0
@export_range(0.18, 0.45, 0.01) var hull_beam := 0.36
@export_range(0, 4) var strakes := 3
@export_range(3, 11) var ribs := 7
## The finished boat upturned on top of the timber rack.
@export var upturned_boat := true
@export_group("Shed")
@export_range(0.25, 0.7, 0.01) var shed_width := 0.46
@export_range(0.25, 0.6, 0.01) var shed_depth := 0.36
@export_range(0.25, 0.7, 0.01) var post_height := 0.4
@export_group("Water")
## The water at the slipway's foot (0: none).
@export_range(0.0, 2.0, 0.01) var pool_size := 1.0
