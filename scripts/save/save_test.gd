extends Node
## Dev (--save-test=<setup>[:<seconds>]): lets the game run, takes a snapshot,
## loads it and compares the snapshot of what came back with the first one,
## value by value: SAVETEST lines, then quits. With --shots=<path>: a picture
## before and after.

static var _first := {}
static var _path := ""


func _ready() -> void:
	SaveGame.folder = "user://saves_test" # (never the player's own)
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Level.user_args().has("save-flow"):
		_flow.call_deferred()
	else:
		_run.call_deferred()


static var _at := 0
static var _was := []

## --save-flow --autosave: the player's way - the autosave at dawn,
## out by the Chronicle, a new game, back into the old one by Load; with
## --continue straight back in by the Chronicle's Continue (=bad: its file cut
## in half).
func _flow() -> void:
	var level := get_parent().get("level") as Chapter1
	var tree := get_tree()
	_at += 1
	printerr("SAVEFLOW %d: level up, loading %s" % [_at, SaveGame.loading != null])
	if _at == 1:
		for slot: String in [SaveGame.AUTO, SaveGame.AUTO_OLD]:
			if FileAccess.file_exists(SaveGame.path_of(slot)):
				DirAccess.remove_absolute(SaveGame.path_of(slot))
		await tree.create_timer(1.0).timeout
		level.set_game_speed(4)
		level.day_night.time_of_day = 0.29
		while SaveGame.head_of(SaveGame.AUTO).is_empty():
			await tree.create_timer(0.5).timeout
		printerr("SAVEFLOW autosave at %.3f: %s" % [level.day_night.time_of_day, SaveGame.words(SaveGame.AUTO, SaveGame.head_of(SaveGame.AUTO))])
		get_parent().set("_played", 100.0)
		for i in 5:
			level.map.villagers().dev_spawn(level.map.village().spawn_pos)
		_was = [level.map.settings.world_seed, level.day_night.time_of_day, level.map.villagers().villager_count()]
		level.pause_menu.open()
		(level.pause_menu._main_page.get_children().filter(func(b: Node) -> bool: return b is Button and b.text == "Chronicle")[0] as Button).pressed.emit()
		var t := tree.create_timer(6.0)
		t.timeout.connect(func() -> void:
			printerr("SAVEFLOW now in ", tree.current_scene.scene_file_path, ", saved: ", SaveGame.words(SaveGame.AUTO, SaveGame.head_of(SaveGame.AUTO)))
			if Level.user_args().has("continue"): # (by the Chronicle's Continue)
				await RenderingServer.frame_post_draw # (the level and this node are gone)
				tree.root.get_texture().get_image().save_png(String(Level.user_args().get("shots", "user://flow")) + "_book.png")
				_at = 2
				for b in tree.current_scene.find_children("*", "Button", true, false):
					if b.text == "Continue":
						if Level.user_args()["continue"] == "bad": # (a damaged file)
							var bytes := FileAccess.get_file_as_bytes(SaveGame.path_of(SaveGame.AUTO))
							var f := FileAccess.open(SaveGame.path_of(SaveGame.AUTO), FileAccess.WRITE)
							f.store_buffer(bytes.slice(0, bytes.size() / 2))
							f.close()
						b.pressed.emit()
				if Level.user_args()["continue"] == "bad":
					await tree.create_timer(2.0).timeout
					await RenderingServer.frame_post_draw # (the level and this node are gone)
					tree.root.get_texture().get_image().save_png(String(Level.user_args().get("shots", "user://flow")) + "_bad.png")
					tree.quit()
				return
			Campaign.open_sandbox(Campaign.SANDBOX))
		return
	if _at == 2:
		await tree.create_timer(6.0).timeout
		var g := SaveGame.game
		level.map.randomize_seed() # (the N key)
		await tree.create_timer(1.0).timeout
		printerr("SAVEFLOW N key: another game %s" % [g != SaveGame.game])
		printerr("SAVEFLOW new game: seed %d, was %d" % [level.map.settings.world_seed, _was[0]])
		level.pause_menu.open()
		level.pause_menu._show_slots(false)
		for b in level.pause_menu._slot_rows.get_children():
			printerr("SAVEFLOW   row: ", b.text)
		level.pause_menu._load_slot(SaveGame.AUTO)
		return
	while SaveGame.loading != null:
		await tree.process_frame
	printerr("SAVEFLOW back: seed, time, people %s, were %s; paused %s, speed %.1f" % [[level.map.settings.world_seed, level.day_night.time_of_day,
		level.map.villagers().villager_count()], _was, tree.paused, Engine.time_scale])
	# (What closing the window does.)
	await tree.create_timer(5.0).timeout
	get_parent().set("_played", 100.0)
	await _shot(String(Level.user_args().get("shots", "user://flow")) + "_back.png")
	get_parent().notification(NOTIFICATION_WM_CLOSE_REQUEST)


