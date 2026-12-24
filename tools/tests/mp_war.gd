extends Node
## Dev: fights between players, measured (tools/mplab.py --players 2 --script
## tools/tests/mp_war.gd -- --war=<scene> ...). Each machine runs the same
## scene and waits for the others between its steps (_all). Lines "WAR {json}".
##   --war=duel     --line=spear+spear:bow+bow (both ways) --who=host|join|both
##                  --rounds=n --at-once=n fights side by side
##   others: see _run

const DAY := 0.5
var level: MultiplayerLevel
var map: Land
var sp: Spearmen
var out: Outlaws
var nb: Neighbours
var me := 0
var args := Level.user_args()
var _t0 := 0
var _said := {} # word -> {slot: data}
var _step := 0
var _hits_out := {} # slot -> [blows, damage]
var _hits_in := {}
var _wars := [] # what the hud said of war


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	while true:
		await get_tree().process_frame
		var l := get_tree().current_scene as MultiplayerLevel
		if l != null and Net.running and l.neighbours != null:
			level = l
			break
	map = level.map
	sp = map.spearmen()
	out = level.outlaws
	nb = level.neighbours
	me = Net.my_slot
	_t0 = Time.get_ticks_msec()
	Net.told.connect(_heard)
	out.far_hurt.connect(_struck)
	nb.noticed.connect(func(text: String) -> void:
		if text.contains("war") or text.contains("attacks") or text.contains("fighting"):
			_wars.append([_now(), text])
			_log("said", {"text": text}))
	await wait(1.0)
	_truth_loop()
	# (Scenes one after another: --war=lord;siege?what=hut&men=axe+axe;...)
	var base := args
	for scene in str(args.get("war", "duel")).split(";", false):
		var parts := scene.split("?")
		args = base.duplicate()
		for a in (parts[1].split("&") if parts.size() > 1 else PackedStringArray()):
			args[a.get_slice("=", 0)] = a.get_slice("=", 1) if a.contains("=") else ""
		await _all()
		_log("scene", {"scene": scene, "fps": Engine.get_frames_per_second()})
		await call("_run_" + parts[0])
		if scene != base.get("war", "duel"):
			await _afresh()
	_log("end", {"out": _hits_out, "in": _hits_in, "ghosts": _bad})
	await get_tree().create_timer(2.0, true, false, true).timeout
	get_tree().quit()


func _now() -> float:
	return snappedf((Time.get_ticks_msec() - _t0) / 1000.0, 0.01)


func _log(what: String, d: Dictionary) -> void:
	d["k"] = what
	d["me"] = me
	d["t"] = _now()
	print("WAR ", JSON.stringify(d))


## Game seconds.
func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Everyone is here; what each brought along: slot -> data.
func _all(data: Variant = null) -> Dictionary:
	_step += 1
	var word := "s%d" % _step
	_put(word, me, data)
	Net.tell(&"wt", [word, data])
	while not Net.players.keys().all(func(s: int) -> bool: return _said.get(word, {}).has(s)):
		await get_tree().process_frame
	return _said[word]


func _put(word: String, slot: int, data: Variant) -> void:
	if not _said.has(word):
		_said[word] = {}
	_said[word][slot] = data


func _heard(slot: int, kind: StringName, d: Array) -> void:
	if kind == &"wt":
		_put(d[0], slot, d[1])
	elif kind == &"truth":
		_compare(slot, d[0])
	elif kind == &"hit":
		var r: Array = _hits_in.get(slot, [0, 0.0])
		_hits_in[slot] = [r[0] + 1, r[1] + d[1]]
		if args.has("war-verbose"):
			_log("hit_in", {"from": slot, "who": d[0], "much": d[1], "by": d[3]})


## A blow of ours at another player's person: who struck whom, and why.
func _struck(o: Outlaws.Outlaw, amount: float, _from: Vector2, by: Object) -> void:
	var r: Array = _hits_out.get(o.slot, [0, 0.0])
	_hits_out[o.slot] = [r[0] + 1, r[1] + amount]
	var war: bool = nb._apart[o.slot].war >= Neighbours.WAR - 0.001
	if args.has("war-why"):
		var s := by as Spearmen.Spearman
		_log("blow", {"at_slot": o.slot, "at_arm": o.arm, "civil": o.civil, "by": s.arm if s else ("lord" if by == level.player else "?"),
			"ordered": s.hunted if s else null, "prey_is_him": (s.prey == o) if s else null,
			"prey": _what(s.prey) if s else "", "was_war": war and r[0] > 0})


func _what(o: Object) -> String:
	if o is Outlaws.Outlaw:
		return "person of %d" % o.slot
	if o is Monsters.Monster:
		return "stinger"
	return "work" if o is Spearmen.Work else "-"


# --- is it alike on both screens ---------------------------------------------

var _bad := {"ghost": 0, "missing": 0, "health": 0, "far": 0}
var _off := {}


## What is true of our people, once a second, to all others.
func _truth_loop() -> void:
	while Net.running:
		await get_tree().create_timer(1.0, true, false, true).timeout
		if get_tree() == null or not is_instance_valid(level):
			return
		var t := {}
		for i in sp.count():
			var s := sp.man(i)
			if s.sprite.is_visible_in_tree():
				t[nb._id_of(s)] = [s.health / s.max_health, s.pos, not s.down]
		var outside := map.outdoor()
		for f in map.folks():
			for i in f.villager_count():
				var w := f.worker(i)
				if w.sprite.is_visible_in_tree():
					t[nb._id_of(w)] = [w.health / Villagers.MAX_HEALTH, w.pos, outside.has(w)]
		t[0] = [level.player.health / PlayerRider.MAX_HEALTH, level.player.map_position(), true]
		Net.tell(&"truth", [t])


func _compare(slot: int, t: Dictionary) -> void:
	var a: Neighbours.Apart = nb._apart[slot]
	var bad := {}
	for id: int in a.foes:
		if not t.has(id):
			bad[id] = "ghost"
	for id: int in t:
		var p: Neighbours.Puppet = a.puppets.get(id)
		if p == null:
			bad[id] = "missing"
		elif absf(p.health / 255.0 - float(t[id][0])) > 0.12:
			bad[id] = "health"
		elif Vector2(p.goal.x, p.goal.z).distance_to(t[id][1]) > 4.0:
			bad[id] = "far"
	for id: int in _off.keys():
		if id >= slot * 100000 and id < (slot + 1) * 100000 and not bad.has(id - slot * 100000):
			_off.erase(id)
	for id: int in bad:
		var key := slot * 100000 + id
		_off[key] = int(_off.get(key, 0)) + 1
		if _off[key] == 3: # (three looks on end)
			_bad[bad[id]] += 1
			_log("differs", {"what": bad[id], "of": slot, "id": id})


