class_name Economy
extends RefCounted
## The settlement's stock of resources. Workers add what they deliver and
## take what they consume; the HUD listens to `changed`.

signal changed(resource: String, amount: int, delta: int)
## Production and consumption by activity. Construction counts when the
## material reaches the site, separately from the HUD's operating rates.
signal flowed(resource: String, delta: int, activity: String, construction: bool)

## The goods shown (shown()) changed: one was left out (leave_out), or the
## stock had a late good (one starting at 0, e.g. bog ore) for the first time.
signal goods_changed

## Display order and starting stock. Tools wear out with work (ToolWear);
## the smith makes them at the forge from bog ore ("ore", dug at a bog pit).
## Coal comes from the charburner's clamp (Villagers' BURNER); a weapon smithy
## needs it. Rope is made of reed at the ropewalk (Villagers' ROPEMAKER); the
## big boats need it, and nets, which the fishing boats need. Turf is peat (good_name): part of what every bog pit yields
## (Villagers.PEAT_EVERY); the fires burn it, the forge needs it.
## Bows and shields (a carpenter's workshop switched over to them,
## Villagers.set_bench) arm the archers and shield-bearers.
## (Raised after the 2026-12-15 playtest: x1.5, food x2.)
## No stone (the user, 2026-12-30: "remove starter stones"): the first comes from
## the gatherers, a quarry or trade, and shows in the bar from then on.
const START := {
	"reed": 15, "food": 50, "stone": 0, "wood": 60, "planks": 0, "turf": 12, "mud": 12, "ore": 0, "coal": 0, "herbs": 0, "rope": 0, "nets": 0, "tools": 8, "bows": 0, "shields": 0, "battle_axes": 0,
}

## Peat's key among the goods.
const PEAT := "turf"
## What a good is called where its key says something else.
const NAMES := {PEAT: "peat"}

var stock: Dictionary = {}
## Goods out of play on this map (leave_out; Chapter I: stone): none in the
## stock, and kept so across reset - a level's own say, not the map's.
var left_out := PackedStringArray()
## Goods the stock has held since the start (a late good shows from then on).
var _had := {}
## Use that wears a resource away bit by bit (resource -> Callable()
## returning {activity: units per in-game day}): the resource bar lists it
## by activity in place of the whole units taken, which go as WORN (tools:
## ToolWear.rates).
var wear_rates := {}
const WORN := "Worn out"


## Good `res` in words ("peat").
static func good_name(res: String) -> String:
	return NAMES.get(res, res)


func _init() -> void:
	reset()


func reset() -> void:
	stock = START.duplicate()
	for r in left_out:
		stock[r] = 0
	_had.clear()
	for r: String in stock:
		if int(stock[r]) > 0:
			_had[r] = true
		changed.emit(r, stock[r], 0)


## Takes good `res` out of play (a level's call: Chapter I has no stone):
## whatever of it is left in the stock goes (a story takes it out of the
## piles and storages first: Villagers.leave_out), it is not shown, and the
## buildings making it are not offered (Villagers.in_play).
func leave_out(res: String) -> void:
	if not left_out.has(res):
		left_out.append(res)
	var n := amount(res)
	if n > 0:
		stock[res] = 0
		changed.emit(res, 0, -n)
	goods_changed.emit()


## Puts good `res` back into play (leave_out), none of it in the stock yet.
func bring_in(res: String) -> void:
	var i := left_out.find(res)
	if i >= 0:
		left_out.remove_at(i)
		goods_changed.emit()


## Whether good `res` is in play on this map (not left out).
func in_play(res: String) -> bool:
	return not left_out.has(res)


## Whether the resource bar shows good `res`: in play, and in the starting
## stock or had since (bog ore shows once the first is dug).
func shown(res: String) -> bool:
	return in_play(res) and (int(START.get(res, 0)) > 0 or _had.has(res))


## The goods shown (shown()), in display order.
func goods() -> Array[String]:
	var out: Array[String] = []
	for r: String in START:
		if shown(r):
			out.append(r)
	return out


func amount(resource: String) -> int:
	return stock.get(resource, 0)


## `building`: a load coming back from a building site (not production).
func add(resource: String, n: int, building := false, activity := "") -> void:
	stock[resource] = amount(resource) + n
	changed.emit(resource, stock[resource], n)
	if n > 0 and not _had.has(resource):
		_had[resource] = true
		goods_changed.emit()
	if not building:
		flowed.emit(resource, n, activity, false)


## Takes n if available; false (and nothing taken) otherwise. `building`:
## material for a building site (not consumption).
func take(resource: String, n: int, building := false, activity := "") -> bool:
	if amount(resource) < n:
		return false
	stock[resource] = amount(resource) - n
	changed.emit(resource, stock[resource], -n)
	if not building:
		flowed.emit(resource, -n, activity, false)
	return true


## What the bar calls the trees that became planks.
const SAWN := "Sawn into planks"


## A trunk worth `n` wood was sawn: it never came into the store, so the books
## show it on both sides, as `felled_by`'s and as gone to the saw (the user,
## 2026-12-30: "how many wood we lost since it was made to planks").
func record_sawn(n: int, felled_by: String) -> void:
	flowed.emit("wood", n, felled_by, false)
	flowed.emit("wood", -n, SAWN, false)


## Record a delivered construction unit that was already taken from stock.
func record_construction_use(resource: String, activity: String) -> void:
	flowed.emit(resource, -1, activity, true)
