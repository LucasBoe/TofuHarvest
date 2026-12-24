extends Node
## Test (needs windows: without one the engine does not say where trees stand):
## the host fells ten trees near their home, then lays a piece of road. How many
## trees does each player see there, before and after?
##   tools/mplab.py --players 2 --windowed 480x270 --time 45 --seed 9 --script tools/tests/mp_trees.gd --grep '^TREES'
var level: MultiplayerLevel
var t := 0.0
var step := 0
var home0 := Vector2.INF


func _count() -> int:
	return level.map.find_props("tree", home0, 60.0).size()


func _process(d: float) -> void:
	if level == null:
		var l := get_tree().current_scene as MultiplayerLevel
		if l == null or not Net.running or l.neighbours == null:
			return
		level = l
	t += d
	var map := level.map
	if step == 0 and t > 3.0:
		step = 1
		var b: PlacedBuilding = map.village().starts[0].buildings[0]
		home0 = Vector2(b.node.position.x, b.node.position.z)
		print("TREES ", Net.my_name, " at first ", _count())
	elif step == 1 and t > 6.0:
		step = 2
		if Net.hosting():
			var all := map.find_props("tree", home0, 60.0)
			all.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(home0) < b.distance_to(home0))
			var n := 0
			for p: Vector2 in all:
				if n < 10 and not map.village().cells.has(map.generator.cell_at(p)) and map.fell_tree_at(p, home0) != null:
					n += 1
			print("TREES ", Net.my_name, " felled ", n)
	elif step == 2 and t > 14.0:
		step = 3
		print("TREES ", Net.my_name, " after felling ", _count())
	elif step == 3 and t > 17.0:
		step = 4
		if Net.hosting():
			for e in map.generator.road_edge_cost.size():
				if map.generator.road_edge_cost[e] < 1e6:
					map.build_road(PackedInt32Array([e]))
					map.roads_changed.emit(PackedInt32Array([e]), true)
					break
			print("TREES ", Net.my_name, " laid a road")
	elif step == 4 and t > 24.0:
		step = 5
		print("TREES ", Net.my_name, " after the road ", _count())
	elif step == 5 and t > 26.0:
		get_tree().quit()
