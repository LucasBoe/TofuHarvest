extends "lib.gd"
func _initialize():
	await prep()
	var vc = map.village_center()
	for id in ["boatyard","shipyard","fishers","hut","storage","reedcamp","carpenter"]:
		var n = 0; var near = 999.0
		for c in map.cells:
			if c.centroid.distance_to(vc) > 45: continue
			if lvl.zones.options(c.id).any(func(e): return e.ok and e.id == id): n += 1; near = minf(near, c.centroid.distance_to(vc))
		if n: print("SPOTS ", id, " ", n, " nearest ", snappedf(near,0.1))
	var f = blaze(vc + Vector2(6,-6), map.generator.surface_at(vc+Vector2(6,-6)), Vector2(4.6,3.4), 0.4)
	time(0.45); view(vc+Vector2(6,-6), 30, 18); await shot("h1_day", 90)
	time(0.9); f.night = lvl.day_night.night; await shot("h2_night", 30)
	quit()
