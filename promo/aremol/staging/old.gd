extends "lib.gd"
var keep
func _initialize():
	keep = load("res://scenes/levels/aremol.tscn"); var n = keep.instantiate(); n.get_node("Land").settings.lake_ragged = 0.0; n.free()
	await prep()
	print("RAG ", map.generator.settings.lake_ragged)
	var vc = map.village_center()
	for id in ["boatyard","fishers","hut","reedcamp"]:
		var n2 = 0; var near = 999.0
		for c in map.cells:
			if c.centroid.distance_to(vc) > 45: continue
			if lvl.zones.options(c.id).any(func(e): return e.ok and e.id == id): n2 += 1; near = minf(near, c.centroid.distance_to(vc))
		print("SPOTS ", id, " ", n2, " nearest ", snappedf(near,0.1))
	quit()
