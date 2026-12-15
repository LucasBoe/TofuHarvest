@tool
class_name CharcoalStyle
extends BuildingStyle
## Charcoal clamp: a low dome of turf over smouldering wood, smoking from its
## top and a vent in its side (mesh meta "smoke"), a heap of finished
## charcoal beside it, billets stacked for the next burn, a rake leaning on
## it. The smiths' fuel (Village.add_outpost).

@export_group("Clamp")
@export_range(0.2, 0.7, 0.01) var radius := 0.4
@export_range(0.12, 0.5, 0.01) var height := 0.27
@export var turf_tint := Color(0.62, 0.6, 0.48)
@export_group("Heaps")
@export_range(0, 40) var charcoal_lumps := 22
@export_range(0, 4) var billet_rows := 3
