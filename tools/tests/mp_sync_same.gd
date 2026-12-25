extends "res://tools/tests/mp_sync.gd"
## Dev (tools/mplab.py --script tools/tests/mp_sync_same.gd -- --same=...):
## players do things at the very same moment (one computer: one clock).
##   --same=speed,pause,peg,near,cancel,tree,wall,unwall,adjoin,road,...
##   --same-gap=ms   each player that much after the one before (0)
##   --same-times=n  the speed ones so many times (6)
## Every step ends with a line "SAME {json}" of how each machine has it.

const STEP := 5.0 # real seconds from one to the next
var _t0 := 0.0
var _steps: PackedStringArray
var _at := -1
var _told := false
var _done_act := true
var _shown := true
var _start_ms := 0


func _ready() -> void:
	super()
	var all := String(args.get("same", "speed")).split(",")
	for s in all:
		for k in (int(args.get("same-times", "6")) if s in ["speed", "pause"] else 1):
			_steps.append(s)
	Net.told.connect(func(_slot: int, kind: StringName, d: Array) -> void:
		if kind == &"sync_t0":
			_t0 = d[0])


func _process(d: float) -> void:
	super(d)
	if level == null or not is_instance_valid(level):
		return
	if _start_ms == 0:
		_start_ms = Time.get_ticks_msec()
	if Net.hosting() and not _told and Time.get_ticks_msec() - _start_ms > 1500:
		_told = true
		_t0 = Time.get_unix_time_from_system() + 3.0
		Net.tell(&"sync_t0", [_t0])
	if _t0 <= 0.0:
		return
	var since := Time.get_unix_time_from_system() - _t0
	var k := floori(since / STEP)
	if k != _at and k >= 0:
		_at = k
		_done_act = false
		_shown = false
	if _at < 0 or _at >= _steps.size():
		return
	var into := since - _at * STEP
	if not _done_act and into >= Net.my_slot * float(args.get("same-gap", "0")) / 1000.0:
		_done_act = true
		_act(_steps[_at], _at)
	if not _shown and into >= STEP - 1.0:
		_shown = true
		_show(_steps[_at])


## A cell both could build in, about half way: with two free pegs at least.
var _mid := -1
func _middle() -> int:
	if _mid >= 0:
		return _mid
	var st := level.map.village().starts
	var m: Vector2 = (st[0].center + st[1].center) * 0.5
	var ids := range(level.map.generator.cells.size())
	ids.sort_custom(func(a: int, b: int) -> bool:
		return level.map.generator.cells[a].centroid.distance_to(m) < level.map.generator.cells[b].centroid.distance_to(m))
	for id: int in ids:
		if level.zones.orderable(id) and level.zones.ground_reason(id, "hut") == "" and level.spots.free_spots(id).size() >= 2:
			_mid = id
			break
	return _mid


var _peg_a := Vector3.INF
var _peg_b := Vector3.INF
var _wall_cells := []


