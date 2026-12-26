extends "lib.gd"
func _initialize():
	await prep()
	var h = map.village().hamlet_center; var yaw = 30.0; var a = ax(yaw)
	clear_boats(h, a)
	for d in map.generator.decks:
		var p = deck_c(d)
		for k in 2:
			var q = p + ((p-h).normalized() if k == 0 else -a[0])*4.5
			lamp(Vector3(q.x, d.y+1.6, q.y), 4.0, 9.0)
	var src = lvl.hamlet_folk._folk[0].sprite
	var p0 = h - a[0]*27 - a[1]*9; var dir = (h - p0).normalized()
	var b = boat(&"small", p0 - dir*4, dir)
	rider(b, src, 0); rider(b, lvl.player._sprite, 1)
	go(b, p0 + dir*8)
	light(0.93, 2.4, 1.0)
	view(h - a[0]*12 - a[1]*2, yaw, 36); await frames(100); await shot("a1_crossing")
	view(b.pos + dir*4, yaw, 15); await shot("a2_crossing_close", 6)
	# a pirate patrol between them and the shore
	var pb = boat(&"big", b.pos + a[1]*9 - a[0]*9, a[0])
	var ol = await outlaws()
	for i in 4: rider(pb, ol[i+1].sprite, i)
	boat_lamp(pb, 5.0, 10.0)
	go(pb, pb.pos + a[0]*14)
	view(b.pos + a[1]*4.5 + a[0]*1, yaw, 20); await shot("a3_patrol", 70)
	quit()
