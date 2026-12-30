extends "res://tools/tests/mp_craft.gd"
## Test: the mercenary camps (MercenaryCamps), seen from two or more games.
##   tools/mplab.py --players 2 --seed 11 --time 100 --script tools/tests/mp_camp.gd --grep CV
## --cv-look: pictures of every camp by day and night (--cv-shots=<dir>).

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	Net.told.connect(func(slot: int, kind: StringName, d: Array) -> void:
		if kind == &"cv":
			_marks[d[0]] = (_marks.get(d[0], []) as Array) + [slot])
	while true:
		await get_tree().process_frame
		var l := get_tree().current_scene as MultiplayerLevel
		if l != null and Net.running and l.neighbours != null:
			level = l
			break
	me = Net.my_slot
	cv = level.camps
	var map := level.map
	var folk := map.villagers()
	var sp := map.spearmen()
	await _together("start")
	check(cv.places.size() == Village.CAMPS and cv.crafts.size() == 4, "%d camps for %d arms" % [cv.places.size(), cv.crafts.size()])
	check(not Net.maps_differ, "every machine has the same map")
	var home: Vector2 = map.village().starts[me].spawn
	for p in cv.places:
		var miss := 0.0
		for c in cv.crafts:
			for at: Vector2 in [p.spots[c][0], p.spots[c][2]]:
				var way := map.player_paths.path(home, at)
				var short := way[-1].distance_to(at) if not way.is_empty() else INF
				miss = maxf(miss, short)
				if short >= 1.0:
					print("CV no way: camp %d %s %s off %.1f, gate %s mid %s r %.1f end %s" % [p.index, c, at, short, p.town.gate, p.town.mid, p.town.radius,
						way[-1] if not way.is_empty() else Vector2.INF])
			check((p.spots[c][0] as Vector2).distance_to(p.town.yard[c][0]) < 0.5 and (p.spots[c][2] as Vector2).distance_to(p.town.yard[c][2]) < 0.6,
				"camp %d: room for the %s" % [p.index, c])
		check(not Net.maps_differ, "the same map on every machine, walls and gates too")
		check(miss < 1.0, "a way to camp %d" % p.index)
		var walls := map.palisades()
		var out: Vector2 = p.town.out
		walls.butt(p.town.gate + out.orthogonal() * 1.6, 9999.0, p.town.gate + out * 3.0)
		walls.remove_cell(p.town.cell)
		check(walls.stands_round(p.town.cell) and not walls.is_stone(p.town.cell) and walls._loops.all(func(l: Array) -> bool:
			return l.all(func(k: Palisades.Stake) -> bool: return not k.down)), "a palisade nobody brings down")
		check(p.pegs.size() == Net.starts and p.pegs.values().all(func(n: Node3D) -> bool:
			return not Geometry2D.is_point_in_polygon(Vector2(n.position.x, n.position.z), p.town.region)), "its cloths hang outside")
	if args.has("cv-look"):
		for night: bool in [false, true]:
			if Net.hosting():
				level.day_night.time_of_day = 0.9 if night else 0.4
			await _wait(1.0)
			for p in cv.places:
				for k in Net.starts:
					p.lords[k] = [CraftVillages.TAUGHT, "bow", "x"]
				cv._hang(p)
				map.fog_of_war().learn(p.at, 12.0)
				level.player.teleport(map.player_paths.walkable_position(p.at + Vector2(-4, 6)))
				level.rig.set_view(Vector3(p.at.x, 0.0, p.at.y), deg_to_rad(Chapter1.START_YAW), 14.0)
				await _wait(3.5 if night else 2.0)
				await _shot("camp%d%s" % [p.index, "n" if night else ""])
		await _together("map")
		get_tree().quit()
		return
	# Nobody learns an arm at home without a veteran, the first neither.
	for arm: String in ["bow", "shield", "axe"]:
		check(level._trained_by(null, arm, folk) == 0.0, "no first %s man trains alone" % arm)
	check(sp.count() == 2 and sp.man(0).veteran, "the lord's own two are veterans with the spear")
	var p := cv.places[0]
	map.fog_of_war().learn(p.at, 12.0)
	level.player.teleport(map.player_paths.walkable_position(p.town.gate + p.town.out * 1.5))
	level.rig.set_view(Vector3(p.at.x, 0.0, p.at.y), deg_to_rad(Chapter1.START_YAW), 14.0)
	await _wait(2.0)
	await _together("at it")
	var other: Neighbours.Apart = level.neighbours._others()[0]
	check(other.foes.has(Neighbours.LORD) and not level.outlaws.targetable(other.foes[Neighbours.LORD]), "the other lord can't be struck there")
	var arm := "bow" if me == 0 else "axe"
	var i := -1
	for k in folk.villager_count():
		if folk.learn_reason(k) == "":
			i = k
	var w := folk.worker(i)
	var who := w.name
	var people := folk.villager_count()
	folk.select_worker(i)
	await _wait(0.5)
	level.world_input._right_click(level.rig.camera.unproject_position((p.masters.spear as Node3D).global_position + Vector3(0, 0.6, 0)), false)
	check(cv.panel.visible and not level.craft_villages.panel.visible, "a right click opens the camp's panel")
	await _shot("panel")
	(cv.panel._cards.get_child(cv.crafts.find(arm)) as Button).pressed.emit()
	check(cv.ours(p) != null and cv.ours(p).who == w, "%s is sent" % who)
	check(level.craft_villages.places.all(func(q: CraftVillages.Place) -> bool: return level.craft_villages.ours(q) == null), "and to no craft village")
	await _together("sent")
	check(_all(p, [CraftVillages.COMING, CraftVillages.LEARNING]), "everybody knows of it")
	level.set_game_speed(4.0)
	var t := Time.get_ticks_msec()
	while cv.ours(p) != null and cv.ours(p).stage == CraftVillages.COMING and Time.get_ticks_msec() - t < 120000:
		await get_tree().process_frame
	check(cv.ours(p) != null and cv.ours(p).stage == CraftVillages.LEARNING, "%s has come there" % who)
	await _together("there")
	if Net.hosting():
		level.day_night.time_of_day = 0.35
	level.set_game_speed(1.0)
	await _wait(2.0)
	await _shot("learning")
	if cv.ours(p) != null:
		cv.ours(p).days = CraftVillages.DAYS - 0.002
	await _wait(3.0)
	await _together("learned")
	var man: Spearmen.Spearman = cv.ours(p).man if cv.ours(p) != null else null
	check(man != null and sp.has(man) and man.veteran and man.arm == arm and man.name == who, "%s is a veteran with the %s" % [who, arm])
	check(folk.villager_count() == people - 1 and sp.count() == 3, "a soldier now, no villager")
	check(man != null and man.charge == level.player, "he keeps to his lord")
	check(_all(p, [CraftVillages.TAUGHT]) and p.cloths.size() == Net.starts, "every lord's cloth hangs there")
	check(cv.has_one(arm), "the panel knows he has one")
	cv.panel.open(p, -1)
	await _shot("taught")
	# He goes home with his lord, and is no stranger to the others.
	level.player.teleport(map.player_paths.walkable_position(home + Vector2(2, 2)))
	level.set_game_speed(4.0)
	t = Time.get_ticks_msec()
	while man != null and man.pos.distance_to(home) > 12.0 and Time.get_ticks_msec() - t < 100000:
		await get_tree().process_frame
	level.set_game_speed(1.0)
	check(man != null and man.pos.distance_to(home) <= 12.0, "he comes home")
	await _together("home")
	check(other.foes.size() >= 4, "the others see him (%d figures)" % other.foes.size())
	if me == 0 and man != null:
		sp.hurt(man, 9999.0, man.pos + Vector2(1, 0))
	await _wait(2.5)
	await _together("dead")
	print("CV %s: lords %s cloths %s" % [Net.my_name, p.lords, p.cloths.keys()])
	check(p.lords[0][0] == CraftVillages.FREE and not p.cloths.has(0) and p.cloths.has(1), "his man dead, lord 0's cloth is gone, the other's hangs")
	await _together("end")
	print("CV end")
	get_tree().quit()
