extends "lib.gd"
func _initialize():
	await prep()
	var h = map.village().hamlet_center + Vector2(0,4)
	for x in [["b1_town_evening",0.68,30,48,0.7],["b2_town_low",0.69,30,24,0.7],["b3_town_morning",0.36,30,40,-1.0],["b4_town_back",0.68,120,40,0.7]]:
		light(x[1], -1, x[4]); view(h, x[2], x[3]); await shot(x[0], 50)
	quit()
