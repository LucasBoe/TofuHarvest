extends "film.gd"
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
	var ol = (await pirates()).band.men
	for k in 3:
		var b = pirate_boat(h - a[0]*(38+k*1.5) + a[1]*(13 - k*7), a[0])
		for j in 5: rider(b, ol[(j+k) % 9].sprite, j)
		go(b, b.pos + a[0]*(14.5 if k == 0 else 19.0 if k == 1 else 20.0))
	view(h - a[0]*8 + a[1], yaw, 30); await frames(90)
	await film(8, func(t): view(h - a[0]*lerpf(8,3,t) + a[1]*1, yaw, 30))
	quit()