# --- tools -------------------------------------------------------------------

func _noon() -> void:
	if me == 0:
		level.day_night.time_of_day = DAY


func _home(slot: int) -> Vector2:
	return map.village().starts[slot].center


func _hall(slot: int) -> PlacedBuilding:
	return map.village().starts[slot].buildings[0]


## Open, flat ground of radius `r`, `n` of them, apart from each other and from homes.
func _fields(n: int, r: float, apart: float, from_home := 24.0) -> Array:
	var found := []
	var paths := map.player_paths
	var cells := map.generator.cells
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args.get("field-seed", "3"))
	for k in 6000:
		var c: Vector2 = cells[rng.randi() % cells.size()].centroid
		c += Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6))
		if range(Net.starts).any(func(s: int) -> bool: return _home(s).distance_to(c) < from_home):
			continue
		if found.any(func(q: Vector2) -> bool: return q.distance_to(c) < apart):
			continue
		var ok := true
		for i in 8:
			for d: float in [0.5, 1.0]:
				var q := c + Vector2.from_angle(i * TAU / 8.0) * r * d
				if paths.walkable_position(q) != q or absf(map.generator.walk_at(q) - map.generator.walk_at(c)) > 0.8:
					ok = false
		if ok:
			var way := paths.path(c + Vector2(r, 0), c - Vector2(r, 0))
			var long := 0.0
			for i in range(1, way.size()):
				long += way[i].distance_to(way[i - 1])
			ok = long < r * 2.4 and paths.path(c, _home(0)).size() > 0
		if ok:
			found.append(c)
			if found.size() >= n:
				break
	return found


## All men but the two companions gone, without a trace.
func _clear(all := false) -> void:
	for i in range(sp.count() - 1, -1, -1):
		var s := sp.man(i)
		if s.companion and not all:
			continue
		for n: Node in [s.bar, s.flame, s.light, s.zz, s.load, s.sprite]:
			if n:
				n.queue_free()
		sp._men.erase(s)
		if is_instance_valid(s.folk):
			s.folk.unhouse_guard(s)


func _peace_now() -> void:
	for a in nb._others():
		if a.war > 0.0:
			nb._peace(a)


func _war_now() -> void:
	for a in nb._others():
		nb._at_war(a, true)


func _foe_near(slot: int, p: Vector2, r: float, soldier := true) -> Outlaws.Outlaw:
	var best: Outlaws.Outlaw = null
	for o: Outlaws.Outlaw in out._all:
		if o.far and o.slot == slot and o.soldier == soldier and out.targetable(o) and o.pos.distance_to(p) < r:
			best = o
			r = o.pos.distance_to(p)
	return best


func _line(arms: Array, at: Vector2, ahead: Vector2, hold := false) -> Array:
	var men := []
	for i in arms.size():
		var p := at + ahead.orthogonal() * (i - (arms.size() - 1) * 0.5) * 1.5
		var s := sp.post(map.player_paths.walkable_position(p), arms[i])
		var post := Spearmen.Post.new()
		post.at = s.pos
		sp.assign(sp.index_of(s), post, hold)
		men.append(s)
	return men


func _alive(men: Array) -> Array:
	return men.filter(func(s: Spearmen.Spearman) -> bool: return sp.index_of(s) >= 0 and not s.down)


func _hp(men: Array) -> float:
	var sum := 0.0
	for s: Spearmen.Spearman in _alive(men):
		sum += maxf(s.health, 0.0) / s.max_health
	return snappedf(sum, 0.01)


## As at the start again, for the next scene (the dead stay dead).
func _afresh() -> void:
	if me == 0:
		level.set_game_speed(1.0)
	out.lord_stop()
	level.rams.clear()
	_clear(true)
	for m: Object in map.monsters()._monsters.duplicate():
		map.monsters().drop(m)
	for id: int in map.palisades().cells():
		if nb._walls.has(id):
			map.palisades().remove_cell(id)
	_noon()
	_heal_all()
	level.player.teleport(_home(me) + Vector2(3, 0))
	level.player.health = PlayerRider.MAX_HEALTH
	await _all()
	await wait(3.0)
	_heal_all()
	_peace_now()
	sp.spawn_defaults(level.player, level.player.map_position())
	_hits_out = {}
	_hits_in = {}
	await wait(1.0)


func _heal_all() -> void:
	for b: PlacedBuilding in map.damage._hurt.keys():
		if not map.damage.theirs.has(b):
			var h: Object = map.damage._hurt[b]
			if h.site:
				level.construction.drop_repair(h.site)
				h.site = null
			map.damage._worked_in(0, b)


# --- duels: who wins ----------------------------------------------------------

