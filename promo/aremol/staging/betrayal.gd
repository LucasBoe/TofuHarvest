extends "lib.gd"
func _initialize():
	await prep()
	var h = map.village().hamlet_center; var yaw = 30.0; var a = ax(yaw)
	clear_boats(h, a)
	var th = map.village().town_houses
	print("houses ", th.size(), " ", th[0].keys() if th.size() else ""); print(str(th[0]).left(600))
	light(0.88, 2.6, 1.1)
	var i = 0; var done = []
	for x in th:
		if not x.has("poly") or x.kind == "fill": continue
		var p = Vector2.ZERO
		for q in x.poly: p += q
		p /= x.poly.size()
		var s = (p-h).dot(a[0]) + (p-h).dot(a[1])*0.2
		if s > -1.5 or p.distance_to(deck_c(map.generator.decks.filter(func(d): return d.id == 35)[0])) < 3.5: continue
		if done.any(func(q): return q.distance_to(p) < 3.0): continue
		done.append(p)
		var f = blaze(p, x.y + 1.4 + 1.05*x.storeys, Vector2(3.2, 2.2), Vector2(x.ridge[0], x.ridge[1]).angle())
		f.scale = Vector3.ONE*1.25; i += 1
		if i % 2 == 0: lamp(Vector3(p.x, x.y+6.0, p.y), 7.0, 13.0, false).light_color = Color(1,0.42,0.16)
	print("fires ", i)
	var ol = await outlaws(9)
	for k in 3:
		var b = boat(&"big", h - a[0]*(39+k*3) + a[1]*(13 - k*7), a[0])
		for j in 5: rider(b, ol[(j+k) % 9].sprite, j)
		boat_lamp(b, 4.0, 8.0); go(b, b.pos + a[0]*20)
	view(h - a[0]*4, yaw, 34); await frames(170); await shot("g1_betrayal")
	view(h - a[0]*6 + a[1]*4, yaw, 24); await shot("g2_betrayal_close", 15)
	var n = int(arg("clip", "0"))
	for q in n:
		var t = float(q)/n
		view(h - a[0]*lerpf(8, 3, t) + a[1]*1, yaw, 30); await process_frame
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_png(out+"/clip/%04d.png" % q)
	print("CLIP ", n)
	quit()
