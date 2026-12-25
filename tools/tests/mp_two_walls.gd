extends Node
## Test: two players order a palisade round the same cell, and the one's stands
## while the other's is only ordered (Neighbours._own_wall).
##   tools/mplab.py --players 2 --seed 11 --time 70 --script tools/tests/mp_two_walls.gd --grep '^TWO'
## "TWO ok ..." / "TWO WRONG ..." for each thing looked at.

var level: MultiplayerLevel
var walls: Palisades
var me := 0
var cell := -1
var _marks := {} # step -> who has come so far


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	Net.told.connect(func(slot: int, kind: StringName, d: Array) -> void:
		if kind == &"two":
			_marks[d[0]] = (_marks.get(d[0], []) as Array) + [slot]
			if slot == 0 and cell < 0:
				cell = d[1])
	while true:
		await get_tree().process_frame
		var l := get_tree().current_scene as MultiplayerLevel
		if l != null and Net.running and l.neighbours != null:
			level = l
			break
	walls = level.map.palisades()
	me = Net.my_slot
	if me == 0:
		cell = _middle()
	await _together("start")

	print("TWO -- the first's stands, the second calls off his order")
	level.zones.plan(cell, Zones.PALISADE)
	check(_to_set() > 0, "my palisade is ordered")
	await _together("ordered")
	if me == 0:
		_set_mine()
	await _together("hers stands")
	if me == 0:
		check(walls.stands_round(cell), "mine stands")
	else:
		check(_to_set() > 0, "mine is still only ordered")
		check(_ring() == [Zones.PALISADE_OFF], "I can call my order off %s" % [_ring()])
		level.zones.plan(cell, Zones.PALISADE_OFF)
	await _together("called off")
	if me == 1:
		check(_to_set() == 0 and walls.stands_round(cell), "my order is gone, and hers is to be seen there (%d still to set)" % _to_set())
		check(_ring().is_empty(), "hers is not mine to pull down")
		level.zones.plan(cell, Zones.PALISADE_OFF)
		check(walls.has_cell(cell), "nor do I get it down")
	else:
		check(walls.stands_round(cell), "mine still stands")
	await _together("hers still there")
	if me == 0:
		level.zones.plan(cell, Zones.PALISADE_OFF)
	await _together("hers down")
	check(not walls.has_cell(cell), "nothing stands there any more")

	print("TWO -- the first's is pulled down while the second's is only ordered")
	level.zones.plan(cell, Zones.PALISADE)
	await _together("ordered again")
	if me == 0:
		_set_mine()
	await _together("hers stands again")
	if me == 0:
		level.zones.plan(cell, Zones.PALISADE_OFF)
	await _together("hers down again")
	if me == 1:
		check(_to_set() > 0, "my order stays (%d to set)" % _to_set())
		_set_mine()
	else:
		check(not walls.has_cell(cell), "nothing to be seen of his order")
	await _together("his stands")
	check(walls.stands_round(cell), "his stands, for both")
	if me == 0:
		check(_ring().is_empty(), "his is not mine to pull down")
	await _together("looked at")
	if me == 1:
		level.zones.plan(cell, Zones.PALISADE_OFF)
	await _together("his down")
	check(not walls.has_cell(cell), "nothing stands there any more")

	print("TWO -- both stand")
	level.zones.plan(cell, Zones.PALISADE)
	await _together("ordered a third time")
	_set_mine()
	await _together("both stand")
	check(walls.stands_round(cell), "mine stands")
	await _together("seen")
	if me == 0:
		level.zones.plan(cell, Zones.PALISADE_OFF)
	await _together("one down")
	check(walls.stands_round(cell), "his stands, for both")
	if me == 1:
		check(_ring() == [Zones.PALISADE_OFF], "mine is mine to pull down")
	await _together("seen too")
	if me == 1:
		level.zones.plan(cell, Zones.PALISADE_OFF)
	await _together("both down")
	check(not walls.has_cell(cell), "nothing stands there any more")
	print("TWO end")
	await get_tree().create_timer(2.0, true, false, true).timeout
	get_tree().quit()


func check(ok: bool, what: String) -> void:
	print("TWO %s %s: %s" % ["ok   " if ok else "WRONG", Net.my_name, what])


## Everyone is as far, and has heard what the others did before.
func _together(what: String) -> void:
	Net.tell(&"two", [what, cell])
	while (_marks.get(what, []) as Array).size() < Net.starts - 1:
		await get_tree().process_frame
	await get_tree().create_timer(0.5, true, false, true).timeout


## A cell about half way that can be built in.
func _middle() -> int:
	var st := level.map.village().starts
	var m: Vector2 = (st[0].center + st[1].center) * 0.5
	var cells := level.map.generator.cells
	var ids := range(cells.size()).filter(func(id: int) -> bool: return level.zones.orderable(id))
	ids.sort_custom(func(a: int, b: int) -> bool: return cells[a].centroid.distance_to(m) < cells[b].centroid.distance_to(m))
	return ids[0]


## Our own planned stakes set, one by one, as the carpenter does.
func _set_mine() -> void:
	for loop: Array in walls._loops.duplicate():
		for s: Palisades.Stake in loop:
			if s.plan and s.town >= 0:
				walls.set_stake(s)


func _to_set() -> int:
	var n := 0
	for loop: Array in walls._loops:
		for s: Palisades.Stake in loop:
			n += int(s.plan)
	return n


## What the cell's ring offers of palisades.
func _ring() -> Array:
	return level.zones.options(cell).map(func(o: Dictionary) -> String: return String(o.id)).filter(func(id: String) -> bool: return id.begins_with("palisade"))
