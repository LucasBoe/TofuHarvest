extends Node
## Dev (a game with others, `-- --mp-probe`): every few seconds a line on what
## this machine has of the others, then quits after --probe-time (s, 30; the host 5 s later).
## --probe-acts: the players do things to each other in turn (speed, a gift, a
## road, a palisade, a field, a felled tree, a blow at a Stinger, a sting) and
## say what came of it; --probe-leave=<slot>: that one goes after 16 s.
## --probe-war: player 1's soldiers go for player 0's soldier, player 2's six
## ram player 0's hall, then the palisade; everyone prints how it stands.
## --probe-build: puts up a building right away; --probe-shot=<png>: a picture
## at the end, of the first neighbour in sight (--probe-look=home: of home).

var level: MultiplayerLevel
var _t0 := 0
var _next := 0
var _built := false
var _args := Level.user_args()
var _shot := false


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	level = get_parent()
	_t0 = Time.get_ticks_msec()


func _process(_d: float) -> void:
	var now := Time.get_ticks_msec()
	if not Net.running and Net.active():
		_t0 = now
		return
	if _args.has("probe-build") and not _built and now - _t0 > 2000:
		_built = true
		_build()
	if _args.has("probe-acts") and _act < ACTS.size() and now - _t0 > 5000 + _act * 1000:
		_do(ACTS[_act])
		_act += 1
	if _args.has("probe-leave") and int(_args["probe-leave"]) == Net.my_slot and now - _t0 > 16000:
		print("MP %s goes" % Net.my_name)
		get_tree().quit()
	if _args.has("probe-siege"):
		_siege(now)
	if _args.has("probe-war"):
		_war(now)
	if _args.has("probe-gone") and not _built and now - _t0 > 4000 and Net.my_slot == 1:
		_built = true
		_gone()
	if _args.has("probe-slow"):
		_slow(now)
	if now > _next:
		_next = now + 4000
		_line(now)
	if now - _t0 > float(_args.get("probe-time", "30")) * 1000.0 + (5000.0 if Net.my_slot == 0 else 0.0) and not _shot:
		_shot = true
		if _args.has("probe-shot") and Net.my_slot != 0:
			await _picture(_args["probe-shot"])
		print("MP %s end" % Net.my_name)
		get_tree().quit()


const ACTS := ["speed", "gift", "road", "walls", "field", "fell", "strike", "sting", "sum"]
var _act := 0
var _mon := 0


func _do(what: String) -> void:
	var map := level.map
	var me := Net.my_slot
	match what:
		"speed":
			if me == 1:
				level.set_game_speed(2.0)
		"gift": # (1 stands at 0's hall with three wood)
			if me == 1:
				var hall: PlacedBuilding = map.village().starts[0].buildings[0]
				level.player.teleport(Storage.door(hall))
				level.player.carry("wood", 3)
				level.neighbours._errand = {"slot": 0, "wb": hall}
				level.neighbours._orders = level.player.walk_orders
		"road":
			if me == 0:
				var c := map.generator.cells[map.village().hearth_cell].centroid
				map.set_road_tool(true)
				map.road_hover(Vector3(c.x + 4.0, 0, c.y))
				map.road_click(false)
				map.road_hover(Vector3(c.x + 20.0, 0, c.y))
				map.road_click(false)
				map.set_road_tool(false)
		"walls":
			if me == 1:
				map.palisades().add_cell(map.village().hearth_cell, 0)
		"field":
			if me == 0:
				var home := map.village().hearth_cell
				for id: int in [home] + Array(map.generator.cells[home].neighbors):
					if level.construction.start(id, "farm"):
						level.construction.finish_now(id)
						print("MP farm in %d, field %d" % [id, map.village().raise_field(map.village().buildings.back())])
						break
		"fell":
			if me == 1:
				var at := map.village().center
				var trees := map.find_props("tree", at, 40.0)
				print("MP trees near %d" % trees.size())
				if not trees.is_empty():
					map.fell_tree_at(trees[0], at)
		"strike": # (the last player bursts a Stinger, on the host's word)
			_mon = map.monsters().count()
			if me == Net.starts - 1:
				for m in map.monsters()._monsters:
					if map.monsters().alive(m):
						map.monsters().spear(m, m.pos + Vector2(1, 0))
						print("MP %s bursts %d" % [Net.my_name, m.id])
						break
		"sting":
			if me == 0:
				for a in level.neighbours._others():
					if a.people.has(0):
						map.monsters().stung.emit(a.people[0], 3.0)
		"sum":
			pass
	var v := map.village()
	print("MP %s after %s: x%.0f wood %d roads %d walls %d fields %d felled %d stingers %d hp %.0f prey %d lights %d" % [Net.my_name, what,
		Engine.time_scale, map.economy.amount("wood"), map.generator.roads.size(), map.palisades().cells().size(),
		v.field_farm.size(), map.timber()._felled.size(), map.monsters().count(), level.player.health,
		map.monsters().prey.call().size(), map.monsters().lights.call().size()])