func _run() -> void:
	var level := get_parent().get("level") as Chapter1
	var a: Dictionary = Level.user_args()
	var tree := get_tree()
	if _at == 99:
		await tree.create_timer(6.0).timeout
		await _shot(String(a.shots) + "_bad.png")
		tree.quit()
		return
	if not _first.is_empty():
		while SaveGame.loading != null:
			await tree.process_frame
		tree.paused = true
		var again := SaveGame.snapshot(level)
		_compare(_first.data, again.data)
		_learners(level, "back")
		_engines(level, "back")
		tree.paused = false
		if a.has("shots"):
			await tree.create_timer(4.0).timeout # (the loading screen)
			await _shot(String(a.shots) + "_after.png")
		# It goes on: a while longer, for what only breaks once it runs.
		Engine.time_scale = float(a.get("thenfast", "4"))
		await tree.create_timer(float(a.get("then", "20"))).timeout
		printerr("SAVETEST went on: day %d, %.2f, %d people" % [level.sky_clock.day, level.day_night.time_of_day, level.map.villagers().villager_count()])
		_learners(level, "later")
		_engines(level, "later")
		var states := {}
		for f in level.map.folks():
			for w in f._workers:
				var k: String = Villagers.St.keys()[w.state]
				states[k] = int(states.get(k, 0)) + 1
		printerr("SAVETEST they are ", states)
		if level.map.ox_carts:
			for c in level.map.ox_carts.carts():
				printerr("SAVETEST cart step %d at %s, goods %s, driver %s" % [c.step, c.at, c.goods, c.driver != null])
		if a.has("shots"):
			await _shot(String(a.shots) + "_later.png")
		tree.quit()
		return
	for i in 10:
		await tree.process_frame
	var what := String(a["save-test"]).split(":")
	if what[0] != "" and has_method("_setup_" + what[0]):
		await call("_setup_" + what[0], level)
	if a.has("hour"): # (--time stops the clock)
		level.day_night.time_of_day = float(a.hour)
	Engine.time_scale = float(a.get("fast", "8"))
	await tree.create_timer(float(what[1]) if what.size() > 1 else 30.0).timeout
	Engine.time_scale = 1.0
	tree.paused = not a.has("air")
	if a.has("shots"):
		for i in 20:
			await tree.process_frame
		await _shot(String(a.shots) + "_before.png")
	if a.has("air"): # (until a stone flies)
		while level.trebuchets._air.is_empty():
			await tree.process_frame
		tree.paused = true
	_learners(level, "before")
	_engines(level, "before")
	var t0 := Time.get_ticks_usec()
	_first = SaveGame.snapshot(level)
	printerr("SAVETEST snapshot %.0f ms, day %d, %.2f, %d people, %d objects" % [(Time.get_ticks_usec() - t0) / 1000.0,
		level.sky_clock.day, level.day_night.time_of_day, level.map.villagers().villager_count(), _first.data.records.size()])
	var kinds := {}
	for r: Array in _first.data.records:
		kinds[r[0]] = int(kinds.get(r[0], 0)) + 1
	printerr("SAVETEST holds ", kinds)
	if level.map.ox_carts:
		for c in level.map.ox_carts.carts():
			printerr("SAVETEST cart step %d at %s, goods %s, driver %s" % [c.step, c.at, c.goods, c.driver != null])
	t0 = Time.get_ticks_usec()
	var wrong := SaveGame.save(level, "test")
	if a.has("save-menu"):
		_first = {}
		for slot: String in [SaveGame.AUTO, "2", "test"]:
			SaveGame.save(level, slot)
		tree.paused = false
		await _menu(level, String(a.shots))
		tree.quit()
		return
	printerr("SAVETEST file %s %.0f ms, %d KB" % [wrong, (Time.get_ticks_usec() - t0) / 1000.0,
		FileAccess.get_file_as_bytes(SaveGame.path_of("test")).size() / 1024])
	if a.has("save-bad"): # (as if the maps had changed since)
		var g := SaveGame.read("test")
		g.head.map = 1
		g.arm()
		_first = {}
		_at = 99
		LoadingScreen.swap(g.head.scene, g.head.title)
		return
	if not SaveGame.open("test"):
		printerr("SAVETEST could not open")
		tree.quit()