## --line=a+b:c+d,e:f : the attacker's arms, the defender's. Each fought
## --rounds times; --who: who attacks (both: each goes for the other).
func _run_duel() -> void:
	var lines: PackedStringArray = str(args.get("line", "spear:spear")).split(",")
	var rounds := int(args.get("rounds", "10"))
	var who: String = args.get("who", "alt")
	var most := float(args.get("most", "45"))
	var big := 0
	for l in lines:
		big = maxi(big, l.split(":")[0].split("+").size())
	var fields := _fields(int(args.get("at-once", "5")), 7.0 + big, 30.0 + big * 3.0)
	if me == 0:
		_log("fields", {"n": fields.size()})
	if float(args.get("speed", "1")) != 1.0 and me == 0:
		level.set_game_speed(float(args["speed"]))
	var jobs := []
	for r in rounds:
		for l in lines:
			for w: String in (["host", "join"] if who == "alt" else [who]):
				jobs.append([l, w])
	var i := 0
	while i < jobs.size():
		var batch := jobs.slice(i, i + fields.size())
		i += batch.size()
		_noon()
		_clear()
		_peace_now()
		await _all()
		await wait(1.6)
		var mine := []
		for k in batch.size():
			var arms: PackedStringArray = batch[k][0].split(":")
			var attacks: bool = batch[k][1] == "both" and me == 0 or (batch[k][1] == ("host" if me == 0 else "join"))
			var side := Vector2.from_angle(k * 1.3 + i * 0.7) * (1.0 if me == 0 else -1.0)
			mine.append(_line(Array(arms[0 if attacks else 1].split("+")), fields[k] + side * 6.0, side))
		await wait(2.0)
		await _all()
		var began := _now()
		for k in batch.size():
			var goes: bool = batch[k][1] == "both" or batch[k][1] == ("host" if me == 0 else "join")
			if goes:
				var foes := out._all.filter(func(o: Outlaws.Outlaw) -> bool:
					return o.far and o.soldier and out.targetable(o) and o.pos.distance_to(fields[k]) < 14.0)
				for m in (mine[k] as Array).size():
					if not foes.is_empty():
						sp.attack(sp.index_of(mine[k][m]), foes[m % foes.size()])
		var ends := {}
		var t := 0.0
		while t < most:
			await wait(0.5)
			t += 0.5
			for k in batch.size():
				if not ends.has(k) and (_alive(mine[k]).is_empty() or _foe_near(1 - me, fields[k], 16.0) == null):
					ends[k] = [_now() - began, _alive(mine[k]).size(), _hp(mine[k])]
			if ends.size() == batch.size():
				break
		var got: Dictionary = await _all(range(batch.size()).map(func(k: int) -> Array:
			return ends.get(k, [-1.0, _alive(mine[k]).size(), _hp(mine[k])])))
		if me == 0:
			for k in batch.size():
				_log("duel", {"line": batch[k][0], "who": batch[k][1], "host": got[0][k], "join": got[1][k], "field": k})


# --- peace: does war start by itself? -----------------------------------------

## The two players' soldiers (all arms), lords and villagers among each other,
## nobody ordered to strike: by day, then Stingers coming down on them by
## night. --only=<arm>: only that arm on the one side (the host's) and
## --their=<arm> on the other.
func _run_peace() -> void:
	var mine: Array = str(args.get("only" if me == 0 else "their", "spear+shield+axe+bow")).split("+")
	var at: Vector2 = _fields(1, 8.0, 30.0)[0]
	_noon()
	await _all()
	_clear(true)
	var men := []
	for i in 6:
		var p := at + Vector2.from_angle(i * TAU / 6.0 + me * TAU / 12.0) * 2.2
		men.append_array(_line([mine[i % mine.size()]], p, Vector2.UP))
	level.player.teleport(at + Vector2(3.5 * (1 if me == 0 else -1), 0))
	await _all()
	# By day: to and fro through each other.
	for k in 6:
		var way := Vector2.from_angle(k * 1.1) * (5.0 if (k + me) % 2 == 0 else -5.0)
		sp.send(men.map(sp.index_of), at + way)
		level.player.walk_to(at - way)
		await wait(5.0)
	await _all()
	_log("day_over", {"out": _hits_out.duplicate(true), "war": nb.at_war(1 - me)})
	# By night: Stingers.
	if me == 0:
		level.day_night.time_of_day = 0.92
	for i in men.size():
		sp.send([sp.index_of(men[i])], at + Vector2.from_angle(i * TAU / 6.0 + me * TAU / 12.0) * 2.2)
	await wait(4.0)
	await _all()
	var mon := map.monsters()
	var burst := 0
	for k in 20:
		if me == 0:
			level.day_night.time_of_day = 0.95
			for i in 3:
				mon.arrive(at + Vector2.from_angle(randf() * TAU) * 7.0)
			burst += 3
		await wait(4.0)
		if nb.at_war(1 - me) and not args.has("go-on"):
			break
	_log("night_over", {"out": _hits_out, "war": nb.at_war(1 - me), "stingers": burst, "men": _alive(men).size(),
		"left": mon.count()})
	await _all()


## A gift is brought to the other's hall, past their villagers and soldiers, and
## soldiers walk through the other's village. (Real right clicks: _clicks.)
func _run_visit() -> void:
	_noon()
	await _all()
	_line(["spear", "shield", "axe", "bow"], _home(me) + Vector2(5, 0), Vector2.RIGHT)
	await _all()
	for k in 3:
		_noon()
		var lord := level.player
		lord.teleport(Storage.door(_hall(me)))
		lord.carry("wood", 2)
		lord.walk_to(Storage.door(_hall(1 - me)))
		nb._errand = {"slot": 1 - me, "wb": _hall(1 - me)}
		nb._orders = lord.walk_orders
		sp.send(range(sp.count()), _home(1 - me) + Vector2(4, k * 2))
		# (till he is there and has handed it over; who is lost on the way, and to what)
		var men := range(sp.count()).map(sp.man)
		var last := {}
		var there := -1.0
		var given := -1.0
		for q in 360:
			await wait(0.5)
			for m: Spearmen.Spearman in men.duplicate():
				if sp.index_of(m) < 0:
					men.erase(m)
					_log("lost", {"n": k, "s": q * 0.5, "arm": m.arm, "last": last.get(m, "?")})
				else:
					last[m] = "at %s hp%.0f %s after %s" % [m.pos.snappedf(0.1), m.health, Spearmen.St.keys()[m.state], _what(m.prey)]
			if there < 0.0 and lord.map_position().distance_to(Storage.door(_hall(1 - me))) < 3.0:
				there = q * 0.5
			if lord.carried() == 0:
				given = q * 0.5
				break
		_log("visit", {"n": k, "war": nb.at_war(1 - me), "out": _hits_out.duplicate(true), "there": there, "given": given, "men_left": men.size(),
			"lord_from_door": snappedf(lord.map_position().distance_to(Storage.door(_hall(1 - me))), 0.1), "errand": not nb._errand.is_empty(),
			"homes_apart": snappedf(_home(0).distance_to(_home(1)), 0.1),
			"men_from": men.map(func(m: Spearmen.Spearman) -> float: return snappedf(m.pos.distance_to(_home(1 - me)), 0.1))})
	await _all()


