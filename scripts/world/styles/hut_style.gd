@tool
class_name HutStyle
extends BuildingStyle
## Hut: a thatched A-frame reaching down to the ground; variants 2-3 stand on
## stilts with a deck and stairs.

@export_group("A-frame")
## Ridge length (front to back).
@export_range(0.6, 2.0, 0.01) var length := 1.02
## Width at the eaves.
@export_range(0.6, 2.0, 0.01) var width := 0.97
@export_range(40.0, 80.0, 1.0) var roof_pitch := 64.0
@export_range(0.0, 0.4, 0.01) var eave_overhang := 0.14
@export_range(0.03, 0.3, 0.005) var thatch_thickness := 0.13
@export_range(0.0, 1.5, 0.01) var horn_length := 0.6
## Random spread of size and pitch between huts.
@export_range(0.0, 0.25, 0.01) var variation := 0.07
@export_group("On stilts (variants 2-3)")
@export_range(0.1, 1.0, 0.01) var stilt_height := 0.36
## How far the deck reaches past the hut on each side.
@export_range(0.1, 1.0, 0.01) var deck_margin := 0.5
