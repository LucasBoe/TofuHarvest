class_name WorldEconomy
extends RefCounted
## The settlement's stock of resources. Workers add what they deliver and
## take what they consume; the HUD listens to `changed`.

signal changed(resource: String, amount: int, delta: int)

## Display order and starting stock.
const START := {
	"wood": 40, "planks": 4, "stone": 12, "grain": 25, "charcoal": 0, "water": 30, "coin": 100,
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


func add(resource: String, n: int) -> void:
	stock[resource] = amount(resource) + n
	changed.emit(resource, stock[resource], n)


## Takes n if available; false (and nothing taken) otherwise.
func take(resource: String, n: int) -> bool:
	if amount(resource) < n:
		return false
	stock[resource] = amount(resource) - n
	changed.emit(resource, stock[resource], -n)
	return true