## --save-menu: pictures of the menu's pages, as they come.
func _menu(level: Chapter1, path: String) -> void:
	var m := level.pause_menu
	m.open()
	await get_tree().create_timer(0.3).timeout
	await _shot(path + "_menu.png")
	m._show_slots(true)
	await get_tree().create_timer(0.3).timeout
	await _shot(path + "_save.png")
	m._show_slots(false)
	await get_tree().create_timer(0.3).timeout
	await _shot(path + "_load.png")
	m._pick_slot("1", SaveGame.head_of("test"))
	await get_tree().create_timer(0.3).timeout
	await _shot(path + "_ask.png")
	m.close()


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)


func a_hour() -> float:
	return float(Level.user_args().get("hour", "-1"))


# --- setups ------------------------------------------------------------------

## A village with a bit of everything going on.
func _setup_village(level: Chapter1) -> void:
	var map := level.map
	for r: String in ["wood", "reed", "mud", "stone", "food", "tools", "ore", "coal", "herbs", "planks", "rope", "nets"]:
		level.storage.deposit(r, 40, map.player_paths.walkable_position(map.village().spawn_pos + Vector2(randf() * 4.0, 2.0)))
	for i in 8:
		map.villagers().dev_spawn(map.village().spawn_pos)
	var laid := 0
	var want: Array = ["hut", "woodcamp", "farm", "gatherers", "storage", "carpenter", "training_camp", "charcoal", "forge", "healer", "lookout", "campfire", "quarry", "fishers", "boatyard", "sawmill"]
	for id: int in level.zones.reach:
		for o: Dictionary in level.zones.options(id):
			if o.ok and want.has(o.id):
				want.erase(o.id)
				level.construction.start(id, o.id)
				laid += 1
				break
	printerr("SAVETEST laid %d sites, not: %s" % [laid, want])
	map.palisades().add_cells([map.village().hearth_cell])
	level.dev_war(0, 3)
	map.spearmen().recruit_archer(level.player, level.player.map_position())


## People away in the neutral places: one on the way, one learning there, one who
## came home a master, one a soldier.
func _setup_learn(level: Chapter1) -> void:
	var folk := level.map.villagers()
	for i in 4:
		folk.dev_spawn(level.map.village().spawn_pos)
	await get_tree().process_frame
	for n: CraftVillages in level.world_input.neutral:
		for p in n.places:
			var sent := n.send(p, folk.free_learner(p.at), n.crafts[p.index])
			var u := n.ours(p)
			printerr("SAVETEST %s %d: sent %s" % [n.word, p.index, sent])
			if u == null or (p.index == 0 and n.word == &"craft"):
				continue
			folk.story_send(folk.index_of_worker(u.who), p.spots[u.craft][2], p.spots[u.craft][1], true, false) # (there at once)
			u.days = 1.0 if n.word == &"craft" and not Level.user_args().has("taught") else CraftVillages.DAYS


## What became of them (after the loading, too).
func _learners(level: Chapter1, when: String) -> void:
	for n: CraftVillages in level.world_input.neutral:
		for p in n.places:
			printerr("SAVETEST %s %s %d: %s, cloth %s" % [when, n.word, p.index, p.lords, not p.cloths.is_empty()])
		for u in n.pupils:
			printerr("SAVETEST   %s stage %d, %.2f days, theirs %s, alive %s" % [u.name, u.stage, u.days, u.place.index, n._lives(u)])