func _act(what: String, k: int) -> void:
	var me := Net.my_slot
	var map := level.map
	match what:
		"speed":
			level.set_game_speed([[2.0, 4.0, 8.0, 1.0], [8.0, 1.0, 4.0, 2.0]][k % 2][me])
		"pause":
			level.set_game_speed(0.0 if (k + me) % 2 == 0 else 4.0)
		"one": # (one alone sets it right again)
			if me == 1:
				level.set_game_speed(1.0)
		"peg":
			var id := _middle()
			var free := level.spots.free_spots(id)
			_peg_a = free[0]
			_peg_b = free[1]
			if me < 2:
				level.zones.plan(id, "hut" if me == 0 else "storage", _peg_a)
		"near":
			if me < 2:
				level.zones.plan(_middle(), "hut", _peg_b if _peg_b != Vector3.INF else level.spots.free_spots(_middle())[me])
		"finish":
			level.construction.finish_now(_middle())
		"cancel":
			if me == 1:
				level.zones.plan(_middle(), "")
		"tree":
			var home := map.village().starts
			var mid: Vector2 = (home[0].center + home[1].center) * 0.5
			var trees := map.find_props("tree", mid, 90.0)
			trees.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(mid) < b.distance_to(mid))
			for i in mini(5, trees.size()):
				map.fell_tree_at(trees[i], map.village().center)
		"wall":
			if me < 2:
				level.zones.plan(_middle(), Zones.PALISADE)
		"unwall":
			if me == 1:
				level.zones.plan(_middle(), Zones.PALISADE_OFF)
		"unwall0":
			if me == 0:
				level.zones.plan(_middle(), Zones.PALISADE_OFF)
		"adjoin":
			var c := map.generator.cells[_middle()]
			if me == 0:
				level.zones.plan(c.id, Zones.PALISADE)
			elif me == 1:
				for n in c.neighbors:
					if level.zones.orderable(n):
						level.zones.plan(n, Zones.PALISADE)
						break
		"up":
			map.palisades().finish_now()
			map.palisades().closed.emit() # (finish_now tells the others nothing)
		"home": # (each his own cell)
			level.zones.plan(map.village().hearth_cell, Zones.PALISADE)
		"road": # (0 lays it, 1 takes the same away)
			_road(me != 0)
		"road2": # (it lies; both at once: 1 lays it again, 0 takes it away)
			_road(me == 0)
		"road0":
			if me == 0:
				_road(false)
		"town": # (each some houses and shops round his hall, standing at once)
			for b: String in ["carpenter", "hut", "hut", "storage", "training_camp", "food_storage", "woodcamp"]:
				if me == 1 or b in ["carpenter", "hut"]:
					_raise(b, me)
		"townwall": # (his cells with something in them)
			for id in _my_cells():
				level.zones.plan(id, Zones.PALISADE)
		"upown": # (his own machine puts his own up; the others by themselves)
			map.palisades().finish_now()
			map.palisades().closed.emit() # (finish_now tells the others nothing)
		"steal": # (0 pulls down what is 1's)
			if me == 0:
				_stolen = nb_walls(1)
				if not _stolen.is_empty():
					var id: int = _stolen[0]
					print("STEAL cell %d orderable %s ring %s" % [id, level.zones.orderable(id), level.zones.options(id).map(func(o: Dictionary) -> String: return "%s:%s" % [o.id, o.ok])])
					level.zones.plan(id, Zones.PALISADE_OFF)
		"close": # (0 walls in every cell round 1's hall cell that he may)
			if me == 0:
				var hall := int(map.village().starts[1].cell)
				var n := 0
				for id in map.generator.cells[hall].neighbors:
					if level.zones.orderable(id):
						map.palisades().add_cell(id, 0)
						n += 1
				print("CLOSE %d of %d cells" % [n, map.generator.cells[hall].neighbors.size()])
		"army": # (five men of each by 1's hall; 0's fall upon the others)
			if me < 2:
				var st := map.village().starts
				for i in 5:
					var man := map.spearmen().post(map.player_paths.walkable_position(st[1].spawn + Vector2(i * 1.2 - 2.4, 4.0 + me * 2.5)),
						["spear", "axe", "shield", "bow", "spear"][i])
					_army.append(man)
		"war": # (the first blow by hand: a fifth of one man's health)
			if me == 0:
				for o: Outlaws.Outlaw in level.neighbours._apart[1].foes.values():
					if o.soldier:
						level.outlaws.far_hurt.emit(o, 8.0, o.pos + Vector2(1, 0), _army[0])
						break
		"blows": # (0 at 1's hall and houses)
			if me == 0:
				for k2 in 3:
					var b: PlacedBuilding = map.village().starts[1].buildings[0]
					map.damage.strike(b, 9.0, Vector2(b.node.position.x + 5.0, b.node.position.z), true)
		"butt": # (0 at 1's palisade: one place, nine blows)
			if me == 0:
				for id: int in nb_walls(1):
					var c := map.generator.cells[id].centroid
					for loop: Array in map.palisades()._loops:
						for st2: Palisades.Stake in loop:
							if not st2.gate and st2.h >= 1.0 and st2.p.distance_to(c) < 11.0 and _butts < 9:
								_butts += 1
								map.palisades().butt(st2.p, 30.0, st2.p + (st2.p - c).normalized())
								if _butts % 3 != 0:
									map.palisades().butt(st2.p, 30.0, st2.p + (st2.p - c).normalized())
		"wait":
			pass
		"heal": # (0: two hurt men, one by 1's fire, one out in the cold)
			if me == 0:
				var st := map.village().starts
				for at: Vector2 in [st[1].spawn, (st[0].center + st[1].center) * 0.5]:
					var man := map.spearmen().post(map.player_paths.walkable_position(at))
					man.health = man.max_health * 0.4
					_healing.append(man)
		"cold": # (1 has no wood left: his fire goes out)
			if me == 1:
				var h := map.settlements[0].hearth
				h.burn = func(_at: Vector2) -> bool: return false
				h._due = 1.0
		"census":
			pass
	print("SAME-ACT ", what)


