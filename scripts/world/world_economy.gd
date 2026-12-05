class_name WorldEconomy
extends RefCounted
## The settlement's stock of resources. Workers add what they deliver and
## take what they consume; the HUD listens to `changed`.

signal changed(resource: String, amount: int, delta: int)
## The same changes without building: production and running consumption
## (workshops' inputs), not the materials going into sites or coming back
## from cancelled ones. What the HUD's rates count.
signal flowed(resource: String, delta: int)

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
func add(resource: String, n: int, building := false) -> void:
	stock[resource] = amount(resource) + n
	changed.emit(resource, stock[resource], n)
	if not building:
		flowed.emit(resource, n)


## Takes n if available; false (and nothing taken) otherwise. `building`:
## material for a building site (not consumption).
func take(resource: String, n: int, building := false) -> bool:
	if amount(resource) < n:
		return false
	stock[resource] = amount(resource) - n
	changed.emit(resource, stock[resource], -n)
	if not building:
		flowed.emit(resource, -n)
	return true