## Right clicks at peace, as a player makes them: the lord (goods packed), or
## the soldiers, sent at spots round the other's people and buildings.
func _run_clicks() -> void:
	_noon()
	await _all()
	if me == 0:
		await wait(12.0)
		await _all()
		return
	map.fog_of_war().polo = true
	var cam := level.rig.camera
	var ada := _home(0)
	for close: float in [9.0, 16.0, 26.0]:
		level.rig.follow(null)
		level.rig.set_view(Vector3(ada.x, 0.0, ada.y), deg_to_rad(30.0), close)
		for i in 4:
			await get_tree().process_frame
		# A grid of points over their hall: what would a right click there do?
		var hall := _hall(0)
		var over := {"attack": 0, "gift": 0, "none": 0}
		level.player.selected = true
		for x in range(8, 952, 6):
			for y in range(8, 532, 6):
				var p := Vector2(x, y)
				if nb.building_at(p) == null:
					continue
				over["attack" if level.world_input._enemy_at(p) != null else "gift"] += 1
		var people := 0
		var clicked := 0
		for o: Outlaws.Outlaw in out._all:
			if o.far and out.targetable(o) and o.sprite.visible:
				people += 1
				var q := cam.unproject_position(out.body_position(o))
				for dx in range(-60, 61, 2):
					for dy in range(-60, 61, 2):
						clicked += int(out.pick(q + Vector2(dx, dy), cam) == o)
		_log("clicks", {"zoom": close, "on_buildings": over, "people": people, "hall": hall != null,
			"px_per_person": snappedf(clicked * 4.0 / maxi(people, 1), 1.0), "slack": UnitPicking.SLACK})
	level.player.selected = false
	await wait(12.0)
	await _all()


# --- lords, villagers ----------------------------------------------------------

## Player 1's men go for player 0's lord; what each side sees of him.
func _run_lord() -> void:
	_noon()
	var at: Vector2 = _fields(1, 8.0, 30.0)[0]
	await _all()
	if me == 0:
		level.player.teleport(at)
		level.player.fell.connect(func() -> void: _log("lord_fell", {"pos": level.player.map_position(), "hp": level.player.health}))
	else:
		_line(["spear", "axe", "spear", "axe", "spear", "axe", "shield"].slice(0, int(args.get("men", "7"))), at + Vector2(5, 0), Vector2.RIGHT)
	await wait(1.5)
	await _all()
	if me == 1:
		for i in range(2, sp.count()):
			sp.attack(i, nb._apart[0].foes[0])
	for k in 60:
		await wait(0.5)
		if me == 0:
			_log("lord", {"pos": level.player.map_position().snappedf(0.1), "hp": snappedf(level.player.health, 0.1), "going": level.player.is_moving(),
				"home": snappedf(level.player.map_position().distance_to(_home(0)), 0.1), "after": out.lord_target != null})
		else:
			var p: Neighbours.Puppet = nb._apart[0].puppets.get(0)
			_log("lord", {"seen": Vector2(p.goal.x, p.goal.z).snappedf(0.1) if p else null, "hp": snappedf(p.health / 255.0 * 40.0, 0.1) if p else -1,
				"men": range(2, sp.count()).map(func(i: int) -> String: return "%s %.0f" % [sp.man(i).state, sp.man(i).pos.distance_to(_home(0))])})
	await _all()


## Player 1's men go for player 0's villagers, by day and night: who falls, who
## lies there, on both screens; and what is left of the place.
func _run_raid() -> void:
	_noon()
	await _all()
	if me == 1:
		if args.has("companions"):
			for i in 2:
				sp.put(i, map.player_paths.walkable_position(_home(0) + Vector2(12, i * 2)))
			if args.has("with-lord"):
				level.player.teleport(_home(0) + Vector2(12, 5))
		else:
			_line(str(args.get("men", "spear+axe+spear+bow")).split("+"), _home(0) + Vector2(12, 0), Vector2.RIGHT)
	await wait(2.0)
	await _all()
	var v := map.villagers()
	var till := int(args.get("raid-s", "90"))
	var fell := [0]
	var count := func() -> void: fell[0] += 1
	if me == 0: # (--at-lord: is he worth striking down at his own hall?)
		level.player.teleport(_home(0) + Vector2(4, 0))
		level.player.fell.connect(count)
	for k in till:
		if me == 1:
			for i in sp.count():
				if sp.man(i).prey == null and not sp.man(i).down:
					var foe := _foe_near(0, sp.man(i).pos, 40.0, false)
					var guard := _foe_near(0, sp.man(i).pos, 8.0, true)
					if args.has("at-lord"):
						guard = nb._apart[0].foes.get(0)
					if guard or foe:
						sp.attack(i, guard if guard else foe)
			if args.has("with-lord") and out.lord_target == null:
				var foe := _foe_near(0, level.player.map_position(), 40.0, false)
				if foe:
					out.lord_attack(foe)
		await wait(1.0)
		if k % 10 == 9:
			var down := 0
			for i in v.villager_count():
				down += int(v.worker(i).state == Villagers.St.DOWN)
			_log("raid", {"s": k + 1, "people": v.villager_count(), "down": down, "soldiers": sp.count(), "hp": range(sp.count()).map(func(i: int) -> int: return roundi(sp.man(i).health)),
				"lord": roundi(level.player.health), "lord_fell": fell[0], "sees": nb._apart[1 - me].puppets.size(),
				"sees_down": nb._apart[1 - me].foes.values().filter(func(o: Outlaws.Outlaw) -> bool: return o.state == Outlaws.St.DOWN).size(),
				"bodies": sp.fx.lying().size(), "tod": snappedf(level.day_night.time_of_day, 0.01), "war": nb.at_war(1 - me)})
	if me == 0:
		level.player.fell.disconnect(count)
	if args.has("till-dawn"):
		if me == 0:
			level.day_night.time_of_day = 0.24
		await wait(25.0)
		_log("raid", {"s": "dawn", "people": v.villager_count(), "bodies": sp.fx.lying().size(), "tod": snappedf(level.day_night.time_of_day, 0.01),
			"names": sp.fx.lying().map(func(f: Object) -> String: return str(f.get("sprite").get_meta("who", "far" if f.get("sprite").has_meta("far") else "man")))})
	await _all()


# --- war and peace -------------------------------------------------------------

