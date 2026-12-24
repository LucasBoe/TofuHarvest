extends Node
## Dev: six men sent from one's own home to the neighbour's hall, by day: the
## way they take, how near it goes by a nest, what becomes of them.
##   tools/mplab.py --players 2 --seed 6 --time 80 --script tools/tests/mp_march.gd --grep 'WAY|MARCH'
##   --only-way    the way only, nobody sent
var level: MultiplayerLevel
var t := 0.0
var said := 0.0
var step := 0
var men: Array = []
var args := {}
func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
func _process(d: float) -> void:
	if level == null:
		var l := get_tree().current_scene as MultiplayerLevel
		if l == null or not Net.running or l.neighbours == null:
			return
		level = l
		if Net.hosting():
			level.set_game_speed(4.0)
	t += d
	var map := level.map
	var sp := map.spearmen()
	var home: Vector2 = map.village().center
	if step == 0 and t > 3.0:
		step = 1
		for s in range(Net.starts):
			if s == Net.my_slot: continue
			var b: PlacedBuilding = map.village().starts[s].buildings[0]
			var to := Vector2(b.node.position.x, b.node.position.z)
			var way := sp.paths.path(home, to)
			var long := 0.0
			var near := INF
			for i in range(1, way.size()):
				long += way[i].distance_to(way[i - 1])
				for n in map.monsters().nests.list():
					var q := Geometry2D.get_closest_point_to_segment(n.pos, way[i - 1], way[i])
					if q.distance_to(n.pos) < near:
						near = q.distance_to(n.pos)
			var own := INF
			for n in map.monsters().nests.list():
				own = minf(own, n.pos.distance_to(home))
			print("WAY seed %s slot %d to %d: air %.0f, way %.0f, ends %.1f off, nearest nest to the way %.1f, nearest nest to home %.1f" % [args.get("seed", "?"), Net.my_slot, s,
				home.distance_to(to), long, way[way.size() - 1].distance_to(to) if way.size() else -1.0, near, own])
		if args.has("only-way"):
			return
		for i in 6:
			men.append(sp.post(home + Vector2(5, 0).rotated(i * 0.4)))
	if step == 1 and t > 6.0 and not args.has("only-way"):
		step = 2
		var idx := men.map(func(m) -> int: return sp._men.find(m))
		var o: int = (Net.my_slot + 1) % Net.starts
		var b: PlacedBuilding = map.village().starts[o].buildings[0]
		sp.send(idx, Vector2(b.node.position.x, b.node.position.z), true)
	if step == 2 and t > said:
		said = t + 5.0
		var o: int = (Net.my_slot + 1) % Net.starts
		var b: PlacedBuilding = map.village().starts[o].buildings[0]
		var to := Vector2(b.node.position.x, b.node.position.z)
		var left := men.filter(func(m) -> bool: return sp._men.has(m) and m.health > 0.0)
		if left.is_empty():
			print("MARCH seed %s slot %d t %.0f tod %.2f: all six dead" % [args.get("seed", "?"), Net.my_slot, t, level.day_night.time_of_day])
			step = 3
			return
		var mid := Vector2.ZERO
		var hp := 0.0
		for m in left:
			mid += m.pos / left.size()
			hp += m.health
		var nest := INF
		for n in map.monsters().nests.list():
			nest = minf(nest, n.pos.distance_to(mid))
		var beasts := 0
		for x in map.monsters()._monsters:
			if x.pos.distance_to(mid) < 9.0: beasts += 1
		print("MARCH seed %s slot %d t %.0f tod %.2f: %d men, health %.0f, %.0f from the hall, nest %.0f, stingers near %d, states %s" % [args.get("seed", "?"), Net.my_slot, t, level.day_night.time_of_day,
			left.size(), hp, mid.distance_to(to), nest, beasts, left.map(func(m) -> String: return Spearmen.St.keys()[m.state])])