var _stolen := []
var _healing := []
var _army := []
var _butts := 0

func nb_walls(slot: int) -> Array:
	var w := level.neighbours._their_walls
	return w.keys().filter(func(id: int) -> bool: return int(w[id]) == slot)


func _my_cells() -> Array:
	var out := {}
	for b: PlacedBuilding in level.map.village().buildings:
		if b.def_id != "fire" and not Buildings.is_wild(b.def_id) and b.def_id != "woodcamp":
			out[b.cell_id] = true
	return out.keys()


func _raise(b: String, slot: int) -> void:
	var gen := level.map.generator
	var c0: Vector2 = level.map.village().starts[slot].center
	var ids := range(gen.cells.size())
	ids = ids.filter(func(id: int) -> bool: return gen.cells[id].centroid.distance_to(c0) < 40.0)
	ids.sort_custom(func(x: int, y: int) -> bool: return gen.cells[x].centroid.distance_to(c0) < gen.cells[y].centroid.distance_to(c0))
	for id: int in ids:
		if level.zones.orderable(id) and level.zones.ground_reason(id, b) == "" and level.construction.start(id, b):
			level.construction.finish_now(id)
			return
	print("RAISE no room for ", b)


## What this machine's own settlement has, and knows of the others' ground.
func _census() -> Dictionary:
	var map := level.map
	var v := map.villagers()
	var them := map.village().starts[1 - Net.my_slot] if Net.my_slot < 2 else map.village().starts[0]
	var fog := map.fog_of_war()
	var gen := map.generator
	var pegs := 0
	var foreign := 0
	for c in gen.cells:
		if c.centroid.distance_to(them.center) < 40.0:
			foreign += int(map.village().foreign(c.id))
			if level.zones.orderable(c.id):
				for s in level.spots.free_spots(c.id):
					pegs += int(level.spots._offered(c.id, s))
	var room := {}
	for r: String in ["wood", "food"]:
		room[r] = map.settlements[0].storage.storage_for(them.center, r) != null
	var stores := map.village().buildings.filter(func(b: PlacedBuilding) -> bool: return Buildings.is_storage(b.def_id)).size()
	var camps := map.village().buildings.filter(func(b: PlacedBuilding) -> bool: return b.def_id == "training_camp").size()
	return {"beds": v.housing(), "free_beds": v.free_beds(), "people": v.population(), "stores": stores, "camps": camps,
		"buildings": map.village().buildings.size(), "anchors": BuildRange.all_anchors(level.zones, "").size(),
		"their_hall_explored": fog.explored(them.center), "their_hall_seen": fog.seen(them.center), "their_cells_closed": foreign, "pegs_offered_by_them": pegs,
		"carpenters": v.carpenter_count(), "roster": v.roster().size(), "wood": map.economy.amount("wood"), "near_store": room,
		"torch_points": map.torch_points().size(), "lookouts": map.lookouts.size(), "fires": map.village().fires.size()}


## Whether one gets from 1's hall out to the middle of the map on foot.
func _way_out() -> Dictionary:
	var map := level.map
	var from: Vector2 = map.player_paths.walkable_position(map.village().starts[1].spawn)
	var to: Vector2 = map.player_paths.walkable_position((map.village().starts[0].center + map.village().starts[1].center) * 0.5)
	var way: PackedVector2Array = map.player_paths.path(from, to)
	var l := 0.0
	for i in way.size() - 1:
		l += way[i].distance_to(way[i + 1])
	return {"points": way.size(), "ends_off_m": snappedf(way[-1].distance_to(to), 0.1) if not way.is_empty() else -1.0, "long": snappedf(l, 0.1), "straight": snappedf(from.distance_to(to), 0.1)}