func _stand() -> Dictionary:
	return {"war_with": range(Net.starts).filter(func(s: int) -> bool: return nb.at_war(s)),
		"left": range(Net.starts).map(func(s: int) -> float: return snappedf(nb._apart[s].war, 0.1) if s != me else 0.0),
		"x": Engine.time_scale, "players": Net.players.size()}


## Player 1 strikes one of player 0's soldiers once; the others' men stand
## beside them. Then nothing: who is at war with whom, every 5 s, till it is
## over. --with-axe: 1's man is an axeman fighting on; --pause / --speed=n
## while it lasts; --leave=<slot> 10 s in; --broken: only an already broken hall
## is struck.
func _run_war() -> void:
	_noon()
	var at: Vector2 = _fields(1, 8.0, 30.0)[0]
	await _all()
	var men := _line([{0: "shield", 1: "axe" if args.has("with-axe") else "spear"}.get(me, "shield")],
		at + Vector2.from_angle(me * TAU / 3.0 + 0.3) * (1.3 if args.has("with-axe") else 3.0), Vector2.RIGHT)
	if args.has("broken"):
		var hall := _hall(0)
		if me == 0:
			for i in 6:
				map.damage.strike(hall, 9.0, hall.node.position.x * Vector2.RIGHT, true)
			_peace_now()
		if me == 1:
			sp.put(sp.index_of(men[0]), map.player_paths.walkable_position(_home(0) + Vector2(9, 3)))
	await wait(2.0)
	await _all()
	_log("before", _stand())
	if me == 1:
		if args.has("broken"):
			sp.batter([sp.index_of(men[0])], _hall(0))
			# (and a blow as it falls the same moment: as if told late)
			if args.has("late"):
				map.damage.asked.emit(_hall(0), 0.1, _home(0))
		else:
			sp.attack(sp.index_of(men[0]), _foe_near(0, at, 9.0))
	if args.has("with-axe"):
		await wait(14.0)
	else:
		for k in 40: # (till the first blow)
			await wait(0.1)
			if nb._others().any(func(a: Neighbours.Apart) -> bool: return a.war > 0.0):
				break
		_clear()
	_log("struck", _stand())
	await _all()
	_clear()
	if args.has("leave") and int(args.leave) == me:
		await wait(10.0)
		_log("leaves", {})
		get_tree().quit()
		return
	if args.has("pause") and me == 0:
		await wait(5.0)
		level.set_game_speed(0.0)
	if args.has("speed") and me == 0:
		level.set_game_speed(float(args["speed"]))
	for k in int(args.get("watch", "15")):
		await get_tree().create_timer(5.0, true, false, true).timeout
		_log("stand", _stand())
	if args.has("pause") and me == 0:
		level.set_game_speed(1.0)
	await get_tree().create_timer(3.0, true, false, true).timeout


# --- sieges --------------------------------------------------------------------

func _hut(slot: int) -> void:
	if me == slot:
		var home := map.village().hearth_cell
		for id: int in [home] + Array(map.generator.cells[home].neighbors):
			if level.construction.start(id, "hut"):
				level.construction.finish_now(id)
				return


## How long --men=a+b (player 1's) or a ram take for player 0's --what=hut|hall|wall;
## (nobody defends; the men stay by it afterwards for --stay s: is it mended?)
func _run_siege() -> void:
	var what: String = args.get("what", "hall")
	_hut(0)
	if me == 0 and what == "wall":
		map.palisades().add_cell(map.village().hearth_cell, 0)
		map.palisades().finish_now()
	if me == 0:
		_clear(true)
		_lord_away()
	if me == 0 and args.has("speed"):
		level.set_game_speed(float(args["speed"]))
	_noon()
	await wait(3.0)
	await _all()
	var ada := _home(0)
	var b: PlacedBuilding = _hall(0)
	if what == "hut":
		b = map.village().buildings.back() if me == 0 else nb._apart[0].mirrors.values().back().wb
	var from := map.player_paths.walkable_position(ada + Vector2(17, 3))
	var stake: Palisades.Stake = map.palisades().stake_near(ada + Vector2(8, 3), 20.0) if what == "wall" else null
	var t := 0.0
	var men := []
	if me == 1:
		_clear(true)
		if args.has("ram"):
			level.dev_ram(from)
			await wait(1.0)
			level.rams.take(level.rams.all[0], range(sp.count()))
			if stake:
				level.rams.ram_wall(level.rams.all[0], stake.p)
			else:
				level.rams.ram_building(level.rams.all[0], b)
		else:
			men = _line(str(args.get("men", "spear")).split("+"), from, Vector2.RIGHT)
			await wait(1.0)
			sp.batter(men.map(sp.index_of), null if stake else b, stake.p if stake else Vector2.INF)
	else:
		await wait(1.0)
	await _all()
	var first := -1.0
	var done := -1.0
	var most := float(args.get("most", "400"))
	var stands := BuildingDamageScript.stands(b)
	while t < most:
		await wait(0.25)
		t += 0.25
		_noon()
		var harm: float = _worst_stake() if stake else map.damage.hurt(b)
		if stake and me == 1 and fmod(t, 15.0) == 0.0 and t <= 60.0:
			_log("at_wall", {"s": t, "worst": snappedf(harm, 0.01), "aim": stake.p.snappedf(0.1), "men": men.map(func(s: Spearmen.Spearman) -> String:
				return "%s %s %.1f from it%s%s" % [s.arm, Spearmen.St.keys()[s.state], s.pos.distance_to(stake.p), " work" if s.work else "",
					" through" if s.work and s.work.through.is_finite() else ""])})
		if first < 0.0 and harm > 0.0:
			first = t
		if harm >= 1.0:
			done = t
			break
	_log("siege", {"what": what, "men": "ram" if args.has("ram") else args.get("men", "spear"), "first": first, "done": done,
		"stands": stands, "harm": map.damage.hurt(b), "stakes_down": _stakes_down(), "work_left": men.map(func(s: Spearmen.Spearman) -> bool: return s.work != null)})
	var stay := float(args.get("stay", "0"))
	var k := 0.0
	while k < stay:
		await wait(5.0)
		k += 5.0
		_noon()
		_log("after", {"s": k, "harm": snappedf(map.damage.hurt(b), 0.01), "broken": map.damage.broken(b), "war": nb.at_war(1 - me), "stakes_down": _stakes_down(),
			"reed": map.economy.amount("reed"), "mud": map.economy.amount("mud"), "wood": map.economy.amount("wood")})
	await _all()


