extends Node
## Test: the neutral craft villages (CraftVillages), seen from two or more games.
##   tools/mplab.py --players 2 --seed 11 --time 150 --script tools/tests/mp_craft.gd --grep '^CV'
## --cv-map: only where they lie and the ways to them. --cv-shots=<dir>: pictures.
## "CV ok ..." / "CV WRONG ..." for each thing looked at.

var level: MultiplayerLevel
var cv: CraftVillages
var me := 0
var _marks := {}
var args := Level.user_args()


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
	cv = level.craft_villages
	var map := level.map
	var folk := map.villagers()
	await _together("start")
	check(cv.places.size() == cv.crafts.size() and cv.places.size() >= 3, "%d villages for %d crafts" % [cv.places.size(), cv.crafts.size()])
	check(not Net.maps_differ, "every machine has the same map")
	var home: Vector2 = map.village().starts[me].spawn
	var ways := []
	for p in cv.places:
		var way := PackedVector2Array()
		var miss := 0.0
		for c in cv.crafts:
			way = map.player_paths.path(home, p.spots[c][2])
			miss = maxf(miss, way[way.size() - 1].distance_to(p.spots[c][2]) if not way.is_empty() else INF)
		check(not Net.maps_differ, "the same map on every machine, walls and gates too")
		check(miss < 1.0, "a way to village %d (%d buildings)" % [p.index, p.buildings.size()])
		var n := 0.0
		for k in way.size() - 1:
			n += way[k].distance_to(way[k + 1])
		ways.append(roundi(n))
		check(p.pegs.size() == Net.starts and p.pegs.values().all(func(n: Node3D) -> bool:
			return not Geometry2D.is_point_in_polygon(Vector2(n.position.x, n.position.z), p.town.region)), "its cloths hang outside the wall")
		var walls := map.palisades()
		var at := CraftTown._outward(p.town.region, p.town.gate)
		walls.butt(p.town.gate + at.orthogonal() * 1.6, 9999.0, p.town.gate + at * 3.0)
		walls.remove_cell(p.town.cell)
		check(walls.stands_round(p.town.cell) and walls.is_stone(p.town.cell) and walls._loops.all(func(l: Array) -> bool:
			return l.all(func(s: Palisades.Stake) -> bool: return not s.down)), "nobody brings its wall down")
	ways.sort()
	print("CV ways %s seed %d home %d: %s" % [Net.my_name, map.settings.world_seed, me, ways])
	if args.has("cv-night") and Net.hosting(): # (with --cv-look: by night)
		level.day_night.time_of_day = 0.9
		await _wait(1.0)
	if args.has("cv-look"): # (pictures of every village, its gate full)
		for p in cv.places:
			for k in Net.starts:
				p.lords[k] = [CraftVillages.TAUGHT, "smith", "x"]
			cv._hang(p)
			map.fog_of_war().learn(p.at, 12.0)
			level.player.teleport(map.player_paths.walkable_position(p.at + Vector2(-3, 5)))
			level.rig.set_view(Vector3(p.at.x, 0.0, p.at.y), deg_to_rad(Chapter1.START_YAW), 17.0)
			await _wait(2.5)
			await _shot("village%d" % p.index)
	if args.has("cv-map") or args.has("cv-look"):
		await _together("map")
		get_tree().quit()
		return
	var p := cv.places[0]
	check(cv.pointed(level.rig.camera.unproject_position(p.gate.global_position)) == null or map.fog_of_war().explored(p.at), "unseen, it can't be clicked")
	map.fog_of_war().learn(p.at, 12.0)
	# The lord beside it, to see it.
	level.player.teleport(map.player_paths.walkable_position(p.at + Vector2(1.5, 3.5)))
	level.rig.set_view(Vector3(p.at.x, 0.0, p.at.y), deg_to_rad(Chapter1.START_YAW), 17.0)
	await _wait(2.0)
	await _together("at it")
	var other: Neighbours.Apart = level.neighbours._others()[0]
	check(other.foes.has(Neighbours.LORD) and not level.outlaws.targetable(other.foes[Neighbours.LORD]), "the other lord can't be struck there")
	var hp := level.player.health
	Net.tell_one(other.slot, &"hit", [Neighbours.LORD, 5.0, p.at, -1])
	await _together("struck")
	check(level.player.health >= hp, "nor does a blow on its way land")
	level.neighbours._hit_in(other, 65000, 1.0, p.at, null) # (one long gone: no trouble)
	var craft := "mason" if me == 0 else "smith"
	var i := -1
	for k in folk.villager_count():
		if folk.learn_reason(k) == "":
			i = k
	var w := folk.worker(i)
	check(folk.learn_reason(0) != "" or folk.worker(0).craft == "", "a craftsman can't be sent")
	folk.select_worker(i)
	await _wait(0.5)
	check(level.world_input._right_click.is_valid(), "input is there")
	level.world_input._right_click(level.rig.camera.unproject_position((p.masters.smith as Node3D).global_position + Vector3(0, 0.6, 0)), false)
	check(cv.panel.visible, "a right click opens the panel")
	await _shot("panel")
	(cv.panel._cards.get_child(cv.crafts.find(craft)) as Button).pressed.emit()
	check(cv.ours(p) != null and cv.ours(p).who == w, "%s is sent" % w.name)
	check(not cv.send(p, 0 if i != 0 else 1, craft), "nobody else may be sent there")
	await _together("sent")
	check(_all(p, [CraftVillages.COMING, CraftVillages.LEARNING]), "everybody knows of it")
	var t := Time.get_ticks_msec()
	level.set_game_speed(4.0)
	while cv.ours(p) != null and cv.ours(p).stage == CraftVillages.COMING and Time.get_ticks_msec() - t < 120000:
		await get_tree().process_frame
	check(cv.ours(p) != null and cv.ours(p).stage == CraftVillages.LEARNING, "%s has come there" % w.name)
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
	check(cv.ours(p) != null and cv.ours(p).stage == CraftVillages.TAUGHT and w.craft == craft and w.rank == Villagers.RANK_MASTER, "%s is a %s" % [w.name, craft])
	check(folk.can_unlock(Buildings.CRAFTS[craft].building), "and may have a workplace built")
	check(_all(p, [CraftVillages.TAUGHT]) and p.cloths.size() == Net.starts, "every lord's cloth hangs at the gate")
	cv.panel.open(p, -1)
	await _shot("taught")
	level.set_game_speed(4.0)
	t = Time.get_ticks_msec()
	while folk.has_worker(w) and w.pos.distance_to(map.village().fire_pos) > 14.0 and Time.get_ticks_msec() - t < 120000:
		await get_tree().process_frame
	check(folk.has_worker(w) and w.pos.distance_to(map.village().fire_pos) <= 14.0, "%s is home" % w.name)
	print("CV %s: alive %s, %s, %.0f m from the fire, time of day %.2f" % [Net.my_name, folk.has_worker(w), w.state,
		w.pos.distance_to(map.village().fire_pos), level.day_night.time_of_day])
	await _together("home")
	if me == 0:
		folk.hurt(w, 9999.0)
	await _wait(2.0)
	await _together("dead")
	print("CV %s: lords %s cloths %s" % [Net.my_name, p.lords, p.cloths.keys()])
	check((p.lords[0][0] == CraftVillages.FREE) and not p.cloths.has(0) and p.cloths.has(1), "his man dead, lord 0's cloth is gone, the other's hangs")
	if me == 0:
		var j := range(folk.villager_count()).filter(func(k: int) -> bool: return folk.learn_reason(k) == "")
		check(not j.is_empty() and cv.send(p, j[0], "smith"), "he may send another")
		cv.call_home(p)
		check(cv.ours(p) == null, "and call them back")
	await _together("end")
	print("CV end")
	get_tree().quit()


func _all(p: CraftVillages.Place, stages: Array) -> bool:
	return range(Net.starts).all(func(s: int) -> bool: return p.lords.has(s) and stages.has(p.lords[s][0]))


func _shot(what: String) -> void:
	if not args.has("cv-shots") or DisplayServer.get_name() == "headless":
		return
	for k in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_p%d.png" % [args["cv-shots"], what, me])


func check(ok: bool, what: String) -> void:
	print("CV %s %s: %s" % ["ok   " if ok else "WRONG", Net.my_name, what])


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _together(what: String) -> void:
	Net.tell(&"cv", [what])
	var t := Time.get_ticks_msec()
	while (_marks.get(what, []) as Array).size() < Net.starts - 1 and Time.get_ticks_msec() - t < 150000:
		await get_tree().process_frame
	await _wait(0.6)