## (--probe-slow, player 1: one hut raised by our own people, and a boat by the
## fire that is moved about; the others print what they see of both.)
func _slow(now: int) -> void:
	var con := level.construction
	var boats := level.map.boat_folk().boats
	if Net.my_slot == 1 and now - _t0 > 2000:
		if not _slow_on:
			_slow_on = true
			level.set_game_speed(8.0)
			con.site_progress.connect(func(_b: PlacedBuilding, p: float) -> void: _raised = p)
			var home := level.map.village().hearth_cell
			for id: int in [home] + Array(level.map.generator.cells[home].neighbors):
				if con.start(id, "hut"):
					break
			var b := Boats.Boat.new()
			b.kind = &"small"
			boats._make_node(b)
			b.pos = level.map.village().center
			b.berth = b.pos
			boats.fleet.append(b)
		boats.fleet.back().pos = level.map.village().center + Vector2((now - _t0) / 1000.0, 0)
	if now > _slow_next:
		_slow_next = now + 2000
		var seen := []
		for a in level.neighbours._others():
			for m: Neighbours.Mirror in a.mirrors.values():
				seen.append("site %.2f shown %.2f done %s" % [m.goal, m.shown, m.done])
			for b: Boats.Boat in a.boats.values():
				seen.append("boat %s" % b.pos.snappedf(0.1))
		print("MP slow %s t%d own %.2f boats %s | %s" % [Net.my_name, (now - _t0) / 1000, _raised,
			boats.fleet.map(func(b: Boats.Boat) -> Vector2: return b.pos.snappedf(0.1)), seen])


## (--probe-gone, player 1: a man held in place is hit by a neighbour's who is
## gone the same moment - he must let it be.)
func _gone() -> void:
	var sp := level.map.spearmen()
	sp.post(level.map.player_paths.walkable_position(level.map.village().center + Vector2(5, 2)), "spear")
	var s := sp.man(sp.count() - 1)
	var a: Neighbours.Apart = level.neighbours._others()[0]
	var id: int = a.foes.keys()[0]
	s.hold = true
	s.hit_by = a.foes[id]
	level.neighbours._drop_puppet(a, id)
	await get_tree().create_timer(1.0).timeout
	print("MP gone: hit_by %s" % s.hit_by)


