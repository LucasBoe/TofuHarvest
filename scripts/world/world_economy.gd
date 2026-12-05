class_name WorldEconomy
extends RefCounted
## The settlement's stock of resources. Workers add what they deliver and
## take what they consume; the HUD listens to `changed`.

signal changed(resource: String, amount: int, delta: int)
## Production and consumption by activity. Construction counts when the
## material reaches the site, separately from the HUD's operating rates.
signal flowed(resource: String, delta: int, activity: String, construction: bool)

## Display order and starting stock.
const START := {
	"reed": 10, "food": 25, "stone": 12, "wood": 40, "turf": 8, "mud": 8,
}

var stock: Dictionary = {}


func _init() -> void:
	reset()


func reset() -> void:
	stock = START.duplicate()
	for r: String in stock:
		changed.emit(r, stock[r], 0)


func amount(resource: String) -> int:
	return stock.get(resource, 0)


## `building`: a load coming back from a building site (not production).
func add(resource: String, n: int, building := false, activity := "") -> void:
	stock[resource] = amount(resource) + n
	changed.emit(resource, stock[resource], n)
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


## Record a delivered construction unit that was already taken from stock.
func record_construction_use(resource: String, activity: String) -> void:
	flowed.emit(resource, -1, activity, true)
