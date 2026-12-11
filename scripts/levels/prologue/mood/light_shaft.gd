class_name LightShaft
extends Marker3D
## A hand-placed shaft of the evening light (PrologueMood picks up every one
## in the level): the last streaks of it, coming down along the mood's light
## onto where this stands - a spot deep in the library no window's own rays
## reach (the armillary's platform). Its rays fade in from high up and keep
## their strength down to the floor; there they make a pool `width` across
## (`stretch` times as long along the light), in streaks, and light what is
## round it (a glow: the floor, the railings, whatever stands in it). Dust
## drifts in it. Stand it on the floor where the light should land.
## `outdoors`: the garden's low sun instead (PrologueMood's sun_travel,
## shown in the garden's mood): rays only, no pool or glow - the sun itself
## lights the ground.

## Across the light where it lands (m).
@export var width := 4.4
## The pool this many times as long (along the light) as it is wide.
@export var stretch := 1.3
## How far back up the light its rays start (m).
@export var length := 13.0
@export_range(1, 16) var rays := 7
## Its rays' and pool's strength (1: like a window's own).
@export var strength := 1.5
## Its light on what is round it: this far (m), this strong.
@export var glow_reach := 4.0
@export var glow := 1.2
@export var outdoors := false