## A weapon workshop with a trebuchet begun, one crewed that throws at a hut
## (:12 or so), one left standing.
func _setup_siege(level: Chapter1) -> void:
	var map := level.map
	var sp := map.spearmen()
	for c: Cell in map.generator.cells:
		if c.playable and not c.rim and c.buildings.is_empty() and not map.village()._site_spot(c.id, "carpenter").is_empty() \
				and c.centroid.distance_to(map.village().fire_pos) < 40.0 and level.construction.start(c.id, "carpenter"):
			level.construction.finish_now(c.id)
			break
	await level._dev_siege()
	for b in map.village().buildings:
		if b.def_id == "carpenter" and b.upgrade != "":
			map.folk_at(b).set_bench(b, "trebuchets")
			map.folk_at(b)._bench(b).got = {"planks": 16, "ore": 4, "rope": 3}
			map.folk_at(b)._bench(b).item = "trebuchets"
	var e := level.trebuchets.add(map.player_paths.walkable_position(level.player.map_position() + Vector2(3, 3)))
	printerr("SAVETEST crew ", level.trebuchets.take(e, range(sp.count())), " of ", sp.count())
	level.trebuchets.add(map.player_paths.walkable_position(level.player.map_position() + Vector2(-4, 4)), Vector2(0, 1))
	e.men.map(func(m: Spearmen.Spearman) -> void: sp.haul_put(m, level.trebuchets.place(e, 0)))
	var best: Nests.Nest = null
	for n in map.nests().list():
		if n.alive and (best == null or n.pos.distance_to(e.pos) < best.pos.distance_to(e.pos)):
			best = n
	if best != null:
		var paths := map.player_paths
		for k in 24:
			var at := paths.walkable_position(best.pos + Vector2.from_angle(TAU * k / 24.0) * 15.0)
			if at.distance_to(best.pos) > 9.0 and at.distance_to(best.pos) < 22.0:
				e.pos = at
				break
		e.up = 1.0
		for m: Spearmen.Spearman in e.men:
			sp.haul_put(m, level.trebuchets.place(e, e.slots[e.men.find(m)]))
		level.trebuchets.throw_at_nest(e, best)


func _engines(level: Chapter1, when: String) -> void:
	for b in level.map.village().buildings:
		var saw := SawPlace.of(b)
		if saw != null:
			printerr("SAVETEST %s saw at %s, %d planks, %d boards, %d things round the camp" % [when, saw.spot, level.storage.on_rack(saw.spot), saw._shown, b.node.get_meta("deco", []).size()])
	for f in level.map.folks():
		for b: PlacedBuilding in f.benches:
			printerr("SAVETEST %s bench %s %s" % [when, b.upgrade, f.benches[b]])
	for e in level.trebuchets.all:
		printerr("SAVETEST %s trebuchet state %d doing %d men %d wound %.2f at %s, stones in the air %d, aims %s" % [when, e.state, e.doing, e.men.size(), e.wound, e.pos, level.trebuchets._air.size(), e.aims()])


## A sawing woodcamp with planks on its pole.
func _setup_saw(level: Chapter1) -> void:
	var map := level.map
	for c: Cell in map.generator.cells:
		if c.playable and not c.rim and c.buildings.is_empty() and c.centroid.distance_to(map.village().fire_pos) < 40.0 \
				and c.terrain in [Cell.Terrain.FOREST, Cell.Terrain.LUSH_FOREST] \
				and not map.village()._site_spot(c.id, "woodcamp").is_empty() and level.construction.start(c.id, "woodcamp"):
			level.construction.finish_now(c.id)
			break
	for b in map.village().buildings:
		if b.def_id == "woodcamp":
			map.folk_at(b).saw_camp(b)
			await get_tree().create_timer(0.5).timeout
			level.storage.deposit("planks", 7, SawPlace.of(b).spot, null, true)


## Bandits and his soldiers at it (with --time=0.9: by night, beasts too).
func _setup_war(level: Chapter1) -> void:
	level.dev_skirmish(6)