const BuildingDamageScript := preload("res://scripts/core/village/building_damage.gd")


## (Beside his hall he strikes back, and alone fells three of them.)
func _lord_away() -> void:
	level.player.teleport(_fields(1, 6.0, 30.0, 40.0)[0])


func _stakes_down() -> int:
	var down := 0
	for loop: Array in map.palisades()._loops:
		for x: Palisades.Stake in loop:
			down += int(x.down)
	return down


## How badly the worst off stake is (1: down, a gap to walk through).
func _worst_stake() -> float:
	var worst := 0.0
	for loop: Array in map.palisades()._loops:
		for x: Palisades.Stake in loop:
			worst = maxf(worst, 1.0 if x.down else x.hurt)
	return worst


## A hall 30 % gone, its attackers standing beside it / fighting its people: when
## is it mended?
func _run_mend() -> void:
	_noon()
	await _all()
	var hall := _hall(0)
	if me == 0:
		_clear(true)
		_lord_away()
	await _all()
	if me == 1:
		var men := _line(["spear", "shield", "axe"], _home(0) + Vector2(12, 3), Vector2.RIGHT)
		await wait(1.0)
		sp.batter(men.map(sp.index_of), hall)
		for k in 900:
			if map.damage.hurt(hall) >= float(args.get("harm", "0.3")):
				break
			await wait(0.1)
		sp.send(men.map(sp.index_of), _home(0) + Vector2(9, 3), true)
		_log("stopped", {"harm": map.damage.hurt(hall)})
	await _all()
	for k in 40:
		await wait(2.0)
		_noon()
		_log("mend", {"s": k * 2 + 2, "harm": snappedf(map.damage.hurt(hall), 0.01), "units": map.damage.units_for(hall), "war": nb.at_war(1 - me)})
		if map.damage.hurt(hall) <= 0.0:
			break
	await _all()


# --- palisades: who gets in ----------------------------------------------------

func _run_walls() -> void:
	_noon()
	if me == 0:
		_clear(true)
		_lord_away()
		map.palisades().add_cell(map.village().hearth_cell, 0)
		map.palisades().finish_now()
	await wait(2.0)
	await _all()
	var ada := _home(0)
	var men := []
	if me == 1:
		for k in 6:
			men.append_array(_line(["spear"], ada + Vector2.from_angle(k * TAU / 6.0) * 20.0, Vector2.RIGHT))
		await wait(1.0)
		if args.has("war"):
			pass
		for s: Spearmen.Spearman in men:
			sp.send([sp.index_of(s)], ada + (s.pos - ada).normalized() * 3.0)
	await wait(25.0)
	var gates := map.palisades().gates_in(Rect2(ada - Vector2(40, 40), Vector2(80, 80))).size() / 2
	var small := map.palisades().wickets_in(Rect2(ada - Vector2(40, 40), Vector2(80, 80))).size() / 2
	_log("walls", {"gates": gates, "wickets": small, "at": Array(map.palisades().gates_in(Rect2(ada - Vector2(40, 40), Vector2(80, 80)))).map(func(q: Vector2) -> Vector2: return q.snappedf(0.1)), "stakes_down": _stakes_down(), "war": nb.at_war(1 - me),
		"in": men.filter(func(s: Spearmen.Spearman) -> bool: return s.pos.distance_to(ada) < 5.5).size(), "of": men.size(),
		"dist": men.map(func(s: Spearmen.Spearman) -> float: return snappedf(s.pos.distance_to(ada), 0.1))})
	if me == 1: # (and at the hall: do they break the wall or walk in?)
		_clear()
		men = _line(["spear", "axe", "shield"], ada + Vector2(17, 3), Vector2.RIGHT)
		await wait(0.5)
		sp.batter(men.map(sp.index_of), _hall(0))
	for k in 60:
		await wait(1.0)
		if me == 1 and k % 6 == 0:
			_log("to_hall", {"s": k + 1, "worst_stake": snappedf(_worst_stake(), 0.01), "stakes_down": _stakes_down(), "men": men.map(func(s: Spearmen.Spearman) -> String:
				return "%s %s %.1f from fire%s%s" % [s.arm, Spearmen.St.keys()[s.state], s.pos.distance_to(ada), " work" if s.work else "",
					" through" if s.work and s.work.through.is_finite() else ""])})
		if map.damage.hurt(_hall(0)) > 0.0:
			_log("walls_batter", {"s": k + 1, "stakes_down": _stakes_down()})
			break
	await _all()


## Player 0's palisade round his hall, a hut's cell beside it and two more: do its
## gates stand in the same places on both screens? (walls_at: every gate post.)
func _run_gates() -> void:
	_noon()
	_hut(0)
	await wait(2.0)
	await _all()
	var home: int = _hall(0).cell_id
	for k in 3:
		if me == 0:
			if k == 0:
				map.palisades().add_cell(home, 0)
			elif k == 1:
				map.palisades().add_cell(map.village().buildings.back().cell_id, 0)
			else:
				map.palisades().add_cells(map.generator.cells[home].neighbors.slice(0, 3), 0)
			map.palisades().finish_now()
		await wait(12.0)
		var ada := _home(0)
		var at := map.palisades().gates_in(Rect2(ada - Vector2(60, 60), Vector2(120, 120)))
		var posts := Array(at).map(func(q: Vector2) -> Vector2: return q.snappedf(0.1))
		posts.sort()
		var theirs: Dictionary = await _all(posts)
		var other: Array = theirs[1 - me]
		var off := 0.0
		for p: Vector2 in posts:
			var near := INF
			for q: Vector2 in other:
				near = minf(near, p.distance_to(q))
			off = maxf(off, near)
		_log("gates", {"step": k, "mine": posts.size(), "theirs": other.size(), "worst_off": snappedf(off, 0.1), "at": posts})


# --- rams ----------------------------------------------------------------------

