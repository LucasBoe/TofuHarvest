extends "lib.gd"
func _initialize():
	await prep()
	var h = map.village().hamlet_center
	await frames(60)
	for x in [["m1_noon",0.5,34],["m2_noon_close",0.5,17],["m3_dusk",0.74,34],["m4_night",0.9,34],["m5_night_close",0.9,17]]:
		time(x[1]); view(h, 30, x[2]); await shot(x[0], 60)
	quit()
