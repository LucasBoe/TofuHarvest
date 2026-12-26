extends "film.gd"
func _initialize():
	await prep()
	light(0.36, -1, 0.75)
	var m = await build(["boatyard","storage"])
	var y = m.filter(func(b): return b.def_id == 'boatyard')[0]; var p = Vector2(y.node.position.x, y.node.position.z)
	await folk(8, p - Vector2(4,0), 5.0)
	boats.buildings = func(): return map.village().buildings
	var b = boats.launch(y, &"big"); var o = (b.pos - p).normalized() if not b.slip else -b.dir
	b.lying_in = {}; b.pos = p + o*7; b.dir = o; b.home_dir = o; b.rest_dir = o
	var ws = map.villagers()._workers
	for i in 4: rider(b, ws[i % ws.size()].sprite if i != 1 else lvl.player._sprite, i if i != 1 else 4)
	light(0.66, -1, 0.75); view(p + o*4, 30, 20); await frames(40)
	go(b, p + o*28)
	await film(8, func(t): view(p + o*lerpf(4, 13, soft(t)), 30, 20))
	quit()
