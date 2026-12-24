extends "lib.gd"
func _initialize():
	await prep()
	var c = map.village_center(); var yaw = 30.0; var a = ax(yaw)
	c += a[0]*2 - a[1]*4
	light(0.36, -1, 0.75); view(c, yaw, 30.7); await shot("e1_village_start", 30)
	await build(["hut","storage","reedcamp","boatyard","hut"]); await folk(10, map.village_center(), 9.0)
	tread(2); await frames(30)
	light(0.45, -1, 0.75); view(c, yaw, 30.7); await shot("e2_village_mid", 50)
	await build(["farm","hut","fishers","hut","food_storage","hut","woodcamp","hut","fishers","hut","training_camp"]); await folk(16, map.village_center(), 14.0)
	var ys = map.village().buildings.filter(func(b): return b.def_id in ["boatyard","fishers"])
	boats.buildings = func(): return map.village().buildings
	for y in ys:
		if y.def_id == "boatyard": for k in 2: boats.launch(y, &"big")
		else: boats.launch_moored(y, &"small", 0)
	tread(7); await frames(60)
	light(0.67, -1, 0.75); view(c, yaw, 30.7); await shot("e3_village_grown", 50)
	quit()
