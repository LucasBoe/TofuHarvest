extends "lib.gd"
func _initialize():
	await prep()
	var h; var dk
	for d in map.generator.decks:
		if d.id == 35: dk = d; h = deck_c(d)
	var yaw = float(arg("yaw","30")); var a = ax(yaw)
	light(0.70, 0.6, 0.85)
	view(h, yaw, 14); await shot("f0_square", 30)
	var srcs = lvl.hamlet_folk._folk.map(func(f): return f.sprite)
	print("folk ", srcs.size())
	var m = h - a[1]*float(arg("down","3.0"))
	var n = 0
	for s in [-1, 1]:
		for r in 4:
			for k in 3:
				var p = m + a[0]*s*((2.75 if s < 0 else 1.7) + r*0.8 + randf()*0.25) + a[1]*((k-0.6)*0.85 + (r%2)*0.3 + randf()*0.15)
				if not map.generator.on_deck(p): continue
				figure(srcs[(n*3+r) % srcs.size()], Vector3(p.x, map.generator.deck_at(p)+0.02, p.y), Color(1.08,0.95,0.9) if s < 0 else Color(0.85,0.95,1.1), s > 0); n += 1
	print("crowd ", n)
	var lp = m - a[0]*1.25 - a[1]*0.55; figure(lvl.player._sprite, Vector3(lp.x, map.generator.deck_at(lp)+0.05, lp.y))
	for s in [-1,1]:
		var p = m + a[0]*s*3.0 + a[1]*2.4; lamp(Vector3(p.x, dk.y+1.6, p.y), 3.0, 7.0)
	view(m - a[0]*0.5, yaw, 12); await shot("f1_quarrel", 30)
	view(m - a[0]*0.8, yaw, 8.1); await shot("f2_quarrel_close", 20)
	light(0.8, 1.8, 0.9); view(m, yaw, 16.2); await shot("f3_quarrel_night", 30)
	quit()