func _road(away: bool) -> void:
	if Net.my_slot > 1:
		return
	var map := level.map
	var st := map.village().starts
	var a: Vector2 = st[0].center
	var b: Vector2 = st[1].center
	map.set_road_tool(true)
	var p := a.lerp(b, 0.35)
	map.road_hover(Vector3(p.x, 0, p.y))
	map.road_click(away)
	p = a.lerp(b, 0.65)
	map.road_hover(Vector3(p.x, 0, p.y))
	map.road_click(away)
	map.set_road_tool(false)


func _show(what: String) -> void:
	var map := level.map
	var nb := level.neighbours
	var out := {"what": what, "slot": Net.my_slot, "speed": Engine.time_scale, "tod": snappedf(level.day_night.time_of_day, 0.0001)}
	match what:
		"heal", "cold":
			out["men"] = _healing.map(func(m: Spearmen.Spearman) -> Array:
				return [snappedf(m.health / m.max_health, 0.001), [m.pos.x, m.pos.y], map.generator.cells[map.generator.cell_at(m.pos)].heat])
			out["my_fire_low"] = map.settlements[0].fire.low
			out["their_fire_low"] = map.neighbour_fires.map(func(f: CentralFire) -> float: return f.low)
			out["wood"] = map.economy.amount("wood")
		"peg", "near", "cancel", "finish":
			var id := _middle()
			var c := map.generator.cells[id]
			out["cell"] = id
			out["type"] = c.cell_type
			out["closed"] = map.village().closed_ids.has(id)
			out["foreign"] = map.village().foreign(id)
			out["cell_buildings"] = c.buildings.duplicate()
			var mine := nb._site_keys.keys().filter(func(b: PlacedBuilding) -> bool: return b.cell_id == id and is_instance_valid(b.node) and not b.node.is_queued_for_deletion())
			var theirs := []
			for a in nb._others():
				for m: Neighbours.Mirror in a.mirrors.values():
					if m.wb.cell_id == id and is_instance_valid(m.wb.node):
						theirs.append(m.wb)
			out["mine"] = mine.map(func(b: PlacedBuilding) -> String: return b.def_id)
			out["theirs"] = theirs.map(func(b: PlacedBuilding) -> String: return b.def_id)
			var over := 0.0
			for x: PlacedBuilding in mine:
				for y: PlacedBuilding in theirs:
					for poly in Geometry2D.intersect_polygons(x.footprint, y.footprint):
						over += absf(LandGenerator.polygon_area(poly))
			out["overlap_m2"] = snappedf(over, 0.1)
			out["mine_m2"] = mine.map(func(b: PlacedBuilding) -> float: return snappedf(absf(LandGenerator.polygon_area(b.footprint)), 0.1))
		"tree":
			out["felled"] = map.timber()._felled.map(func(f: Timber.Felled) -> Array: return [snappedf(f.base.x, 0.1), "theirs" if f.theirs else "ours"])
		"census", "town":
			out.merge(_census())
		"wall", "unwall", "unwall0", "adjoin", "up", "home", "townwall", "upown", "steal", "close":
			var w := map.palisades()
			out["cells"] = w._cells.duplicate() # (the ring's costs below try cells out in it)
			out["told_ours"] = nb._walls.keys()
			out["theirs"] = nb._their_walls
			var n := [0, 0, 0]
			for loop: Array in w._loops:
				for s: Palisades.Stake in loop:
					n[0] += 1
					n[1] += int(s.plan)
					n[2] += int(s.h >= Palisades.BLOCK)
			out["stakes_plan_up"] = n
			out["sites"] = level.construction.wall_sites().size()
			out["way_out"] = _way_out()
			out["may_order"] = level.zones.orderable(_middle())
			out["ring"] = level.zones.options(_middle()).filter(func(o: Dictionary) -> bool: return String(o.id).begins_with("palisade")).map(func(o: Dictionary) -> String: return "%s %s" % [o.id, o.ok])
		"road", "road2", "road0":
			var r := map.generator.roads.keys()
			r.sort()
			out["roads"] = r
	print("SAME ", JSON.stringify(out))
