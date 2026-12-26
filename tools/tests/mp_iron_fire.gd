extends Node
## Test: the iron in the ground and the shrinking fires are alike for everybody.
## Ada (player 0) digs iron out and her fire runs out of fuel; everybody says
## what they see of it:
##   tools/mplab.py --players 2 --seed 11 --time 40 --script tools/tests/mp_iron_fire.gd --grep '^IRON'
## The lines "IRON map" and "IRON after" must be the same for all; "IRON light"
## says how many of the cells Ada's fire heats are warm: all, one, all again.

var level: MultiplayerLevel


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	while not (Net.running and get_tree().current_scene is MultiplayerLevel and (get_tree().current_scene as MultiplayerLevel).neighbours):
		await get_tree().process_frame
	level = get_tree().current_scene
	var map := level.map
	await _wait(4.0)
	_say("map")
	var ada: int = map.village().starts[0].cell
	if Net.seat == 0:
		var pit := PlacedBuilding.new("digpit", _rich(), null, AABB(), PackedVector2Array())
		for i in 40:
			map.villagers()._dig_iron(pit)
	await _wait(3.0)
	_say("after")
	var lit := _warm(ada)
	print("IRON light at first: %d" % lit)
	var hearth := map.settlements[0].hearth
	if Net.seat == 0:
		hearth.set_process(false)
		level.set_process(false) # (its fire is told by hand)
		hearth.starving = true
		hearth.shrunk = true
		map.heat().dim(map.generator, ada, true)
	await _wait(12.0)
	print("IRON light out of fuel: %d" % _warm(ada))
	if Net.seat == 0:
		hearth.starving = false
		hearth.shrunk = false
		map.heat().dim(map.generator, ada, false)
	await _wait(12.0)
	print("IRON light with fuel: %d -> %s" % [_warm(ada), "ok" if _warm(ada) == lit else "WRONG"])


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _rich() -> int:
	var best := 0
	for c in level.map.generator.cells:
		if c.iron > level.map.generator.cells[best].iron:
			best = c.id
	return best


func _say(when: String) -> void:
	var all := PackedInt32Array()
	var sum := 0
	for c in level.map.generator.cells:
		all.append(c.iron)
		sum += c.iron
	print("IRON %s: %d lumps, hash %d" % [when, sum, hash(all)])


## How many cells round Ada's fire are warm by it.
func _warm(cell: int) -> int:
	var n := 0
	for id: int in level.map.heat()._given[cell]:
		if level.map.generator.cells[id].heat != FireHeat.Level.COLD:
			n += 1
	return n
