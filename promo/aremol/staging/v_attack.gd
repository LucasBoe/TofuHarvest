extends "film.gd"
func at(x, y): return ISLE.spot(Vector2(x, y))
func _initialize():
	await prep()
	var pi = await pirates(); each.append(func(_t): bars())
	var land3 = arg("clip") == "3b"; var fleet = []; var d = (at(-8,-1)-at(-24,9)).normalized() if land3 else (at(10,-17)-at(0,0)).normalized()
	time(0.70)
	for k in 4:
		var e = [at(-13.6,0.2), at(-14.2,3.4), at(-14.6,-2.8), at(-19.5,6.5)][k]
		if not land3: e = [at(-14.2,2.2), at(-17.8,0.4), at(-19.6,10.6), at(-23.6,7.0)][k]
		var b = boat(&"big", e - d*((1.0 if k < 3 else 13.0) if land3 else 17.5 + k*0.4), d); fleet.append(b)
		for i in 5: man(b, i, ["spear","shield","spear","bow","axe"][(i+k)%5])
		go(b, e)
	light(0.735, 0.7, 0.8)
	await frames(20)
	if not land3:
		var c = at(-18,9)
		view(c, 30, 24); await frames(20)
		await film(8, func(t): view(c.lerp(at(-7,2), soft(t)), 30, 24))
	else:
		view(at(-7,0), 30, 18); await frames(20)
		for o in pi.band.men: o.health *= 3.5
		lvl.outlaws.alarm(pi.band)
		var men = []; var off = {}
		for b in fleet.slice(0,3): for r in b.riders: men.append(r)
		each.append(func(t):
			for i in men.size():
				if t > (i%5)*0.35 + (i/5)*0.2 and not off.has(i):
					off[i] = 1; sp.step_off(sp.index_of(men[i]), map.player_paths.walkable_position(at(-10.6+randf()*1.4, -2.6 + (i%7)*0.7)))
					fleet[i/5].riders.erase(men[i])
			for i in off:
				var m = men[i]
				if m.health <= 0.0 or sp.index_of(m) < 0 or (m.prey != null and lvl.outlaws.targetable(m.prey)): continue
				var best = null
				for o in pi.band.men:
					if lvl.outlaws.targetable(o) and (best == null or o.pos.distance_to(m.pos) < best.pos.distance_to(m.pos)): best = o
				if best: sp.attack(sp.index_of(m), best))
		await film(9, func(t): view(at(lerpf(-8,-1.5,soft(t)),0), 30, 18))
	quit()
