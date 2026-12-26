extends "film.gd"
func _initialize():
	await prep()
	var h = map.village().hamlet_center; var a = ax(30)
	if arg("clip") == "2a":
		time(0.45); view(h, 30, 17); await frames(150)
		await film(8, func(t): view(h + a[0]*lerpf(-9,7,t) + a[1]*lerpf(-3,1,t), 30, 17))
	else:
		time(0.70); view(h, 30, 34); await frames(100)
		await film(9, func(t): time(lerpf(0.70, 0.86, t)); lift(); view(h + a[0]*lerpf(-3,2,t), 30, 34))
	quit()
func lift():
	var d = lvl.day_night; var t = d.time_of_day; var w = smoothstep(0.71, 0.76, t)
	d.env.ambient_light_energy = maxf(d.env.ambient_light_energy, 0.85*w)
	d.moon.visible = w > 0.0; d.moon.light_energy = maxf(d.moon.light_energy, 0.9*w)
