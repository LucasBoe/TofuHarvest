extends Node
## Test: what one player upgrades, takes down or walls in with stone is to be
## seen on the other's screen (Neighbours: raise, upgraded, gone, walls).
##   tools/mplab.py --players 2 --seed 11 --time 60 --script tools/tests/mp_rebuilt.gd --grep '^RE'
## "RE ok ..." / "RE WRONG ..." for each thing looked at.

var level: MultiplayerLevel
var me := 0
var _marks := {}


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	Net.told.connect(func(slot: int, kind: StringName, d: Array) -> void:
		if kind == &"re":
			_marks[d[0]] = (_marks.get(d[0], []) as Array) + [slot])
	while true:
		await get_tree().process_frame
		var l := get_tree().current_scene as MultiplayerLevel
		if l != null and Net.running and l.neighbours != null:
			level = l
			break
	me = Net.my_slot
	var con := level.map.settlements[0].construction
	var mine := {}
	await _together("start")
	if me == 0:
		for id: String in ["hut", "forge", "farm"]:
			mine[id] = _build(id)
			check(mine[id] != null, "built a " + id)
	await _together("built")
	if me == 1:
		for id: String in ["hut", "forge", "farm"]:
			check(_theirs(id) != null, "their %s is here" % id)
	await _together("seen")
	var forge := _theirs("forge")
	var before: Mesh = (forge.node as MeshInstance3D).mesh if forge else null
	if me == 0:
		for id: String in ["hut", "forge"]:
			check(con.start_upgrade(mine[id]), "upgrade of the %s ordered" % id)
			con.finish_now(mine[id].cell_id)
	await _together("upgraded")
	await _wait(3.0)
	if me == 1:
		var house := _theirs("town_house")
		check(house != null and _theirs("hut") == null, "their hut is a town house")
		if house:
			check((house.node as MeshInstance3D).mesh.get_aabb().size.y > 2.0 \
				and (house.node as MeshInstance3D).material_override == null, "it stands, finished")
			check(_others().count(house) == 1, "it is there once")
		check(forge != null and forge.upgrade == "arms" and (forge.node as MeshInstance3D).mesh != before, "their forge is a weapon smithy")
	else:
		print("RE info house ", mine.hut.def_id, " ", mine.hut.footprint)
	await _together("looked")
	var nodes := {}
	for id: String in ["town_house", "forge", "farm"]:
		nodes[id] = _theirs(id)
	if me == 0:
		for id: String in ["hut", "forge", "farm"]:
			check(con.take_down(mine[id]), "taking down the %s ordered" % id)
			con._gone(con._strip_of(mine[id]))
	await _together("down")
	if me == 1:
		for id: String in nodes:
			var b: PlacedBuilding = nodes[id]
			check(b != null and _theirs(id) == null and not is_instance_valid(b.node) and not level.map.village()._solid.has(b.footprint),
				"their %s is gone" % id)
		check(level.neighbours._apart[0].mirrors.is_empty(), "nothing of theirs is left over")
	await _together("gone")
	var walls := level.map.palisades()
	var cell := _middle()
	if me == 0:
		level.zones.plan(cell, Zones.STONE_WALL)
		for loop: Array in walls._loops.duplicate():
			for s: Palisades.Stake in loop:
				if s.plan and s.town >= 0:
					walls.set_stake(s)
	await _together("walled")
	check(walls.stands_round(cell) and walls.is_stone(cell), "the wall stands, of stone")
	await _together("walls seen")
	if me == 0:
		level.zones.plan(cell, Zones.PALISADE_OFF)
	await _together("wall off")
	check(not walls.has_cell(cell), "the wall is gone")
	print("RE end")
	await _wait(1.0)
	get_tree().quit()


func check(ok: bool, what: String) -> void:
	print("RE %s %s: %s" % ["ok   " if ok else "WRONG", Net.my_name, what])


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _together(what: String) -> void:
	Net.tell(&"re", [what])
	while (_marks.get(what, []) as Array).size() < Net.starts - 1:
		await get_tree().process_frame
	await _wait(0.5)


func _others() -> Array:
	return level.map.village().others_buildings


func _theirs(id: String) -> PlacedBuilding:
	for b: PlacedBuilding in _others():
		if b.def_id == id:
			return b
	return null


## Building `id` of ours, up at once, on the nearest cell that takes it.
func _build(id: String) -> PlacedBuilding:
	var con := level.map.settlements[0].construction
	var own: Vector2 = level.map.village().starts[me].center
	var cells := level.map.generator.cells
	var ids := range(cells.size())
	ids.sort_custom(func(a: int, b: int) -> bool: return cells[a].centroid.distance_to(own) < cells[b].centroid.distance_to(own))
	for c: int in ids.slice(0, 80):
		if not level.zones.orderable(c):
			continue
		for o: Dictionary in level.zones.options(c):
			if o.id != id or (o.reason != "" and not o.get("needs_people", false) and not o.get("far", false)):
				continue
			var n := level.map.village().buildings.size()
			if con.start(c, id):
				con.finish_now(c)
				if level.map.village().buildings.size() > n:
					return level.map.village().buildings.back()
	return null


func _middle() -> int:
	var st := level.map.village().starts
	var m: Vector2 = (st[0].center + st[1].center) * 0.5
	var cells := level.map.generator.cells
	var ids := range(cells.size()).filter(func(id: int) -> bool: return level.zones.orderable(id) or level.map.palisades().has_cell(id))
	ids.sort_custom(func(a: int, b: int) -> bool: return cells[a].centroid.distance_to(m) < cells[b].centroid.distance_to(m))
	return ids[0]