## Player 1's ram loses a carrier (killed) in phase --phase=called|carried|ramming|setting,
## with --spare=n men beside it; then six new men are sent to it; then player 0
## tries to take it.
func _run_ram() -> void:
	_noon()
	await _all()
	var ada := _home(0)
	var hall := _hall(0)
	var phase: String = args.get("phase", "carried")
	if me == 0:
		_clear(true)
		await _all()
		# Can we take theirs?
		var node: Array = nb._apart[1].rams.values()
		level.rig.follow(null)
		if not node.is_empty():
			var n: Node3D = node[0][0]
			level.rig.set_view(n.position, deg_to_rad(30.0), 16.0)
			await get_tree().process_frame
			await get_tree().process_frame
			map.fog_of_war().polo = true
			_log("theirs", {"seen": n.position, "pick": level.rams.pick(level.rig.camera.unproject_position(n.global_position), level.rig.camera) != null,
				"mine": level.rams.all.size()})
		else:
			_log("theirs", {"seen": null})
		await _all()
		return
	_clear(true)
	var from := map.player_paths.walkable_position(ada + Vector2(15, 4))
	level.dev_ram(from)
	await wait(1.0)
	var r: Rams.Ram = level.rams.all[0]
	var spare := []
	for i in int(args.get("spare", "0")):
		spare.append_array(_line(["spear"], r.pos + Vector2(3.0, i * 1.5 - 1.0), Vector2.RIGHT))
	level.rams.take(r, range(6))
	level.rams.ram_building(r, hall)
	if not spare.is_empty() and args.has("escort"):
		# (as map_controls' _ram_click sends those selected with it)
		var to: Vector2 = map.damage.wall_point(hall, r.pos)
		sp.send(spare.map(sp.index_of), to - (to - r.pos).limit_length(3.0) + (to - r.pos).normalized().orthogonal() * 3.0, true)
		level.rams.escort(r, spare)
	var want: int = {"called": Rams.St.CALLED, "carried": Rams.St.CARRIED, "ramming": Rams.St.RAMMING, "setting": Rams.St.SETTING}[phase]
	var t := 0.0
	while t < 60.0:
		if phase == "setting" and r.state == Rams.St.CARRIED and r.lift >= 1.0:
			level.rams.set_down(r)
		if r.state == want and (phase != "ramming" or r.t > 0.5) and (phase != "carried" or r.lift >= 1.0):
			break
		await wait(0.1)
		t += 0.1
	var victim: Object = r.men[int(args.get("place", "0"))] if not r.men.is_empty() else null
	_log("ram", {"phase": phase, "at": Rams.St.keys()[r.state], "t": t})
	if victim:
		sp.hurt(victim, 99.0, r.pos + Vector2(3, 3))
	for k in 13:
		await wait(1.0)
		if k in [0, 2, 8, 12]:
			_log("ram", {"s": k + 1, "state": Rams.St.keys()[r.state], "men": r.men.size(), "count": sp.count(), "far": spare.map(func(m: Spearmen.Spearman) -> float: return snappedf(m.pos.distance_to(r.pos), 0.1)), "harm": snappedf(map.damage.hurt(hall), 0.01),
				"aim": r.work != null, "each": range(sp.count()).map(func(i: int) -> String: return "%s%s" % [Spearmen.St.keys()[sp.man(i).state], " haul" if sp.man(i).haul else ""])})
	# Six new ones for it (or five and one more).
	while sp.count() < 6:
		_line(["spear"], r.pos + Vector2(4, sp.count() - 3), Vector2.RIGHT)
	if r.state == Rams.St.LYING:
		_log("ram", {"retake5": level.rams.take(r, range(5)), "retake6": level.rams.take(r, range(sp.count()))})
	level.rams.ram_building(r, hall)
	await wait(24.0)
	_log("ram", {"s": "again", "state": Rams.St.keys()[r.state], "men": r.men.size(), "harm": snappedf(map.damage.hurt(hall), 0.01), "broken": map.damage.broken(hall)})
	if r.state != Rams.St.LYING:
		level.rams.lay_down(r)
	await _all()
	await _all()


# --- orders in a fight ---------------------------------------------------------

## Player 0's five men stand (--hold: held there); player 1's archers shoot from
## afar / men run off: --what=archers|retreat|chase|idle|water|guard
func _run_orders() -> void:
	_noon()
	var what: String = args.get("what", "archers")
	var at: Vector2 = _fields(1, 14.0, 30.0)[0] if what != "water" else _shore()
	await _all()
	var hold := args.has("hold")
	var men := []
	match what:
		"archers": # 3 archers at the edge of their range against 4 men standing
			men = _line(["spear", "shield", "axe", "spear"], at, Vector2.LEFT, hold) if me == 0 \
				else _line(["bow", "bow", "bow"], at + Vector2(10, 0), Vector2.RIGHT)
		"retreat", "chase":
			men = _line(["spear", "spear", "spear"], at, Vector2.LEFT) if me == 0 \
				else _line(["spear", "axe", "spear"], at + Vector2(5, 0), Vector2.RIGHT)
		"idle": # two fight, others of the same side stand 5, 8, 12, 16 m off
			men = _line(["shield", "shield"], at, Vector2.LEFT) if me == 0 \
				else _line(["spear", "spear"], at + Vector2(3, 0), Vector2.RIGHT)
			for d: float in [5.0, 8.0, 12.0, 16.0]:
				men.append_array(_line(["spear"], at + Vector2(-d if me == 0 else d + 3.0, 2.0), Vector2.LEFT, hold))
		"guard": # the lord attacked, his two companions guard him
			if me == 0:
				level.player.teleport(at)
				for i in 2:
					sp.put(i, at + Vector2(1, i * 2 - 1))
					sp.assign(i, level.player, true)
				men = [sp.man(0), sp.man(1)]
			else:
				men = _line(["spear", "spear"], at + Vector2(8, 0), Vector2.RIGHT)
		"water":
			men = _line(["spear", "spear", "shield"], at, Vector2.LEFT, hold) if me == 0 \
				else _line(["spear", "axe", "spear", "bow"], at + Vector2(6, 0), Vector2.RIGHT)
	await wait(2.0)
	await _all()
	if me == 1:
		var foe := nb._apart[0].foes.get(0) as Outlaws.Outlaw if what == "guard" else null
		for s: Spearmen.Spearman in men.slice(0, 2 if what == "idle" else 9):
			sp.attack(sp.index_of(s), foe if foe else _foe_near(0, s.pos, 30.0))
	var ran := false
	for k in int(args.get("secs", "30")):
		await wait(1.0)
		if what in ["retreat", "chase"] and me == 0 and nb.at_war(1) and not ran and k > 2:
			ran = true
			sp.send(_alive(men).map(sp.index_of), _home(0) + Vector2(3, 0), true)
			_log("runs", {"men": _hp(men)})
		if k % 3 == 2:
			_log("orders", {"what": what, "s": k + 1, "men": men.map(func(s: Spearmen.Spearman) -> String:
				return "dead" if sp.index_of(s) < 0 else "%s %s hp%.0f from_field %.0f%s" % [s.arm, Spearmen.St.keys()[s.state], s.health, s.pos.distance_to(at),
					" hunts" if s.hunted else ""]), "war": nb.at_war(1 - me), "lord": roundi(level.player.health),
				"in_water": men.filter(func(s: Spearmen.Spearman) -> bool: return sp.index_of(s) >= 0 and map.generator.is_water(s.pos, 0.1)).size()})
	await _all()


