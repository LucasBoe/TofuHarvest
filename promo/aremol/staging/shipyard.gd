extends "lib.gd"
func _initialize():
	await prep()
	light(0.36, -1, 0.75)
	var m = await build(["boatyard","storage"])
	var y = m.filter(func(b): return b.def_id == 'boatyard')[0]; var p = Vector2(y.node.position.x, y.node.position.z)
	await folk(8, p - Vector2(4,0), 5.0)
	boats.buildings = func(): return map.village().buildings
	var b = boats.launch(y, &"big"); print("slip ", b.slip, b.pos, b.dir, " yard ", p)
	var out2 = (b.pos - p).normalized() if not b.slip else -b.dir
	print("out ", out2)
	view(p + out2*3, 30, 22); await shot("d1_yard", 60)
	view(p + out2*3, 30, 14); await shot("d1_yard_close", 20)
	b.lying_in = {}
	var q = p + out2*13; b.pos = q - out2*3; b.dir = out2; b.home_dir = out2
	for i in 4: rider(b, map.villagers()._workers[i % map.villagers()._workers.size()].sprite, i) if i != 1 else rider(b, lvl.player._sprite, 4)
	go(b, q + out2*8)
	view(p + out2*5, 30, 20); await shot("d2_launch", 70)
	light(0.68, -1, 0.75); view(p + out2*7, 120, 24); await shot("d3_launch_side", 20)
	quit()