## Every kind of building somewhere near, two in three finished; boats, guests,
## damage, helpers enough for all of it.
func _setup_every(level: Chapter1) -> void:
	var map := level.map
	var home := map.village().fire_pos
	for r: String in ["wood", "reed", "mud", "stone", "food", "tools", "ore", "coal", "herbs", "planks", "rope", "nets", "peat"]:
		level.storage.deposit(r, 60, map.player_paths.walkable_position(home + Vector2(randf() * 5.0, 3.0)))
	for i in map.village().places.size():
		level.join_place(i)
	for craft: String in Buildings.CRAFTS:
		if craft != "carpenter":
			map.villagers().join("Test " + craft, craft, "master", map.player_paths.walkable_position(home + Vector2(2, 3)))
	var ids := range(map.generator.cells.size())
	ids.sort_custom(func(a: int, b: int) -> bool:
		return map.generator.cells[a].centroid.distance_squared_to(home) < map.generator.cells[b].centroid.distance_squared_to(home))
	var n := 0
	var want := ["hut", "carpenter", "hut", "woodcamp", "farm", "gatherers", "storage", "food_storage", "forge", "charcoal", "healer",
			"training_camp", "lookout", "lookout", "stone_tower", "fishers", "boatyard", "reedcamp", "digpit", "sawmill", "ropewalk",
			"campfire", "quarry", "ox_station", "hut", "farm", "hut"]
	want.shuffle()
	for id: int in ids.slice(0, 60):
		level.zones.take(id)
		var got := 0
		for o: Dictionary in level.zones.options(id):
			if want.has(o.id) and (o.ok or o.get("far", false)) and level.construction.start(id, o.id):
				want.erase(o.id)
				n += 1
				got += 1
				if got == 2:
					break
		if n % 3 != 0:
			level.construction.finish_now(id)
	var none := want
	for site in level.construction._sites.duplicate():
		if site.building.def_id in ["ox_station", "lookout"]:
			level.construction.finish_now(site.cell)
	for i in 30:
		map.villagers().dev_spawn(home + Vector2(randf() * 3.0, 2.0))
	if level.get("night_pack") and a_hour() >= 0.0:
		map.get_node("ThreePlaces/HillTents")._break(map.get_node("ThreePlaces/HillTents").tents[0])
	printerr("SAVETEST put up %d, no place for %s" % [n, none])
	await get_tree().process_frame
	for b in map.village().buildings:
		if b.def_id == "boatyard" and b.town == 0:
			map.boat_folk().boats.launch(b, &"big")
			map.boat_folk().boats.launch(b, &"small")
	if level.get("guests"):
		printerr("SAVETEST guest: ", level.guests.call_in(level.guests.deeds.ids()[randi() % 30], true), level.guests.call_in(level.guests.deeds.ids()[30 + randi() % 12], true))
	var k := 0
	for b in map.village().buildings:
		if b.def_id in ["hut", "farm"] and b.town == 0:
			map.damage.on = true
			for i in 20 + 15 * k:
				map.damage.strike(b, 1.0, home)
			k += 1
			if k > 2:
				break
	if map.ox_carts:
		map.ox_carts._look_round()
		for c in map.ox_carts.carts():
			for t in map.ox_carts.places(c):
				for res: String in map.ox_carts.goods_for(c):
					map.ox_carts.toggle(c, t.id, res)
			printerr("SAVETEST cart ", c.trips)
	level.dev_war(0, 3)
	level.dev_ram(home + Vector2(6, 6))
	level.dev_war(4, 0, home + Vector2(18, 0))
	for b in map.village().buildings:
		if b.town == 0:
			match b.def_id:
				"boatyard": map.villagers().queue_boat(b)
				"training_camp": map.villagers().queue_training(b, 2)
	map.palisades().add_cells([map.village().hearth_cell])
	# Two soldiers build, one keeps watch, a villager on the next lookout, and
	# he climbs up himself.
	await get_tree().create_timer(1.0).timeout
	var sp := map.spearmen()
	for id: int in ids.slice(8, 60):
		level.zones.take(id)
		if level.zones.options(id).any(func(o: Dictionary) -> bool: return o.id == "hut" and (o.ok or o.get("far", false))):
			level.world_input.soldier_builders.order([sp.man(1), sp.man(2)], level.construction, func() -> void:
				level.construction.start(id, "hut"))
			break
	var ladders: Array = map.watch.towers.ladders()
	for i in mini(ladders.size(), 3):
		printerr("SAVETEST up a lookout: ", map.watch.send([level.player, sp.man(0), map.villagers().worker(9)][(i + randi()) % 3], ladders[i]))
	for i in 4:
		map.villagers().hurt(map.villagers().worker(i + 5), [2.0, 4.0, 60.0, 5.0][i])


## Both: a village building, and a fight.
func _setup_all(level: Chapter1) -> void:
	_setup_village(level)
	_setup_war(level)


# --- comparing ---------------------------------------------------------------

