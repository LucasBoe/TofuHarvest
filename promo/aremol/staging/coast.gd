extends "lib.gd"
func _initialize():
	await prep()
	time(0.42)
	for x in [["k0_map",Vector2(0,-5),160],["k1_west",Vector2(-38,8),48],["k2_isles",Vector2(-15,-32),48],["k3_east",Vector2(58,5),38],["k4_near",Vector2(-30,14),20]]:
		view(x[1],30,x[2]); await shot(x[0],25)
	print("hamlet ", map.village().hamlet_center, " village ", map.village_center(), " decks ", map.generator.decks.size(), " buildings ", map.village().buildings.map(func(b): return b.def_id))
	quit()
