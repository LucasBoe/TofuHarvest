extends Node
## Test: how far it really is on foot from each home to the craft villages, over
## many maps, and how much road that takes.
##   tools/mplab.py --scene res://scenes/levels/sandbox.tscn --players 1 --time 60
##     --script tools/tests/mp_craft_maps.gd --grep '^CM' -- --cm-seeds=0-9 --cm-players=2
## "CM <players> <seed> [ways of home 0, sorted] [home 1] ... spread nearest/all, roads".

var _on := false


func _far(map: Land, from: Vector2, id: int) -> int:
	var to := map.player_paths.walkable_position(map.generator.cells[id].centroid)
	var way := map.player_paths.path(from, to)
	var d := 0.0
	for k in way.size() - 1:
		d += way[k].distance_to(way[k + 1])
	return roundi(d) if not way.is_empty() and way[-1].distance_to(to) < 1.5 else 9999


func _process(_d: float) -> void:
	var l := get_tree().current_scene as Chapter1
	if _on or l == null or l.map == null or l.spots == null:
		return
	_on = true
	get_tree().paused = true
	process_mode = PROCESS_MODE_ALWAYS
	var args := Level.user_args()
	var map := l.map
	var s := map.settings
	s.craft_villages = true
	var n := int(args.get("cm-players", "2"))
	s.player_starts = n
	s.map_radius = MultiplayerLevel.RADIUS[n]
	var ab: PackedStringArray = args.get("cm-seeds", "0-9").split("-")
	for sd in range(int(ab[0]), int(ab[-1]) + 1):
		s.world_seed = sd
		map.regenerate()
		await get_tree().process_frame
		var v := map.village()
		var all := []
		for st: Dictionary in v.starts:
			var ways := []
			for id in v.craft_ids:
				var to := map.player_paths.walkable_position(map.generator.cells[id].centroid)
				var way := map.player_paths.path(st.spawn, to)
				var d := 0.0
				for k in way.size() - 1:
					d += way[k].distance_to(way[k + 1])
				ways.append(roundi(d) if not way.is_empty() and way[-1].distance_to(to) < 1.5 else 9999)
			ways.sort()
			all.append(ways)
		var camps := []
		for st: Dictionary in v.starts:
			camps.append(Array(v.camp_ids).map(func(id: int) -> int: return _far(map, st.spawn, id)))
			camps[-1].sort()
		var shut := []
		for id in v.camp_ids:
			map.add_merc_camp(id, deg_to_rad(Chapter1.START_YAW))
		for st: Dictionary in v.starts:
			for id in Array(v.camp_ids):
				if _far(map, st.spawn, id) > 9000:
					shut.append(id)
		if not shut.is_empty():
			print("CK SHUT %d seed %d camps %s" % [n, sd, shut])
		print("CK %d seed %d camps %s" % [n, sd, camps])
		var near := all.map(func(w: Array) -> int: return w[0])
		var sums := all.map(func(w: Array) -> int: return w.reduce(func(a: int, b: int) -> int: return a + b, 0))
		for id in v.craft_ids:
			var c := map.generator.cells[id]
			var inner := INF
			for k in c.outline.size():
				inner = minf(inner, c.centroid.distance_to(Geometry2D.get_closest_point_to_segment(c.centroid, c.outline[k], c.outline[(k + 1) % c.outline.size()])))
			var town: Dictionary = map.add_craft_town(id, deg_to_rad(Chapter1.START_YAW)).get("town", {})
			var houses: Array = town.get("houses", [])
			print("CR %d seed %d cell %d houses %d %s %s inner %.1f" % [n, sd, id, houses.size(), "forge" if town.get("forge") else "NOFORGE",
				"clamp" if town.get("clamp") else "NOCLAMP", inner])
		for st: Dictionary in v.starts:
			for id in Array(v.craft_ids):
				var gate: Vector2 = map.palisades().town_gate[id]
				var into := gate - CraftTown._outward(map.palisades().region_of(id), gate) * 1.0
				var way := map.player_paths.path(st.spawn, into)
				if way.is_empty() or way[-1].distance_to(into) > 1.0:
					print("CK SHUT %d seed %d town %d" % [n, sd, id])
		print("CM %d %d %s near %.2f all %.2f roads %d of %d villages %d" % [n, sd, all, float(near.max()) / near.min(),
			float(sums.max()) / sums.min(), map.generator.roads.size(), map.generator.road_edge_a.size(), v.craft_ids.size()])
	print("CM done")
	get_tree().quit()
