class_name WorldConstruction
extends Node
## Construction sites for the buildings the lord orders (WorldZones).
##
## Each order puts one site in the cell's next free slot
## (WorldVillage.add_site): the model stands in its slot, squashed flat, and
## rises as material arrives. Builders (free villagers, WorldVillagers) ask for
## a task, fetch one unit of the building's cost from the stock, carry it to
## the site and work it in; when the last unit is in, the site becomes a real
## building (WorldVillage.finish_site) and `site_finished` fires (its crew
## moves in, paths and grass update).

signal site_finished(building: WorldBuilding)
## Every site of the cell is done.
signal cell_finished(cell_id: int)

## Height of a fresh site (fraction of the finished model).
const START_HEIGHT := 0.12

var village: WorldVillage
var _sites: Array[Site] = []


class Site:
	var building: WorldBuilding
	var cell := -1
	## Units still to fetch (one entry per unit, e.g. wood, wood, reed).
	var todo: Array[String] = []
	var total := 0
	var delivered := 0
	var scale := 1.0
	## Where builders work: in front of the entrance.
	var door := Vector2.ZERO


func setup(p_village: WorldVillage) -> void:
	village = p_village
	_sites.clear()


## Puts one site for b in the cell's next free slot (each order fills one
## slot; ordering again fills the next). Returns false if it does not fit.
func start(cell_id: int, b: String) -> bool:
	var wb := village.add_site(cell_id, b)
	if wb == null:
		return false
	var s := Site.new()
	s.building = wb
	s.cell = cell_id
	var cost: Dictionary = Buildings.PLACEABLE[b].get("cost", {"wood": 2})
	for res: String in cost:
		for k in int(cost[res]):
			s.todo.append(res)
	s.total = s.todo.size()
	s.scale = wb.node.basis.get_scale().x
	s.door = WorldVillagers._door(wb)
	_grow(s)
	_sites.append(s)
	return true


## Removes the cell's unfinished sites (finished buildings stay).
func cancel(cell_id: int) -> void:
	for s in _sites.duplicate():
		if s.cell == cell_id:
			village.remove_site(s.building)
			_sites.erase(s)


func has_sites(cell_id: int) -> bool:
	return _sites.any(func(s: Site) -> bool: return s.cell == cell_id)


## Next unit some site still needs, reserved for the asking builder:
## [Site, resource], or [] if there is nothing to fetch (or none of it in
## stock). The oldest site first.
func take_task(economy: WorldEconomy) -> Array:
	for s in _sites:
		for i in s.todo.size():
			if economy.amount(s.todo[i]) > 0:
				var res := s.todo[i]
				s.todo.remove_at(i)
				return [s, res]
	return []


## A reserved unit that was not delivered (no stock left, evening).
func release(s: Site, res: String) -> void:
	if _sites.has(s):
		s.todo.append(res)


func alive(s: Site) -> bool:
	return _sites.has(s)


## A builder worked a unit in: the site rises; the last one finishes it.
func deliver(s: Site) -> void:
	if not _sites.has(s):
		return
	s.delivered += 1
	_grow(s)
	if s.delivered < s.total:
		return
	_sites.erase(s)
	village.finish_site(s.building)
	site_finished.emit(s.building)
	if not has_sites(s.cell):
		cell_finished.emit(s.cell)


## Total progress of a cell's sites (0..1), -1 without sites.
func cell_progress(cell_id: int) -> float:
	var done := 0
	var total := 0
	for s in _sites:
		if s.cell == cell_id:
			done += s.delivered
			total += s.total
	return float(done) / total if total > 0 else -1.0


func _grow(s: Site) -> void:
	var f := lerpf(START_HEIGHT, 1.0, float(s.delivered) / maxf(s.total, 1))
	s.building.node.scale = Vector3(s.scale, s.scale * f, s.scale)
