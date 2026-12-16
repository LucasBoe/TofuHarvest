class_name Hearth
extends Node
## The village's big fire burns wood. One wood lasts BURN_DAY game hours by
## day and BURN_NIGHT at deep night (blended by `night`), taken from the
## store (`burn`: Villagers.burn_wood - out of the storage or pile nearest
## the fire, and only wood no building site needs: builds first; without
## it straight off Economy, activity "Fire"). With none left it sinks to embers
## (CentralFire.low) until wood comes in again, and `starved` says so.
## Only while `active` (Chapter I: once the village is his).
##   hearth.update(day_night.time_of_day, day_night.night, delta)

signal starved(on: bool)

const BURN_DAY := 12.0
const BURN_NIGHT := 4.0
## A jump in the clock longer than this (a skip, a dev start) burns nothing (h).
const MAX_STEP := 3.0
## How fast the flames sink and come back (share of the way per second).
const FADE := 0.35

var economy: Economy
## (at: Vector2) -> bool: one wood for the fire at `at` (Villagers.burn_wood).
var burn: Callable
var fire: CentralFire
var active := true
var starving := false

var _last := -1.0
var _due := 0.0


func update(time_of_day: float, night: float, delta: float) -> void:
	var hours := 0.0 if _last < 0.0 else fposmod(time_of_day - _last, 1.0) * 24.0
	_last = time_of_day
	if active and economy and hours <= MAX_STEP:
		_due += hours / lerpf(BURN_DAY, BURN_NIGHT, clampf(night, 0.0, 1.0))
		while _due >= 1.0:
			if _burn_one():
				_due -= 1.0
				_starve(false)
			else:
				_due = 1.0 # (owed: taken as soon as there is wood)
				_starve(true)
				break
	elif not active:
		_starve(false)
	if fire and is_instance_valid(fire):
		fire.low = move_toward(fire.low, 1.0 if starving else 0.0, FADE * delta)


func _burn_one() -> bool:
	if burn.is_valid():
		var at := Vector2(fire.global_position.x, fire.global_position.z) \
			if fire and is_instance_valid(fire) and fire.is_inside_tree() else Vector2.ZERO
		return bool(burn.call(at))
	return economy.take("wood", 1, false, "Fire")


func _starve(on: bool) -> void:
	if on != starving:
		starving = on
		starved.emit(on)