## A strip of ground by the water, some open ground to its east.
func _shore() -> Vector2:
	var paths := map.player_paths
	for c in map.generator.cells:
		for i in 24:
			var p: Vector2 = c.centroid + Vector2.from_angle(i * TAU / 24.0) * 4.0
			if paths.walkable_position(p) == p and paths.walkable_position(p + Vector2(6, 0)) == p + Vector2(6, 0) \
					and range(Net.starts).all(func(s: int) -> bool: return _home(s).distance_to(p) > 20.0) \
					and map.generator.is_water(p + Vector2(-1.5, 0), 0.0) and map.generator.is_water(p + Vector2(-1.5, 2), 0.0):
				return p
	return _home(0) + Vector2(20, 0)


# --- how early can an attack come? -----------------------------------------------

## Player 1 goes for soldiers as fast as it can (a training camp first, then
## spearmen one after another, a companion teaching); player 0 does nothing.
## Alone in the lab: --players 1 is no game, so two. Speed --speed=n.
func _run_early() -> void:
	level.set_game_speed(float(args.get("speed", "4")))
	var v := map.villagers()
	var e := map.economy
	var days := 0.0
	var was: float = level.day_night.time_of_day
	var start := was
	_log("early", {"day": 0.0, "tod": snappedf(was, 0.01), "people": v.villager_count(), "wood": e.amount("wood"), "food": e.amount("food"),
		"reed": e.amount("reed"), "shields": e.amount("shields"), "bows": e.amount("bows"), "axes": e.amount("battle_axes")})
	var had := sp.count()
	var said := 0.0
	var camp: PlacedBuilding = null
	var ram := false
	while days < float(args.get("days", "3")):
		await wait(2.0)
		var now: float = level.day_night.time_of_day
		days += wrapf(now - was, -0.5, 0.5)
		was = now
		if me != 1:
			continue
		if camp == null:
			for b: PlacedBuilding in map.village().buildings:
				if b.def_id == "training_camp":
					camp = b
					_log("early", {"day": snappedf(days, 0.01), "what": "camp stands"})
					sp.assign(0, b, true)
			if camp == null and level.construction.sites().is_empty():
				# (the carpenter first, he builds; a hut if there is no bed or hand left)
				for b: String in ["carpenter", "training_camp", "hut"]:
					if b == "carpenter" and map.village().buildings.any(func(x: PlacedBuilding) -> bool: return x.def_id == b):
						continue
					if await _order(b):
						_log("early", {"ordered": b, "day": snappedf(days, 0.01)})
						break
					if fmod(said, 30.0) == 0.0:
						_log("early", {"refused": b, "why": _why, "day": snappedf(days, 0.01)})
		elif v._queued(camp, "spear") < 2:
			v.queue_training(camp, 1, "spear")
		if sp.count() > had:
			had = sp.count()
			_log("early", {"day": snappedf(days, 0.01), "tod": snappedf(now, 0.01), "soldiers": had, "people": v.villager_count(), "wood": e.amount("wood"), "food": e.amount("food")})
		said += 2.0
		if fmod(said, 60.0) == 0.0:
			_log("early", {"day": snappedf(days, 0.01), "info": v.training_info(camp) if camp else {}, "wood": e.amount("wood"), "food": e.amount("food"), "people": v.villager_count(), "soldiers": sp.count()})
	await _all()


var _why := {}


func _order(b: String) -> bool:
	_why = {}
	var gen := map.generator
	var near: Array = [map.village().hearth_cell] + Array(gen.cells[map.village().hearth_cell].neighbors)
	for id: int in near:
		if not level.zones.orderable(id) or level.zones.ground_reason(id, b) != "":
			continue
		await get_tree().process_frame
		for s: Vector3 in level.spots.free_spots(id):
			if not level.spots._offered(id, s):
				continue
			for o: Dictionary in level.zones.options_at(id, s):
				if o.id == b and o.ok:
					level.zones.plan(id, b, s)
					return true
				elif o.id == b:
					_why[o.get("reason", "?")] = true
	return false


## Everything player 0 has built is badly damaged at once: what is left to do,
## does it get mended? --empty: with nothing in store.
func _run_razed() -> void:
	_noon()
	if me == 0:
		level.set_game_speed(4.0)
		var e := map.economy
		if args.has("empty"):
			for res: String in e.stock.keys():
				while e.amount(res) > 0 and map.villagers()._take_one(res, _home(0), ""):
					pass
		for b: PlacedBuilding in map.village().buildings:
			for i in 60:
				map.damage.strike(b, 1.0, _home(0), true)
	await _all()
	for k in 14:
		await wait(30.0)
		if me == 0:
			var v := map.villagers()
			var left := {}
			for b: PlacedBuilding in map.village().buildings:
				left[b.def_id] = [snappedf(map.damage.hurt(b), 0.01), map.damage.broken(b)]
			var stock := {}
			for res: String in ["wood", "reed", "mud", "food"]:
				stock[res] = map.economy.amount(res)
			_log("razed", {"s": (k + 1) * 30, "left": left, "stock": stock, "people": v.villager_count(), "hungry": v.hungry,
				"can_build": level.zones.options(map.village().hearth_cell).filter(func(o: Dictionary) -> bool: return o.get("ok", false)).map(func(o: Dictionary) -> String: return o.id),
				"tod": snappedf(level.day_night.time_of_day, 0.02)})
	await _all()
