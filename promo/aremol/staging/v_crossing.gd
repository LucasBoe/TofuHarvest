extends "film.gd"
func _initialize():
	await prep()
	var h = map.village().hamlet_center; var yaw = 30.0; var a = ax(yaw)
	clear_boats(h, a)
	var p0 = h - a[0]*50 + a[1]*4; var dir = (h - a[1]*2 - p0).normalized()
	print("INFO water ", range(0,28,4).map(func(k): return map.generator.is_water(p0+dir*k, 0.0)))
	var b = boat(&"small", p0, dir)
	rider(b, lvl.hamlet_folk._folk[0].sprite, 0); rider(b, lvl.player._sprite, 1)
	light(0.93, 2.2, 0.95)
	if arg("clip") == "1b":
		var pi = await pirates()
		var pb = pirate_boat(b.pos + a[1]*8 + a[0]*24, -a[0])
		for i in 5: rider(pb, pi.band.men[i+2].sprite, i)
		go(b, p0 + dir*30); await frames(30); go(pb, pb.pos - a[0]*22)
		var c = b.pos + a[1]*3.5 + a[0]*7
		await film(8, func(t): view(c + a[0]*lerpf(0,8,t), yaw, 20))
	else:
		go(b, p0 + dir*30); await frames(60)
		var c = b.pos + a[0]*4 + a[1]*1
		await film(10, func(t): view(c + a[0]*24*soft(t) + a[1]*3*soft(t), yaw, 24))
	quit()