## The soldiers posted selected, a right click on player 0's palisade / hall.
func _click(wall: bool) -> void:
	var map := level.map
	var sp := map.spearmen()
	var hall: PlacedBuilding = map.village().starts[0].buildings[0]
	var ada: Vector2 = map.village().starts[0].center
	map.fog_of_war().polo = true
	level.player.selected = false
	sp.select_many(range(sp.count()).filter(func(i: int) -> bool: return not sp.man(i).companion))
	level.rig.follow(null)
	level.rig.set_view(Vector3(ada.x, 0.0, ada.y), deg_to_rad(30.0), 26.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var at := hall.node.global_position + Vector3.UP * hall.local_box.get_center().y * hall.node.scale.y
	if wall:
		var s := map.palisades().stake_near(ada + Vector2(8, 4), 20.0)
		at = Vector3(s.p.x, map.generator.surface_at(s.p), s.p.y)
	var p := level.rig.camera.unproject_position(at)
	var what := level.world_input._batter_at(p)
	level.world_input._right_click(p, false)
	print("MP clicked %s: %s, sent %d" % ["wall" if wall else "hall", what, range(sp.count()).filter(func(i: int) -> bool:
		return sp.man(i).work != null).size()])


## (--probe-siege: player 1's soldiers break player 0's hall behind a
## palisade by hand; with =one a single spearman, with =bows archers, without
## a palisade; with =click by right clicks, the palisade first.)
func _siege(now: int) -> void:
	var map := level.map
	var sp := map.spearmen()
	var t := now - _t0
	var hall: PlacedBuilding = map.village().starts[0].buildings[0]
	var ada: Vector2 = map.village().starts[0].center
	var how: String = _args["probe-siege"]
	if _war_step == 0 and t > 1500:
		_war_step = 1
		if Net.my_slot == 0 and how in ["", "click"]:
			map.palisades().add_cell(map.village().hearth_cell, 0)
			map.palisades().finish_now()
			map.palisades().closed.emit() # (finish_now tells the others nothing)
		if Net.my_slot == 1:
			level.set_game_speed(4.0)
			for arm: String in {"one": ["spear"], "bows": ["bow", "bow", "bow"]}.get(how, ["spear", "shield", "axe", "spear", "shield", "axe", "bow", "bow"]):
				sp.post(map.player_paths.walkable_position(ada + Vector2(16, 2.0 + randf() * 5.0)), arm)
	elif _war_step == 1 and t > 3500:
		_war_step = 2
		if Net.my_slot == 1 and how == "click":
			_click(true)
		elif Net.my_slot == 1:
			sp.batter(range(sp.count()).filter(func(i: int) -> bool: return not sp.man(i).companion), hall)
	elif _war_step == 2 and how == "click" and t > 12000:
		_war_step = 3
		if Net.my_slot == 1:
			_click(false)
	if now > _war_next:
		_war_next = now + 3000
		var down := 0
		for loop: Array in map.palisades()._loops:
			for x: Palisades.Stake in loop:
				down += int(x.down)
		var men := []
		for i in sp.count():
			var s := sp.man(i)
			men.append("%s%d/%s%s %.1f" % [s.arm.left(2), roundi(s.health), "work" if s.prey is Spearmen.Work else "foe" if s.prey else "-",
				"+wall" if s.work and s.work.through.is_finite() else "", s.pos.distance_to(map.damage.wall_point(hall, s.pos))])
		print("MP siege %s t%d hall gone %.2f broken %s stakes down %d | %s | %s" % [Net.my_name, t / 1000, map.damage.hurt(hall),
			map.damage.broken(hall), down, ", ".join(men), sp.describe(sp.count() - 1).get("text", "")])


var _war_step := 0
var _war_next := 0
var _broke := false


func _war(now: int) -> void:
	var map := level.map
	var sp := map.spearmen()
	var me := Net.my_slot
	var t := now - _t0
	var st := map.village().starts[0]
	var hall: PlacedBuilding = st.buildings[0]
	var ada: Vector2 = st.center
	if _war_step == 0 and t > 1500:
		_war_step = 1
		if me == 0:
			map.palisades().add_cell(map.village().hearth_cell, 0)
			map.palisades().finish_now()
			map.palisades().closed.emit() # (finish_now tells the others nothing)
			for i in 2:
				sp.post(map.player_paths.walkable_position(ada + Vector2(5, 2 + i)), "spear")
	elif _war_step == 1 and t > 4000:
		_war_step = 2
		if me == 1:
			for arm: String in ["spear", "shield", "axe", "bow"]:
				sp.post(map.player_paths.walkable_position(ada + Vector2(8, randf() * 4.0)), arm)
			level.set_game_speed(2.0)
		elif me == 2:
			level.dev_ram(ada + Vector2(-7, 4))
	elif _war_step == 2 and t > 5500:
		_war_step = 3
		if me == 1:
			var foe: Outlaws.Outlaw = null
			for o: Outlaws.Outlaw in level.outlaws._all:
				if o.slot == 0 and o.soldier:
					foe = o
			print("MP war target %s" % [foe.describe() if foe and foe.has_method("describe") else foe])
			for i in sp.count():
				sp.attack(i, foe)
		elif me == 2:
			var r: Rams.Ram = level.rams.all[0]
			print("MP ram taken %s, may ram %s" % [level.rams.take(r, range(sp.count())), level.rams.can_ram(hall)])
			level.rams.ram_building(r, hall)
	elif _war_step == 3 and t > 26000:
		_war_step = 4
		if me == 2 and not level.rams.all.is_empty():
			var s := map.palisades().stake_near(ada + Vector2(-6, 0), 30.0)
			print("MP wall next %s" % [s.p if s else null])
			if s:
				level.rams.ram_wall(level.rams.all[0], s.p)
	if _args.has("probe-break") and me == 2 and t > 9500 and not _broke:
		_broke = true
		for i in 6:
			map.damage.strike(hall, Rams.BLOW, Vector2(level.rams.all[0].pos), true)
	if now > _war_next:
		_war_next = now + 3000
		var foes := level.outlaws._all.filter(func(o: Outlaws.Outlaw) -> bool: return o.far)
		var down := 0
		for loop: Array in map.palisades()._loops:
			for x: Palisades.Stake in loop:
				down += int(x.down)
		print("MP war %s t%d men %d hp %s lord %.0f | foes %d fighting %d attackers %s | hall gone %.2f broken %s, stakes down %d, dead %d, rams %s" % [
			Net.my_name, t / 1000, sp.count(), range(sp.count()).map(func(i: int) -> int: return roundi(sp.man(i).health)),
			level.player.health, foes.size(), level.outlaws.fighters().size(),
			range(Net.starts).map(func(k: int) -> int: return level.neighbours.attackers(k)),
			map.damage.hurt(hall), map.damage.broken(hall), down, sp.fx.lying().size(),
			level.neighbours._others().map(func(a: Neighbours.Apart) -> int: return a.rams.size())])


var _slow_on := false
var _slow_next := 0
var _raised := 0.0


func _line(now: int) -> void:
	var parts := PackedStringArray()
	for a in level.neighbours._others():
		var done := a.mirrors.values().filter(func(m: Neighbours.Mirror) -> bool: return m.done).size()
		var lord: Neighbours.Puppet = a.puppets.get(0)
		parts.append("%s: looks %d people %d sites %d done %d lord %s" % [Net.name_of(a.slot), a.looks.size(),
			a.puppets.size(), a.mirrors.size(), done, lord.goal.snappedf(0.1) if lord else "-"])
	print("MP %s t%d slot %d print %d differ %s clock %.3f x%.0f stingers %d hp %.0f | %s" % [Net.my_name, (now - _t0) / 1000,
		Net.my_slot, level.fingerprint() if now - _t0 < 3000 else 0, Net.maps_differ, level.day_night.time_of_day,
		Engine.time_scale, level.map.monsters().count(), level.player.health, " | ".join(parts)])


func _build() -> void:
	var z := level.zones
	var con := level.construction
	var home := level.map.village().hearth_cell
	var near: Array = [home] + Array(level.map.generator.cells[home].neighbors)
	for b: String in ["hut", "storage", "woodcamp"]:
		for id: int in near:
			if con.start(id, b):
				print("MP %s site %s in %d" % [Net.my_name, b, id])
				if _args["probe-build"] == "now":
					con.finish_now(id)
				break
	assert(z != null)


func _picture(path: String) -> void:
	level.map.fog_of_war().polo = true
	var at := level.map.village().center
	if _args.get("probe-look", "") != "home":
		for a in level.neighbours._others():
			at = level.map.village().starts[a.slot].center
			break
	level.rig.follow(null)
	level.rig.set_view(Vector3(at.x, 0.0, at.y), deg_to_rad(30.0), float(_args.get("probe-zoom", "26")))
	for i in 40:
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		RenderingServer.force_draw() # (a covered window draws nothing by itself)
		get_viewport().get_texture().get_image().save_png(path)
		print("MP shot ", path)
	if _args.get("probe-look", "") == "home":
		return
	# A real right click's way: on the neighbour's hall in the middle, goods packed.
	level.player.carry("wood", 2)
	var hall: PlacedBuilding = level.map.village().starts[0].buildings[0]
	var over := hall.node.global_position + Vector3.UP * hall.local_box.get_center().y * hall.node.scale.y
	var there: bool = level.world_input.elsewhere.call(level.rig.camera.unproject_position(over))
	print("MP gift ride %s, errand %s" % [there, not level.neighbours._errand.is_empty()])
	for o: Outlaws.Outlaw in level.outlaws._all:
		if o.far and o.sprite.visible and level.outlaws.targetable(o):
			level.player.selected = true
			var p := level.rig.camera.unproject_position(level.outlaws.body_position(o))
			print("MP click on %s (%s): %s, lord goes for %s; panel %s" % [o.name, o.arm, level.world_input._attack_click(p),
				level.outlaws.lord_target.name if level.outlaws.lord_target else "-", level.outlaws.describe(level.outlaws.index_of(o))])
			break
	print("MP hall broken %s, may ram %s, building under the middle %s" % [level.map.damage.broken(hall), level.rams.can_ram(hall),
		level.neighbours.building_at(level.rig.camera.unproject_position(over)) != null])
	level.pause_menu.open()
	print("MP menu open %s, paused %s" % [level.pause_menu.is_open(), get_tree().paused])
	level.pause_menu.close()
