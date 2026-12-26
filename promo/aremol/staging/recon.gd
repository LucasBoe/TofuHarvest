extends "base.gd"
func _initialize():
	await start()
	print("extent ", map.extent(), " village ", map.village_center(), " hamlet ", map.village().hamlet_center, " lord ", lvl.player.map_position())
	var s = map.generator.settings
	for d in map.generator.decks: print("deck ", d.id, " ", deck_c(d), " r ", d.kinds)
	print("islands ", s.lake_islands); print("zooms ", rig._step_zoom)
	print("canvas ", lvl.find_children("*","CanvasLayer",true,false).map(func(c): return [c.name, c.visible]))
	for b in map.village().buildings: print("B ", b.def_id, " ", b.node.position)
	var tb = lvl.hamlet_folk._boats
	if tb:
		for b in tb.fleet: print("TB ", b.kind, b.pos, b.dir, " seats ", tb.room(b))
	var h = map.village().hamlet_center
	time(0.5); view(Vector2.ZERO, 30, 220); await shot("r_map")
	time(0.74); view(h, 30, 60); await shot("r_dusk", 60)
	time(0.95); view(h, 30, 60); await shot("r_night", 60)
	time(0.27); view(h, 30, 45); await shot("r_dawn", 60)
	quit()
