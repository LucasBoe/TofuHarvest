class_name Hearth
extends Node
## The village's big fire burns wood or peat, whichever there is more of
## (Villagers.next_fuel). One of either lasts BURN_DAY game hours by
## day and BURN_NIGHT at deep night (blended by `night`), taken from the
## store (`burn`: Villagers.burn_fuel - out of the storage or pile nearest
## the fire, and only wood no building site needs: builds first; without
## it straight off Economy, activity "Fire"). With none left it sinks to embers
## (CentralFire.low) until some comes in again, and `starved` says so.
## Out of fuel, its light shrinks (the user, 2026-12-25: "Ohne Brennstoff
## schrumpft das sichere Licht, nach einem Abend Vorwarnung"): the first night
## without (COLD_HOURS of it) is the warning - low flames, the light as ever.
## Any night after that it is `shrunk` while there is nothing to burn: only its
## own cell is lit and safe (FireHeat.dim, by the level). Fuel brings the light
## back at once; a whole night burning, and the next lack is a warning again.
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
## (at: Vector2) -> bool: one wood or peat for the fire at `at` (Villagers.burn_fuel).
var burn: Callable
var fire: CentralFire
var active := true
var starving := false

## Its light has drawn in to its own cell (by night only).
var shrunk := false
## It had its night of warning: the next one without fuel it shrinks.
var warned := false
## Hours of a night without fuel that make it the warning.
const COLD_HOURS := 3.0
## The night, a little before the Stingers rise until they have gone (as the
## forward fires': LIGHT_AT, DOUSE_AT).
const DUSK := 0.68
const DAWN := 0.30
## Hours it went without this night so far.
var _cold := 0.0
var _was_night := false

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
				_due = 1.0 # (owed: taken as soon as there is some)
				_starve(true)
				break
	elif not active:
		_starve(false)
	_judge(time_of_day >= DUSK or time_of_day < DAWN, hours if hours <= MAX_STEP else 0.0)
	if fire and is_instance_valid(fire):
		fire.low = move_toward(fire.low, 1.0 if starving else 0.0, FADE * delta)


## The night so far (`warned`, `shrunk`).
func _judge(by_night: bool, hours: float) -> void:
	if not active:
		shrunk = false
		warned = false
		_cold = 0.0
	elif by_night:
		if starving:
			_cold += hours
	elif _was_night:
		if _cold >= COLD_HOURS:
			warned = true
		elif _cold <= 0.0:
			warned = false
		_cold = 0.0
	_was_night = by_night
	shrunk = active and by_night and starving and warned


## What to tell the player of a fire out of fuel ("": it burns).
func word() -> String:
	if not starving:
		return ""
	if shrunk:
		return "No fuel: its light has shrunk"
	if warned:
		return "No fuel: tonight its light shrinks"
	return "No fuel: tomorrow night its light shrinks" if _was_night else "No fuel: the fire burns low"


func _burn_one() -> bool:
	if burn.is_valid():
		var at := Vector2(fire.global_position.x, fire.global_position.z) \
			if fire and is_instance_valid(fire) and fire.is_inside_tree() else Vector2.ZERO
		return bool(burn.call(at))
	var peat := economy.amount(Economy.PEAT) > economy.amount("wood")
	return economy.take(Economy.PEAT if peat else "wood", 1, false, "Fire")


func _starve(on: bool) -> void:
	if on != starving:
		starving = on
		starved.emit(on)