func _compare(a: Dictionary, b: Dictionary) -> void:
	var out: Array[String] = []
	for k: String in a:
		if k != "records":
			_diff(a[k], b.get(k), k, a.records, b.records, {}, out)
	var by := {}
	for line in out:
		var key := line.get_slice(" = ", 0)
		if not by.has(key):
			by[key] = [0, line]
		by[key][0] += 1
	var defs := func(d: Dictionary) -> Array: return d.buildings.map(func(b: Dictionary) -> String: return "%s %s %d" % [b.kind, b.def, b.town])
	if a.buildings.size() != b.buildings.size():
		printerr("SAVETEST buildings\n  ", defs.call(a), "\n  ", defs.call(b))
	printerr("SAVETEST %d differences in %d fields" % [out.size(), by.size()])
	var n := 0
	for k: String in by:
		printerr("  x%d %s" % [by[k][0], String(by[k][1]).left(260)])
		n += 1
		if n > 90:
			break


func _diff(a: Variant, b: Variant, where: String, ra: Array, rb: Array, seen: Dictionary, out: Array[String]) -> void:
	if typeof(a) != typeof(b):
		if not (a is float or a is int) or not (b is float or b is int):
			out.append("%s = %s | %s" % [where, str(a).left(90), str(b).left(90)])
			return
	if a is Dictionary:
		if a.has("ground") and str(a) != str(b):
			if a.def != b.def:
				return # (the sites' order: _first)
			for k: String in a:
				if k == "deco":
					var one: Array = a.deco.map(func(it: Array) -> String: return it[0])
					var two: Array = b.get("deco", []).map(func(it: Array) -> String: return it[0])
					if one != two:
						out.append("building %s deco = %s | %s" % [a.def, one, two])
				elif str(a[k]) != str(b.get(k)):
					out.append("building %s.%s = %s | %s" % [a.def, k, a[k], b.get(k)])
			return
		if a.get("~") == "o" and b.get("~") == "o":
			var key := Vector2i(a.i, b.i)
			if seen.has(key):
				return
			seen[key] = true
			var x: Array = ra[a.i]
			var y: Array = rb[b.i]
			if x[0] != y[0]:
				out.append("%s = class %s | %s" % [where, x[0], y[0]])
				return
			for f: String in x[1]:
				_diff(x[1][f], y[1].get(f), "%s.%s" % [x[0], f], ra, rb, seen, out)
			_diff(x[2], y[2], x[0] + ".more", ra, rb, seen, out)
			return
		if a.size() != b.size():
			out.append("%s = %d keys | %d: %s | %s" % [where, a.size(), b.size(), str(a).left(90), str(b).left(90)])
			return
		for k: Variant in a:
			if not b.has(k):
				out.append("%s = key %s gone" % [where, k])
			else:
				_diff(a[k], b[k], where + ("." + String(k) if k is String and String(k).length() > 1 else ""), ra, rb, seen, out)
	elif a is PackedFloat32Array or a is PackedByteArray:
		var n := 0
		var most := 0.0
		for i in mini(a.size(), b.size()):
			if absf(float(a[i]) - float(b[i])) > 0.0001:
				n += 1
				most = maxf(most, absf(float(a[i]) - float(b[i])))
		if n > 0 or a.size() != b.size():
			out.append("%s = %d of %d differ, most by %f" % [where, n, a.size(), most])
	elif a is Array:
		if a.size() != b.size():
			out.append("%s = %d entries | %d" % [where, a.size(), b.size()])
			var lost := (a as Array).filter(func(x: Variant) -> bool: return x is Transform3D and not (b as Array).has(x))
			for x: Transform3D in lost.slice(0, 4):
				printerr("SAVETEST lost %s at %s" % [where, x.origin])
			return
		for i in a.size():
			_diff(a[i], b[i], where, ra, rb, seen, out)
	elif a is float or a is Vector2 or a is Vector3:
		if a != b and not (is_equal_approx(a, b) if a is float else a.is_equal_approx(b)):
			out.append("%s = %s | %s" % [where, a, b])
	elif a is PackedVector2Array and a != b:
		out.append("%s = %d points | %d, first off at %d" % [where, a.size(), b.size(), range(mini(a.size(), b.size())).map(func(i: int) -> bool: return a[i] != b[i]).find(true)])
	elif a is Transform3D:
		if not a.is_equal_approx(b):
			out.append("%s = off by %s, turn %s | %s" % [where, b.origin - a.origin, a.basis.get_euler(), b.basis.get_euler()])
	elif a != b:
		out.append("%s = %s | %s" % [where, str(a).left(90), str(b).left(90)])
